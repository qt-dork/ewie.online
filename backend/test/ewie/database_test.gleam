import ewie/database
import ewie/test_database

pub fn migrations_work_test() {
  let db = test_database.new()
  assert database.migrate(db) == Ok([])
}
