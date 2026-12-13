import ewie/comment/comment
import ewie/comment/spam
import ewie/comment/submission
import ewie/comment/view
import ewie/context.{type Context}
import ewie/ip
import gleam/http
import gleam/http/response
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import sqlight
import wisp.{type Request, type Response}

/// `GET /comment-counts?post=/posts/a/&post=/posts/b`
pub fn counts(request: Request, context: Context) -> Response {
  use <- wisp.require_method(request, http.Get)
  let paths =
    wisp.get_query(request)
    |> list.filter_map(fn(pair) {
      case pair {
        #("post", path) -> Ok(path)
        _ -> Error(Nil)
      }
    })

  case comment.approved_counts(context.db, paths) {
    Ok(counts) ->
      view.count_swaps(counts)
      |> wisp.html_response(200)
      |> response.set_header("cache-control", "public, max-age=60")
    Error(error) -> database_error("count comments", error)
  }
}

/// `GET /posts/<slug>/comments`
pub fn thread(request: Request, context: Context, path: String) -> Response {
  use <- wisp.require_method(request, http.Get)
  let visitor_id = visitor_id(request) |> result.unwrap("")
  case comment.thread(context.db, path, visitor_id) {
    Ok(thread) -> {
      let token = spam.form_token(request, context.now())
      wisp.html_response(
        view.thread(path, thread, token) |> view.to_string,
        200,
      )
    }
    Error(error) -> database_error("load comments", error)
  }
}

/// `POST /posts/<slug>/comments
pub fn submit(request: Request, context: Context, path: String) -> Response {
  use request <- wisp.csrf_known_header_protection(request)
  use form <- wisp.require_form(request)
  let now = context.now()
  let #(visitor_id, new_visitor) = case visitor_id(request) {
    Ok(id) -> #(id, False)
    Error(Nil) -> #(wisp.random_string(32), True)
  }
  let ip_hash = ip.hash(request)

  let response = case
    spam.check(request, context.db, form.values, ip_hash, now)
  {
    Error(error) -> database_error("check for spam", error)
    Ok(spam.Dropped) -> sent(context, path, visitor_id)
    Ok(spam.RateLimited) ->
      problems(["Too many comments at once. Try again in a few minutes."])
    Ok(spam.TokenExpired) ->
      wisp.html_response(
        view.problems(["This page was open for too long. Please try again."])
        |> view.to_string
          <> view.form_token_input_string(spam.retry_token(request, now)),
        200,
      )
    Ok(spam.Allowed) ->
      save(context, path, form.values, visitor_id, ip_hash, now)
  }

  case new_visitor {
    True ->
      wisp.set_cookie(
        response,
        request,
        visitor_cookie,
        visitor_id,
        wisp.Signed,
        visitor_cookie_seconds,
      )
    False -> response
  }
}

fn save(
  context: Context,
  path: String,
  fields: List(#(String, String)),
  visitor_id: String,
  ip_hash: String,
  now: Int,
) -> Response {
  case submission.parse(fields) {
    Error(found) -> problems(list.map(found, view.problem_message))
    Ok(submission) ->
      case
        comment.submit(context.db, path, submission, visitor_id, ip_hash, now)
      {
        Ok(_id) -> sent(context, path, visitor_id)
        Error(comment.UnknownPost) ->
          problems([
            "This post isn't ready for comments yet. Try again in a few minutes.",
          ])
        Error(comment.UnknownParent) ->
          problems([view.problem_message(submission.InvalidParent)])
        Error(comment.DatabaseError(error)) ->
          database_error("save a comment", error)
      }
  }
}

/// `GET /comments/new?reply_to=<id>`
pub fn reply_form(request: Request, context: Context) -> Response {
  use <- wisp.require_method(request, http.Get)
  let parent_id =
    wisp.get_query(request)
    |> list.key_find("reply_to")
    |> result.try(int.parse)
  let visitor_id = visitor_id(request) |> result.unwrap("")

  let target = case parent_id {
    Ok(id) ->
      comment.reply_target(context.db, id)
      |> result.map(option.map(_, fn(path) { #(id, path) }))
    Error(Nil) -> Ok(None)
  }
  case target, comment.last_signature(context.db, visitor_id) {
    Ok(Some(#(id, path))), Ok(signature) -> {
      let token = spam.form_token(request, context.now())
      wisp.html_response(
        view.reply_form_string(path, id, signature, token),
        200,
      )
    }
    Ok(None), Ok(_) ->
      problems([view.problem_message(submission.InvalidParent)])
    Error(error), _ | _, Error(error) ->
      database_error("load a reply form", error)
  }
}

const visitor_cookie = "visitor"

// two year long cookies
const visitor_cookie_seconds = 63_072_000

fn visitor_id(request: Request) -> Result(String, Nil) {
  wisp.get_cookie(request, visitor_cookie, wisp.Signed)
}

fn sent(context: Context, path: String, visitor_id: String) -> Response {
  case comment.thread(context.db, path, visitor_id) {
    Ok(thread) ->
      wisp.html_response(view.sent(thread) |> view.to_string, 200)
      |> response.set_header("hx-trigger", "comment-sent")
    Error(error) -> database_error("load comments", error)
  }
}

fn problems(messages: List(String)) -> Response {
  wisp.html_response(view.problems(messages) |> view.to_string, 200)
}

fn database_error(doing: String, error: sqlight.Error) -> Response {
  wisp.log_error("Could not " <> doing <> ": " <> string.inspect(error))
  wisp.internal_server_error()
}

pub fn post_path(request: Request) -> Result(String, Nil) {
  case
    string.starts_with(request.path, "/posts/"),
    string.ends_with(request.path, "/comments")
  {
    True, True -> Ok(string.drop_end(request.path, string.length("comments")))
    _, _ -> Error(Nil)
  }
}
