import ewie/comment/submission.{type Submission}
import ewie/database
import ewie/sql
import gleam/dict.{type Dict}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/set
import sqlight

pub type Status {
  Pending
  Approved
  Deleted
}

fn status_from_string(status: String) -> Status {
  case status {
    "pending" -> Pending
    "approved" -> Approved
    _ -> Deleted
  }
}

pub fn status_to_string(status: Status) -> String {
  case status {
    Pending -> "pending"
    Approved -> "approved"
    Deleted -> "deleted"
  }
}

pub type PostCount {
  PostCount(path: String, approved_comments: Int)
}

const max_paths_per_request = 50

pub fn approved_counts(
  db: sqlight.Connection,
  paths: List(String),
) -> Result(List(PostCount), sqlight.Error) {
  paths
  |> list.unique
  |> list.take(max_paths_per_request)
  |> list.try_map(fn(path) {
    database.first(db, sql.approved_comment_count(path:))
  })
  |> result.map(option.values)
  |> result.map(
    list.map(_, fn(row) {
      PostCount(path: row.path, approved_comments: row.approved_comments)
    }),
  )
}

pub type Comment {
  Comment(
    id: Int,
    parent_id: Option(Int),
    status: Status,
    author_name: String,
    avatar_preset: String,
    avatar_shape: String,
    author_website: Option(String),
    favorite_color: String,
    body_markdown: String,
    created_at: Int,
  )
}

pub type Signature {
  Signature(
    author_name: String,
    avatar_preset: String,
    avatar_shape: String,
    favorite_color: String,
  )
}

pub const default_signature =
  Signature(
    author_name: "Anonymouse",
    avatar_preset: "default",
    avatar_shape: "circle",
    favorite_color: "#9e9e9e",
  )

fn from_db(
  id id: Int,
  parent_id parent_id: Option(Int),
  status status: String,
  author_name author_name: Option(String),
  author_website author_website: Option(String),
  avatar_preset avatar_preset: Option(String),
  avatar_shape avatar_shape: Option(String),
  favorite_color favorite_color: Option(String),
  body_markdown body_markdown: String,
  created_at created_at: Int,
) -> Comment {
  let default = default_signature
  Comment(
    id:,
    parent_id:,
    status: status_from_string(status),
    author_name: option.unwrap(author_name, default.author_name),
    author_website:,
    avatar_preset: option.unwrap(avatar_preset, default.avatar_preset),
    avatar_shape: option.unwrap(avatar_shape, default.avatar_shape),
    favorite_color: option.unwrap(favorite_color, default.favorite_color),
    body_markdown:,
    created_at:,
  )
}

pub type Reply {
  Reply(comment: Comment, replies: List(Reply))
}

pub type Thread {
  Thread(approved_comments: Int, replies: List(Reply))
}

pub fn thread(
  db: sqlight.Connection,
  path: String,
  visitor_id: String,
) -> Result(Thread, sqlight.Error) {
  use rows <- result.map(database.all(
    db,
    sql.thread_comments(path:, visitor_id:),
  ))
  let comments =
    list.map(rows, fn(row) {
      from_db(
        id: row.id,
        parent_id: row.parent_id,
        status: row.status,
        author_name: row.author_name,
        author_website: row.author_website,
        avatar_preset: row.avatar_preset,
        avatar_shape: row.avatar_shape,
        favorite_color: row.favorite_color,
        body_markdown: row.body_markdown,
        created_at: row.created_at,
      )
    })
  Thread(
    approved_comments: list.count(comments, fn(comment) {
      comment.status == Approved
    }),
    replies: tree(comments),
  )
}

pub fn tree(comments: List(Comment)) -> List(Reply) {
  let ids = set.from_list(list.map(comments, fn(comment) { comment.id }))
  let by_parent =
    list.group(comments, fn(comment) {
      case comment.parent_id {
        Some(id) ->
          case set.contains(ids, id) {
            True -> Some(id)
            False -> None
          }
        None -> None
      }
    })
  replies_under(None, by_parent)
}

fn replies_under(
  parent: Option(Int),
  by_parent: Dict(Option(Int), List(Comment)),
) -> List(Reply) {
  dict.get(by_parent, parent)
  |> result.unwrap([])
  |> list.reverse
  |> list.filter_map(fn(comment) {
    let replies = replies_under(Some(comment.id), by_parent)
    case comment.status, replies {
      Deleted, [] -> Error(Nil)
      _, _ -> Ok(Reply(comment:, replies:))
    }
  })
}

pub type SubmitError {
  UnknownPost
  UnknownParent
  DatabaseError(sqlight.Error)
}

pub fn submit(
  db: sqlight.Connection,
  path: String,
  submission: Submission,
  visitor_id: String,
  ip_hash: String,
  now: Int,
) -> Result(Int, SubmitError) {
  // check if they're commenting on a real post
  use post <- result.try(
    database.first(db, sql.post_id(path:)) |> result.map_error(DatabaseError),
  )
  use Nil <- result.try(case post {
    Some(_) -> Ok(Nil)
    None -> Error(UnknownPost)
  })

  // check if they're replying to a real comment
  use Nil <- result.try(case submission.parent_id {
    None -> Ok(Nil)
    Some(id) ->
      case database.first(db, sql.replyable_comment(id:, path:)) {
        Ok(Some(_)) -> Ok(Nil)
        Ok(None) -> Error(UnknownParent)
        Error(error) -> Error(DatabaseError(error))
      }
  })

  // shove it in there
  let insert =
    sql.insert_comment(
      path:,
      parent_id: submission.parent_id,
      status: status_to_string(Pending),
      author_name: Some(submission.author_name),
      author_website: submission.author_website,
      avatar_preset: Some(submission.avatar_preset),
      avatar_shape: Some(submission.avatar_shape),
      favorite_color: Some(submission.favorite_color),
      body_markdown: submission.body_markdown,
      visitor_id:,
      ip_hash: Some(ip_hash),
      created_at: now,
    )
  case database.first(db, insert) {
    Ok(Some(row)) -> Ok(row.id)
    Ok(None) -> Error(UnknownPost)
    Error(error) -> Error(DatabaseError(error))
  }
}

pub fn last_signature(
  db: sqlight.Connection,
  visitor_id: String,
) -> Result(Option(Signature), sqlight.Error) {
  use row <- result.map(database.first(
    db,
    sql.visitor_last_comment(visitor_id:),
  ))
  case row {
    Some(sql.VisitorLastComment(
      author_name: Some(author_name),
      avatar_preset: Some(avatar_preset),
      avatar_shape: Some(avatar_shape),
      favorite_color: Some(favorite_color),
    )) ->
      Some(Signature(
        author_name:,
        avatar_preset:,
        avatar_shape:,
        favorite_color:,
      ))
    _ -> None
  }
}

pub fn reply_target(
  db: sqlight.Connection,
  id: Int,
) -> Result(Option(String), sqlight.Error) {
  use row <- result.map(database.first(db, sql.reply_target(id:)))
  option.map(row, fn(row) { row.path })
}

pub type PendingComment {
  PendingComment(
    comment: Comment,
    post_path: String,
    post_title: String,
    replying_to: Option(String),
  )
}

pub fn pending(
  db: sqlight.Connection,
) -> Result(List(PendingComment), sqlight.Error) {
  use rows <- result.map(database.all(db, sql.pending_comments()))
  list.map(rows, fn(row) {
    PendingComment(
      comment: from_db(
        id: row.id,
        parent_id: row.parent_id,
        status: row.status,
        author_name: row.author_name,
        author_website: row.author_website,
        avatar_preset: row.avatar_preset,
        avatar_shape: row.avatar_shape,
        favorite_color: row.favorite_color,
        body_markdown: row.body_markdown,
        created_at: row.created_at,
      ),
      post_path: row.post_path,
      post_title: row.post_title,
      replying_to: option.map(row.parent_id, fn(_) {
        option.unwrap(row.parent_author_name, default_signature.author_name)
      }),
    )
  })
}

pub fn anything_pending(db: sqlight.Connection) -> Result(Bool, sqlight.Error) {
  use row <- result.map(database.first(db, sql.pending_comment_count()))
  case row {
    Some(row) -> row.waiting > 0
    None -> False
  }
}

pub fn approve(db: sqlight.Connection, id: Int) -> Result(Nil, sqlight.Error) {
  database.execute(db, sql.approve_comment(id:))
}

pub fn delete(db: sqlight.Connection, id: Int) -> Result(Nil, sqlight.Error) {
  database.execute(db, sql.delete_comment(id:))
}
