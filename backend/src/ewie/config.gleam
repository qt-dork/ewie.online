//// environment details

import argus
import envoy
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result

pub type Config {
  Config(
    secret_key_base: String,
    database_path: String,
    host: String,
    port: Int,
    posts_path: String,
    admin_password_hash: Option(argus.HashOutput),
  )
}

pub type ConfigError {
  MissingVariable(name: String)
  InvalidPort(value: String)
}

pub fn load() -> Result(Config, ConfigError) {
  use secret_key_base <- result.try(required("EWIE_SECRET_KEY_BASE"))
  let database_path = optional("EWIE_DATABASE", "ewie.sqlite")
  let host = optional("EWIE_HOST", "127.0.0.1")
  let port_text = optional("EWIE_PORT", "8000")
  use port <- result.try(
    int.parse(port_text) |> result.replace_error(InvalidPort(port_text)),
  )
  let posts_path = optional("EWIE_POSTS_PATH", "../frontend/_site/posts.json")
  let admin_password = envoy.get("EWIE_ADMIN_PASSWORD") |> option.from_result

  let admin_password_hash = case admin_password {
    Some(password) ->
      argus.hasher()
      |> argus.hash(password)
      |> option.from_result
    None -> None
  }

  Ok(Config(
    secret_key_base:,
    database_path:,
    host:,
    port:,
    posts_path:,
    admin_password_hash:,
  ))
}

fn required(name: String) -> Result(String, ConfigError) {
  envoy.get(name) |> result.replace_error(MissingVariable(name))
}

fn optional(name: String, default: String) -> String {
  envoy.get(name) |> result.unwrap(default)
}
