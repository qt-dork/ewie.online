import ewie/database
import ewie/sql
import gleam/bit_array
import gleam/crypto
import gleam/int
import gleam/list
import gleam/option.{Some}
import gleam/result
import sqlight
import wisp.{type Request}

pub type Verdict {
  Allowed
  /// Probably a bot
  Dropped
  TokenExpired
  RateLimited
}

const min_fill_seconds = 3

const max_token_age_seconds = 172_800

// 2 days

const max_comments_per_window = 5

const window_seconds = 600

pub fn form_token(request: Request, now: Int) -> String {
  wisp.sign_message(request, <<int.to_string(now):utf8>>, crypto.Sha256)
}

pub fn retry_token(request: Request, now: Int) -> String {
  form_token(request, now - min_fill_seconds)
}

pub fn check(
  request: Request,
  db: sqlight.Connection,
  fields: List(#(String, String)),
  ip_hash: String,
  now: Int,
) -> Result(Verdict, sqlight.Error) {
  let field = fn(name) { list.key_find(fields, name) |> result.unwrap("") }
  let issued_at =
    wisp.verify_signed_message(request, field("form_token"))
    |> result.try(bit_array.to_string)
    |> result.try(int.parse)

  case field("honey_pot"), issued_at {
    "", Ok(issued_at) if now - issued_at < min_fill_seconds -> Ok(Dropped)
    "", Ok(issued_at) if now - issued_at > max_token_age_seconds ->
      Ok(TokenExpired)
    "", Ok(_) -> rate_limit(db, ip_hash, now)
    "", Error(_) -> Ok(TokenExpired)
    _, _ -> Ok(Dropped)
  }
}

fn rate_limit(
  db: sqlight.Connection,
  ip_hash: String,
  now: Int,
) -> Result(Verdict, sqlight.Error) {
  use row <- result.map(database.first(
    db,
    sql.recent_comments_from_ip(
      ip_hash: Some(ip_hash),
      created_at: now - window_seconds,
    ),
  ))
  case row {
    Some(row) if row.comments >= max_comments_per_window -> RateLimited
    _ -> Allowed
  }
}
