import birdie
import ewie/comment/comment.{Approved}
import ewie/context.{Context}
import ewie/database
import ewie/router
import ewie/sql
import ewie/test_database
import gleam/http
import gleam/option.{None, Some}
import wisp/simulate

const now = 1_234_567_890

fn context() -> context.Context {
  let db = test_database.new()
  let assert Ok(Nil) =
    database.execute(
      db,
      sql.insert_post(path: "/posts/test-one/", title: "test 1"),
    )
  let assert Ok(Nil) =
    database.execute(
      db,
      sql.insert_post(path: "/posts/test-two/", title: "test 2"),
    )
  let assert Ok(Some(_)) =
    database.first(
      db,
      sql.insert_comment(
        path: "/posts/test-one/",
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

pub fn comment_counts_test() {
  let response =
    simulate.request(
      http.Get,
      "/comment-counts?post=/posts/test-one/&post=/posts/test-two/&post=/posts/unknown/",
    )
    |> router.handle_request(context())

  assert response.status == 200
  response
  |> simulate.read_body
  |> birdie.snap(title: "comment counts as htmx out-of-band swaps")
}
