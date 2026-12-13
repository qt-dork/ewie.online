import ewie/database
import sqlight

pub fn new() -> sqlight.Connection {
  let assert Ok(db) = database.open(":memory:")
  let assert Ok(_) = database.migrate(db)
  db
}
