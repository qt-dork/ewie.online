import ewie/comment/comment.{
  type Reply, type Status, Approved, Deleted, Pending, PostCount,
}
import ewie/database
import ewie/sql
import ewie/test_database
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import sqlight

fn add_post(db: sqlight.Connection, path: String) -> Nil {
  let assert Ok(Nil) = database.execute(db, sql.insert_post(path:, title: path))
  Nil
}

fn add_comment(db: sqlight.Connection, path: String, status: Status) -> Nil {
  let assert Ok(Some(_)) =
    database.first(
      db,
      sql.insert_comment(
        path:,
        parent_id: None,
        status: comment.status_to_string(status),
        author_name: Some("Test!"),
        author_website: None,
        avatar_preset: Some("default"),
        avatar_shape: Some("circle"),
        favorite_color: Some("#000000"),
        body_markdown: "Erm, ackshually what you call mouse mode is actually...",
        visitor_id: "test-1",
        ip_hash: None,
        created_at: 1_234_567_890,
      ),
    )
  Nil
}

pub fn only_approved_comments_count_test() {
  let db = test_database.new()
  add_post(db, "/posts/test/")
  add_comment(db, "/posts/test/", Approved)
  add_comment(db, "/posts/test/", Approved)
  add_comment(db, "/posts/test/", Pending)
  add_comment(db, "/posts/test/", Deleted)

  assert comment.approved_counts(db, ["/posts/test/"])
    == Ok([PostCount(path: "/posts/test/", approved_comments: 2)])
}

pub fn posts_without_comments_count_zero_test() {
  let db = test_database.new()
  add_post(db, "/posts/test/")

  assert comment.approved_counts(db, ["/posts/test/"])
    == Ok([PostCount(path: "/posts/test/", approved_comments: 0)])
}

pub fn color_is_case_sensitive_test() {
  let db = test_database.new()
  add_post(db, "/posts/test/")
  let result =
    database.first(
      db,
      sql.insert_comment(
        path: "/posts/test/",
        parent_id: None,
        status: "pending",
        author_name: Some("Test"),
        author_website: None,
        avatar_preset: None,
        avatar_shape: None,
        favorite_color: Some("red"),
        body_markdown: "Test",
        visitor_id: "test-2",
        ip_hash: None,
        created_at: 1_234_567_890,
      ),
    )
  let assert Error(_) = result
}

fn comment(id: Int, parent: Option(Int), status: Status) -> comment.Comment {
  comment.Comment(
    id:,
    parent_id: parent,
    status:,
    author_name: "Test " <> int.to_string(id),
    author_website: None,
    avatar_preset: comment.default_signature.avatar_preset,
    avatar_shape: comment.default_signature.avatar_shape,
    favorite_color: comment.default_signature.favorite_color,
    body_markdown: "Test",
    created_at: 1_234_566_890 + id,
  )
}

fn ids(replies: List(Reply)) -> List(#(Int, List(Int))) {
  list.map(replies, fn(reply) {
    #(reply.comment.id, list.map(reply.replies, fn(child) { child.comment.id }))
  })
}

pub fn tree_replies_in_chronological_order_test() {
  let tree =
    comment.tree([
      comment(1, None, Approved),
      comment(2, Some(1), Approved),
      comment(3, None, Approved),
      comment(4, Some(1), Approved),
    ])
  assert ids(tree) == [#(1, [2, 4]), #(3, [])]
}

pub fn deleted_comments_tombstone_exists_with_reply_test() {
  let tree =
    comment.tree([
      comment(1, None, Deleted),
      comment(2, None, Deleted),
      comment(3, Some(2), Approved),
    ])
  assert ids(tree) == [#(2, [3])]
}

pub fn non_synced_post_has_zero_comments_test() {
  let db = test_database.new()
  assert comment.thread(db, "/posts/test/", "")
    == Ok(comment.Thread(approved_comments: 0, replies: []))
}
