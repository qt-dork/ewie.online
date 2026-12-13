import argus
import gleam/option.{type Option}

import sqlight

pub type Context {
  Context(
    db: sqlight.Connection,
    now: fn() -> Int,
    // Accounts come later
    // janky hack m8
    admin_password_hash: Option(argus.HashOutput),
  )
}
