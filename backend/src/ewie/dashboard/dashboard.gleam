import argus
import ewie/database
import ewie/sql
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import sqlight

pub type LoginError {
  WrongPassword
  TooManyTries
  /// Password isn't set
  LoginClosed
  DatabaseError(sqlight.Error)
}

const tries_allowed = 5

const lockout_seconds = 900

pub const session_seconds = 2_592_000

// 1 month

pub fn log_in(
  db: sqlight.Connection,
  stored_hash: Option(argus.HashOutput),
  typed: String,
  ip_hash: String,
  now: Int,
) -> Result(Nil, LoginError) {
  use recent <- result.try(
    database.first(
      db,
      sql.recent_login_failures(ip_hash:, failed_at: now - lockout_seconds),
    )
    |> result.map_error(DatabaseError),
  )
  let failures = case recent {
    Some(row) -> row.failures
    None -> 0
  }
  case stored_hash {
    _ if failures >= tries_allowed -> Error(TooManyTries)
    None -> Error(LoginClosed)
    Some(stored) ->
      case argus.verify(stored.encoded_hash, typed) |> result.unwrap(False) {
        True -> Ok(Nil)
        False ->
          database.execute(
            db,
            sql.record_login_failure(ip_hash:, failed_at: now),
          )
          |> result.map_error(DatabaseError)
          |> result.try(fn(_) { Error(WrongPassword) })
      }
  }
}

pub fn new_session(now: Int) -> String {
  int.to_string(now)
}

pub fn session_is_current(session: String, now: Int) {
  case int.parse(session) {
    Ok(logged_in_at) ->
      logged_in_at <= now && now - logged_in_at < session_seconds
    Error(Nil) -> False
  }
}
