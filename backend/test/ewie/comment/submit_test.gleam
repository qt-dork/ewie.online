import ewie/comment/comment.{Approved}
import ewie/comment/spam
import ewie/context.{type Context, Context}
import ewie/database
import ewie/router
import ewie/sql
import ewie/test_database
import gleam/dynamic/decode
import gleam/http
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import sqlight
import wisp/simulate

const now = 1_234_567_890

fn context() -> Context {
  let db = test_database.new()
  let assert Ok(Nil) =
    database.execute(db, sql.insert_post(path: "/posts/test/", title: "Test"))
  let assert Ok(Some(_)) =
    database.first(
      db,
      sql.insert_comment(
        path: "/posts/test/",
        parent_id: None,
        status: comment.status_to_string(Approved),
        author_name: Some(comment.default_signature.author_name),
        author_website: None,
        avatar_preset: Some(comment.default_signature.avatar_preset),
        avatar_shape: Some(comment.default_signature.avatar_shape),
        favorite_color: Some(comment.default_signature.favorite_color),
        body_markdown: "Test!",
        visitor_id: "someone-else",
        ip_hash: None,
        created_at: now - 1000,
      ),
    )
  Context(db:, now: fn() { now }, admin_password_hash: None)
}

fn token(seconds_ago: Int) -> String {
  spam.form_token(simulate.request(http.Get, "/"), now - seconds_ago)
}

fn form(changes: List(#(String, String))) -> List(#(String, String)) {
  let defaults = [
    #("author", "Test Author"),
    #("body", "comment **testing**"),
    #("favorite_color", comment.default_signature.favorite_color),
    #("avatar_preset", comment.default_signature.avatar_preset),
    #("avatar_shape", comment.default_signature.avatar_shape),
    #("honey_pot", ""),
    #("form_token", token(60)),
  ]
  list.fold(changes, defaults, fn(fields, change) {
    list.key_set(fields, change.0, change.1)
  })
}

fn send(context: Context, fields: List(#(String, String))) {
  let request =
    simulate.browser_request(http.Post, "/posts/test/comments")
    |> simulate.header("x-forwarded-for", "192.168.1.1")
    |> simulate.form_body(fields)
  #(request, router.handle_request(request, context))
}

fn saved_comments(context: Context) -> Int {
  let assert Ok([count]) =
    sqlight.query(
      "select count(*) from comments",
      context.db,
      [],
      decode.at([0], decode.int),
    )
  count
}

pub fn sent_comments_are_pending_and_cannot_be_seen_by_others_test() {
  let context = context()
  let #(request, response) = send(context, form([]))
  let body = simulate.read_body(response)

  assert response.status == 200
  assert string.contains(body, "Sent!")
  assert string.contains(body, "Waiting for approval")
  assert list.key_find(response.headers, "hx-trigger") == Ok("comment-sent")
  assert saved_comments(context) == 2

  // the poster can see their pending comments
  let again =
    simulate.request(http.Get, "/posts/test/comments")
    |> simulate.session(request, response)
    |> router.handle_request(context)
    |> simulate.read_body
  assert string.contains(again, "Waiting for approval")
  assert string.contains(again, "1 comment")

  // others cannot see pending comments
  let stranger =
    simulate.request(http.Get, "/posts/test/comments")
    |> router.handle_request(context)
    |> simulate.read_body
  assert !string.contains(stranger, "Waiting for approval")
}

pub fn response_with_problems_shows_multiple_test() {
  let context = context()
  let #(_, response) =
    send(
      context,
      form([#("author", "  "), #("body", ""), #("favorite_color", "red")]),
    )
  let body = simulate.read_body(response)

  assert string.contains(body, "include your name")
  assert string.contains(body, "leave an actual comment")
  assert string.contains(body, "pick a real favorite color")
  assert saved_comments(context) == 1
}
