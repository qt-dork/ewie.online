import gleam/dynamic/decode.{type Decoder}
import gleam/erlang/application
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import parrot/dev
import simplifile
import sqlight

pub type MigrationError {
  CouldNotFindPrivDirectory
  CouldNotReadMigrations(reason: simplifile.FileError)
  MigrationFailed(file: String, reason: sqlight.Error)
}

pub fn open(path: String) -> Result(sqlight.Connection, sqlight.Error) {
  use db <- result.try(sqlight.open(path))
  let settings =
    "PRAGMA foreign_keys = ON;
     PRAGMA journal_mode = WAL;
     PRAGMA busy_timeout = 5000;"
  use Nil <- result.map(sqlight.exec(settings, on: db))
  db
}

pub fn migrate(db: sqlight.Connection) -> Result(List(String), MigrationError) {
  use directory <- result.try(migrations_directory())
  use files <- result.try(
    simplifile.read_directory(directory)
    |> result.map_error(CouldNotReadMigrations),
  )
  use applied_migrations <- result.try(get_applied_migrations(db))

  files
  |> list.filter(string.ends_with(_, ".sql"))
  |> list.filter(fn(file) { !list.contains(applied_migrations, file) })
  |> list.sort(string.compare)
  |> list.try_map(apply_migration(db, directory, _))
}

fn migrations_directory() -> Result(String, MigrationError) {
  application.priv_directory("ewie")
  |> result.replace_error(CouldNotFindPrivDirectory)
  |> result.map(fn(priv) { priv <> "/migrations" })
}

fn get_applied_migrations(
  db: sqlight.Connection,
) -> Result(List(String), MigrationError) {
  let create =
    "create table if not exists schema_migrations(
       file text primary key,
       applied_at integer not null
     ) strict;"
  let file_decoder = {
    use file <- decode.field(0, decode.string)
    decode.success(file)
  }
  {
    use Nil <- result.try(sqlight.exec(create, on: db))
    sqlight.query(
      "select file from schema_migrations",
      on: db,
      with: [],
      expecting: file_decoder,
    )
  }
  |> result.map_error(MigrationFailed(file: "schema_migrations", reason: _))
}

fn apply_migration(
  db: sqlight.Connection,
  directory: String,
  file: String,
) -> Result(String, MigrationError) {
  use migration <- result.try(
    simplifile.read(directory <> "/" <> file)
    |> result.map_error(CouldNotReadMigrations),
  )
  transaction(db, fn() {
    use Nil <- result.try(sqlight.exec(migration, on: db))
    sqlight.query(
      "insert into schema_migrations (file, applied_at) values (?, unixepoch())",
      on: db,
      with: [sqlight.text(file)],
      expecting: decode.success(Nil),
    )
  })
  |> result.replace(file)
  |> result.map_error(MigrationFailed(file:, reason: _))
}

pub fn transaction(
  db: sqlight.Connection,
  work: fn() -> Result(t, sqlight.Error),
) -> Result(t, sqlight.Error) {
  use Nil <- result.try(sqlight.exec("begin", on: db))
  case work() {
    Ok(value) -> {
      use Nil <- result.map(sqlight.exec("commit", on: db))
      value
    }
    Error(error) -> {
      let _ = sqlight.exec("rollback", on: db)
      Error(error)
    }
  }
}

pub fn all(
  db: sqlight.Connection,
  query: #(String, List(dev.Param), Decoder(row)),
) -> Result(List(row), sqlight.Error) {
  let #(sql, params, decoder) = query
  sqlight.query(
    sql,
    on: db,
    with: list.map(params, to_sqlight),
    expecting: decoder,
  )
}

pub fn first(
  db: sqlight.Connection,
  query: #(String, List(dev.Param), Decoder(row)),
) -> Result(Option(row), sqlight.Error) {
  use rows <- result.map(all(db, query))
  case rows {
    [row, ..] -> Some(row)
    [] -> None
  }
}

pub fn execute(
  db: sqlight.Connection,
  query: #(String, List(dev.Param)),
) -> Result(Nil, sqlight.Error) {
  let #(sql, params) = query
  sqlight.query(
    sql,
    on: db,
    with: list.map(params, to_sqlight),
    expecting: decode.success(Nil),
  )
  |> result.replace(Nil)
}

fn to_sqlight(param: dev.Param) -> sqlight.Value {
  case param {
    dev.ParamInt(value) -> sqlight.int(value)
    dev.ParamFloat(value) -> sqlight.float(value)
    dev.ParamString(value) -> sqlight.text(value)
    dev.ParamBitArray(value) -> sqlight.blob(value)
    dev.ParamBool(value) -> sqlight.bool(value)
    dev.ParamNullable(value) -> sqlight.nullable(to_sqlight, value)
    dev.ParamList(_) -> panic as "List"
    dev.ParamDate(_) -> panic as "Date"
    dev.ParamTimestamp(_) -> panic as "Timestamp"
    dev.ParamDynamic(_) -> panic as "Dynamic"
  }
}
