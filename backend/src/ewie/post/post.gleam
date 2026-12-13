import ewie/database
import ewie/sql
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import sqlight

pub type Post {
  Post(path: String, title: String)
}

pub fn parse_index(text: String) -> Result(List(Post), json.DecodeError) {
  let post_decoder = {
    use path <- decode.field("path", decode.string)
    use title <- decode.field("title", decode.string)
    decode.success(Post(path:, title:))
  }
  json.parse(text, decode.at(["posts"], decode.list(post_decoder)))
}

pub fn add_new_posts(
  db: sqlight.Connection,
  posts: List(Post),
) -> Result(Int, sqlight.Error) {
  use <- database.transaction(db)

  posts
  |> list.try_each(fn(post) {
    database.execute(db, sql.insert_post(path: post.path, title: post.title))
  })
  |> result.replace(list.length(posts))
}
