import ewie/config
import ewie/context
import ewie/database
import ewie/dotenv
import ewie/post/sync
import ewie/router

import gleam/erlang/process
import gleam/pair
import gleam/time/timestamp
import mist
import wisp
import wisp/wisp_mist

pub fn main() -> Nil {
  let assert Ok(Nil) = dotenv.config()
  wisp.configure_logger()

  let assert Ok(config) = config.load()
  let assert Ok(db) = database.open(config.database_path)
  let assert Ok(_applied) = database.migrate(db)
  sync.start(config.database_path, config.posts_path)

  let context =
    context.Context(
      db:,
      now: fn() {
        timestamp.system_time()
        |> timestamp.to_unix_seconds_and_nanoseconds
        |> pair.first
      },
      admin_password_hash: config.admin_password_hash,
    )

  let assert Ok(_) =
    router.handle_request(_, context)
    |> wisp_mist.handler(config.secret_key_base)
    |> mist.new
    |> mist.bind(config.host)
    |> mist.port(config.port)
    |> mist.start

  process.sleep_forever()
}
