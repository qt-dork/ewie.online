import ewie/comment/comment
import ewie/context.{type Context}
import ewie/dashboard/dashboard
import ewie/dashboard/view
import ewie/ip
import gleam/http
import gleam/http/response
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import sqlight
import wisp.{type Request, type Response}

const session_cookie = "dashboard"

pub fn queue(request: Request, context: Context) -> Response {
  use <- wisp.require_method(request, http.Get)
  use <- require_evie(request, context)
  show_queue(context)
}

pub fn log_in(request: Request, context: Context) -> Response {
  use <- wisp.require_method(request, http.Post)
  use request <- wisp.csrf_known_header_protection(request)
  use form <- wisp.require_form(request)
  let typed = list.key_find(form.values, "password") |> result.unwrap("")
  let now = context.now()

  case
    dashboard.log_in(
      context.db,
      context.admin_password_hash,
      typed,
      ip.hash(request),
      now,
    )
  {
    Ok(Nil) ->
      show_queue(context)
      |> wisp.set_cookie(
        request,
        session_cookie,
        dashboard.new_session(now),
        wisp.Signed,
        dashboard.session_seconds,
      )
    Error(dashboard.DatabaseError(error)) -> database_error("log in", error)
    Error(problem) -> html(view.login(view.login_problem(problem)))
  }
}

pub fn log_out(request, _context: Context) -> Response {
  use <- wisp.require_method(request, http.Post)
  use request <- wisp.csrf_known_header_protection(request)
  html("")
  |> wisp.set_cookie(request, session_cookie, "", wisp.Signed, 0)
  |> response.set_header("hx-redirect", "/menu/")
}

pub fn menu(request: Request, context: Context) -> Response {
  use <- wisp.require_method(request, http.Get)
  case is_evie(request, context) {
    False -> html(view.menu_for_visitor())
    True ->
      case comment.anything_pending(context.db) {
        Ok(waiting) -> html(view.menu_for_evie(waiting))
        Error(error) -> database_error("check the queue", error)
      }
  }
}

pub fn approve(request: Request, context: Context, id: String) -> Response {
  moderate(request, context, id, comment.approve)
}

pub fn delete(request: Request, context: Context, id: String) -> Response {
  moderate(request, context, id, comment.delete)
}

fn moderate(
  request: Request,
  context: Context,
  id: String,
  change: fn(sqlight.Connection, Int) -> Result(Nil, sqlight.Error),
) -> Response {
  use <- wisp.require_method(request, http.Post)
  use request <- wisp.csrf_known_header_protection(request)
  use <- require_evie(request, context)
  case int.parse(id) {
    Error(Nil) -> wisp.not_found()
    Ok(id) ->
      case change(context.db, id) {
        Ok(Nil) -> show_queue(context)
        Error(error) -> database_error("moderate a comment", error)
      }
  }
}

fn show_queue(context: Context) -> Response {
  case comment.pending(context.db) {
    Ok(pending) -> html(view.queue(pending))
    Error(error) -> database_error("load the queue", error)
  }
}

fn is_evie(request: Request, context: Context) -> Bool {
  case wisp.get_cookie(request, session_cookie, wisp.Signed) {
    Ok(session) -> dashboard.session_is_current(session, context.now())
    Error(Nil) -> False
  }
}

fn require_evie(
  request: Request,
  context: Context,
  next: fn() -> Response,
) -> Response {
  case is_evie(request, context) {
    True -> next()
    False -> html(view.login(""))
  }
}

fn html(body: String) -> Response {
  wisp.html_response(body, 200)
  |> response.set_header("cache-control", "no-store")
}

fn database_error(doing: String, error: sqlight.Error) -> Response {
  wisp.log_error("Could not " <> doing <> ": " <> string.inspect(error))
  wisp.internal_server_error()
}
