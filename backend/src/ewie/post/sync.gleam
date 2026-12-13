//// Sync up with data from the lume site.

import ewie/database
import ewie/post/post
import gleam/erlang/process
import gleam/int
import gleam/json
import gleam/result
import gleam/string
import simplifile
import sqlight
import wisp

pub type SyncError {
  CouldNotReadFile(path: String, reason: simplifile.FileError)
  InvalidJson(reason: json.DecodeError)
  DatabaseFailed(reason: sqlight.Error)
}

const minutes_between_syncs = 10

pub fn start(database_path: String, posts_url: String) -> Nil {
  process.spawn(fn() {
    case database.open(database_path) {
      Ok(db) -> loop(db, posts_url)
      Error(error) ->
        wisp.log_error(
          "Post sync could not open the database: " <> string.inspect(error),
        )
    }
  })
  Nil
}

fn loop(db: sqlight.Connection, posts_url: String) -> Nil {
  case run_once(db, posts_url) {
    Ok(count) -> wisp.log_info("Synced " <> int.to_string(count) <> " posts")
    Error(error) -> wisp.log_warning("Post sync failed: " <> describe(error))
  }
  process.sleep(minutes_between_syncs * 60 * 1000)
  loop(db, posts_url)
}

fn run_once(
  db: sqlight.Connection,
  posts_file: String,
) -> Result(Int, SyncError) {
  use text <- result.try(
    simplifile.read(posts_file)
    |> result.map_error(CouldNotReadFile(posts_file, _)),
  )
  use posts <- result.try(
    post.parse_index(text) |> result.map_error(InvalidJson),
  )
  post.add_new_posts(db, posts) |> result.map_error(DatabaseFailed)
}

fn describe(error: SyncError) -> String {
  case error {
    CouldNotReadFile(path:, reason:) ->
      "Could not read " <> path <> ": " <> simplifile.describe_error(reason)
    InvalidJson(_) -> "The posts file is not valid JSON"
    DatabaseFailed(_) -> string.inspect(error)
  }
}
