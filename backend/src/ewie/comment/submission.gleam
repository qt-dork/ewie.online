import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

pub type Submission {
  Submission(
    parent_id: Option(Int),
    author_name: String,
    author_website: Option(String),
    avatar_preset: String,
    avatar_shape: String,
    favorite_color: String,
    body_markdown: String,
  )
}

pub type Problem {
  MissingName
  NameTooLong
  MissingBody
  BodyTooLong
  InvalidColor
  InvalidAvatar
  InvalidWebsite
  InvalidParent
}

pub const max_name_length = 40

pub const max_body_length = 5000

pub const max_website_length = 200

const avatar_presets = ["default"]

const avatar_shapes = [
  "circle",
  "roundrect",
  "squircle",
  "egg",
  "capsule-small",
  "capsule-big",
]

pub fn parse(
  fields: List(#(String, String)),
) -> Result(Submission, List(Problem)) {
  let field = fn(name) { list.key_find(fields, name) |> result.unwrap("") }

  let name = string.trim(field("author"))
  let body = string.trim(field("body"))
  let color = string.lowercase(string.trim(field("favorite_color")))
  let preset = field("avatar_preset")
  let shape = field("avatar_shape")
  let website = parse_website(field("author_website"))
  let parent = case field("parent_id") {
    "" -> Ok(None)
    text -> int.parse(text) |> result.map(Some)
  }

  let problems =
    [
      #(name == "", MissingName),
      #(string.length(name) > max_name_length, NameTooLong),
      #(body == "", MissingBody),
      #(string.length(body) > max_body_length, BodyTooLong),
      #(!is_hex_color(color), InvalidColor),
      #(
        !list.contains(avatar_presets, preset)
          || !list.contains(avatar_shapes, shape),
        InvalidAvatar,
      ),
      #(result.is_error(website), InvalidWebsite),
      #(result.is_error(parent), InvalidParent),
    ]
    |> list.filter_map(fn(check) {
      case check {
        #(True, problem) -> Ok(problem)
        #(False, _) -> Error(Nil)
      }
    })

  case problems, parent, website {
    [], Ok(parent_id), Ok(author_website) ->
      Ok(Submission(
        parent_id:,
        author_name: name,
        author_website:,
        avatar_preset: preset,
        avatar_shape: shape,
        favorite_color: color,
        body_markdown: body,
      ))
    _, _, _ -> Error(problems)
  }
}

pub fn parse_website(text: String) -> Result(Option(String), Nil) {
  case string.trim(text) {
    "" -> Ok(None)
    website -> {
      let lowercase = string.lowercase(website)
      let is_web_address =
        string.starts_with(lowercase, "https://")
        || string.starts_with(lowercase, "http://")
      case is_web_address && string.length(website) <= max_website_length {
        True -> Ok(Some(website))
        False -> Error(Nil)
      }
    }
  }
}

pub fn is_hex_color(text: String) -> Bool {
  case text {
    "#" <> digits ->
      string.length(digits) == 6
      && list.all(string.to_graphemes(digits), fn(digit) {
        string.contains("0123456789abcdef", digit)
      })
    _ -> False
  }
}
