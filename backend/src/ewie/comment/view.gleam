import ewie/comment/comment.{type Signature, Signature}
import ewie/comment/submission
import ewie/markdown
import gleam/int
import gleam/list
import gleam/option.{type Option}
import gleam/string
import gleam/time/calendar
import gleam/time/timestamp
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg

fn count_label(count: Int) -> String {
  case count {
    1 -> "1 comment"
    n -> int.to_string(n) <> " comments"
  }
}

pub fn count_swaps(counts: List(comment.PostCount)) -> String {
  counts
  |> list.map(fn(count) { element.to_string(count_swap(count)) })
  |> string.concat
}

fn count_swap(count: comment.PostCount) -> Element(message) {
  let target = "[data-comment-count='" <> css_string(count.path) <> "']"
  html.span([attribute.attribute("hx-swap-oob", "innerHTML:" <> target)], [
    html.text(count_label(count.approved_comments)),
  ])
}

fn css_string(text: String) -> String {
  text
  |> string.replace("\\", "\\\\")
  |> string.replace("'", "\\'")
}

pub fn thread(
  path: String,
  thread: comment.Thread,
  form_token: String,
) -> List(Element(message)) {
  [
    thread_list(thread),
    count_swap(comment.PostCount(
      path:,
      approved_comments: thread.approved_comments,
    )),
    form_token_input(form_token),
  ]
}

pub fn sent(thread: comment.Thread) -> List(Element(message)) {
  [
    html.p([attribute.class("sent")], [
      html.text("Sent! It'll become visible once it's been approved."),
    ]),
    html.div([attribute.attribute("hx-swap-oob", "innerHTML:.comments-list")], [
      heading(thread.approved_comments),
      thread_list(thread),
    ]),
  ]
}

pub fn problems(messages: List(String)) -> List(Element(message)) {
  list.map(messages, fn(message) {
    html.p([attribute.class("field-error")], [html.text(message)])
  })
}

pub fn problem_message(problem: submission.Problem) -> String {
  case problem {
    submission.MissingName -> "Please include your name."
    submission.NameTooLong ->
      "Names can only be up to "
      <> int.to_string(submission.max_name_length)
      <> " characters long."
    submission.MissingBody -> "Please leave an actual comment."
    submission.BodyTooLong ->
      "Comments can only be up to "
      <> int.to_string(submission.max_body_length)
      <> " characters long."
    submission.InvalidColor -> "Please pick a real favorite color."
    submission.InvalidAvatar -> "Please pick an avatar."
    submission.InvalidWebsite ->
      "Please make sure your website starts with https://"
    submission.InvalidParent -> "That comment can't be replied to anymore."
  }
}

pub fn reply_form(
  path: String,
  parent_id: Int,
  signature: Option(Signature),
  form_token: String,
) -> Element(message) {
  let Signature(author_name:, avatar_preset:, avatar_shape:, favorite_color:) =
    option.unwrap(
      signature,
      Signature(..comment.default_signature, author_name: ""),
    )
  let id = "reply-" <> int.to_string(parent_id)

  html.form(
    [
      attribute.class("comment-form"),
      attribute.attribute("hx-post", path <> "comments"),
      attribute.attribute("hx-target", "find .form-result"),
    ],
    [
      hidden("parent_id", int.to_string(parent_id)),
      hidden("avatar_preset", avatar_preset),
      hidden("avatar_shape", avatar_shape),
      element.element("comment-avatar", [], [
        avatar(avatar_preset, avatar_shape),
      ]),
      element.element(
        "comment-field",
        [attribute.data("field", "attribution")],
        [
          html.label([attribute.for(id <> "-name")], [html.text("Name")]),
          html.input([
            attribute.type_("text"),
            attribute.id(id <> "-name"),
            attribute.name("author"),
            attribute.value(author_name),
            attribute.required(True),
            attribute.maxlength(submission.max_name_length),
          ]),
        ],
      ),
      element.element("comment-field", [attribute.data("field", "body")], [
        html.label([attribute.for(id <> "-body")], [
          html.text("Reply "),
          html.span([attribute.class("info")], [
            html.text("(supports Markdown!)"),
          ]),
        ]),
        html.textarea(
          [
            attribute.id(id <> "-body"),
            attribute.name("body"),
            attribute.required(True),
            attribute.maxlength(submission.max_body_length),
          ],
          "",
        ),
      ]),
      element.element(
        "comment-color-field",
        [attribute.data("field", "color")],
        [
          html.label([attribute.for(id <> "-color")], [
            html.text("Also, favorite color "),
            html.span([attribute.class("info")], [
              html.text("(this is the big one)"),
            ]),
          ]),
          html.input([
            attribute.type_("color"),
            attribute.id(id <> "-color"),
            attribute.name("favorite_color"),
            attribute.value(favorite_color),
          ]),
        ],
      ),
      honeypot(),
      form_token_field(form_token),
      element.element("comment-action", [], [
        html.button(
          [
            attribute.type_("button"),
            attribute.class("cancel"),
            attribute.attribute(
              "hx-on:click",
              "this.closest('details').open = false",
            ),
          ],
          [html.text("Cancel")],
        ),
        html.button([attribute.type_("submit")], [html.text("Reply")]),
      ]),
      element.element(
        "comment-result",
        [attribute.class("form-result"), attribute.aria_live("polite")],
        [],
      ),
    ],
  )
}

pub fn reply_form_string(
  path: String,
  parent_id: Int,
  signature: Option(Signature),
  form_token: String,
) -> String {
  reply_form(path, parent_id, signature, form_token)
  |> element.to_string
}

fn hidden(name: String, value: String) -> Element(message) {
  html.input([
    attribute.type_("hidden"),
    attribute.name(name),
    attribute.value(value),
  ])
}

fn honeypot() -> Element(message) {
  element.element(
    "comment-field",
    [attribute.data("field", "honeypot"), attribute.aria_hidden(True)],
    [
      html.label([], [
        html.text("Do not fill this out"),
        html.input([
          attribute.type_("text"),
          attribute.name("honey_pot"),
          attribute.tabindex(-1),
          attribute.autocomplete("off"),
        ]),
      ]),
    ],
  )
}

pub fn form_token_input_string(form_token: String) -> String {
  form_token_input(form_token)
  |> element.to_string
}

pub fn form_token_input(form_token: String) -> Element(message) {
  html.input([
    attribute.attribute("hx-swap-oob", "outerHTML:input[data-form-token]"),
    ..form_token_attributes(form_token)
  ])
}

fn form_token_field(form_token: String) -> Element(message) {
  html.input(form_token_attributes(form_token))
}

fn form_token_attributes(
  form_token: String,
) -> List(attribute.Attribute(message)) {
  [
    attribute.type_("hidden"),
    attribute.name("form_token"),
    attribute.value(form_token),
    attribute.data("form-token", ""),
  ]
}

fn thread_list(thread: comment.Thread) -> Element(message) {
  html.ol([attribute.class("thread")], list.map(thread.replies, reply_item))
}

pub fn to_string(elements: List(Element(message))) -> String {
  elements
  |> list.map(element.to_string)
  |> string.concat
}

fn heading(count: Int) -> Element(messsage) {
  let text = case count {
    0 -> "Leave a comment"
    1 -> "1 comment"
    n -> int.to_string(n) <> " comments"
  }
  html.div([attribute.class("thread-heading")], [html.h2([], [html.text(text)])])
}

fn reply_item(reply: comment.Reply) -> Element(message) {
  let replies = case reply.replies {
    [] -> element.none()
    replies -> html.ol([], list.map(replies, reply_item))
  }
  html.li([], [card(reply.comment), replies])
}

fn card(comment: comment.Comment) -> Element(message) {
  case comment.status {
    comment.Deleted -> tombstone_card(comment)
    comment.Approved ->
      comment_card(comment, "comment", [], reply_button(comment.id))
    comment.Pending ->
      comment_card(
        comment,
        "comment pending",
        [
          html.span([attribute.class("pending-tag")], [
            html.text("Waiting for approval"),
          ]),
        ],
        element.none(),
      )
  }
}

fn reply_button(comment_id: Int) -> Element(message) {
  html.details(
    [
      attribute.class("reply"),
      attribute.attribute(
        "hx-get",
        "/comments/new?reply_to=" <> int.to_string(comment_id),
      ),
      attribute.attribute("hx-trigger", "toggle once"),
      attribute.attribute("hx-target", "find .reply-slot"),
    ],
    [
      html.summary([], [reply_icon(), html.text(" reply")]),
      html.div([attribute.class("reply-slot")], []),
    ],
  )
}

// phosphor icons arrow-u-up-left
fn reply_icon() -> Element(message) {
  svg.svg(
    [
      attribute.class("icon"),
      attribute.attribute("viewBox", "0 0 256 256"),
      attribute.aria_hidden(True),
    ],
    [
      svg.polyline([
        attribute.attribute("points", "80 136 32 88 80 40"),
        attribute.attribute("fill", "none"),
        attribute.attribute("stroke", "currentColor"),
        attribute.attribute("stroke-linecap", "round"),
        attribute.attribute("stroke-linejoin", "round"),
        attribute.attribute("stroke-width", "16"),
      ]),
      svg.path([
        attribute.attribute(
          "d",
          "M80,200h88a56,56,0,0,0,56-56h0a56,56,0,0,0-56-56H32",
        ),
        attribute.attribute("fill", "none"),
        attribute.attribute("stroke", "currentColor"),
        attribute.attribute("stroke-linecap", "round"),
        attribute.attribute("stroke-linejoin", "round"),
        attribute.attribute("stroke-width", "16"),
      ]),
    ],
  )
}

pub fn comment_card(
  comment: comment.Comment,
  class: String,
  tags: List(Element(message)),
  interactibles: Element(message),
) -> Element(message) {
  html.article(
    [
      attribute.class(class),
      attribute.id("comment-" <> int.to_string(comment.id)),
      attribute.style("--favorite-color", comment.favorite_color),
    ],
    [
      avatar(comment.avatar_preset, comment.avatar_shape),
      html.div([attribute.class("attribution")], [
        html.span([attribute.class("name")], [html.text(comment.author_name)]),
        html.text(" "),
        timestamp(comment.created_at),
        ..tags
      ]),
      element.unsafe_raw_html(
        "",
        "div",
        [attribute.class("body prose")],
        markdown.untrusted_to_html(comment.body_markdown),
      ),
      interactibles,
    ],
  )
}

fn tombstone_card(comment: comment.Comment) -> Element(message) {
  html.article(
    [
      attribute.class("comment deleted"),
      attribute.id("comment-" <> int.to_string(comment.id)),
    ],
    [
      avatar("default", "circle"),
      html.div([attribute.class("attribution")], [
        html.span([attribute.class("name")], [html.text("[deleted]")]),
      ]),
      html.div([attribute.class("body")], [
        html.p([], [html.text("This comment was removed.")]),
      ]),
    ],
  )
}

fn avatar(preset: String, shape: String) -> Element(message) {
  let src = case preset {
    "default" -> "https://cdn.ewie.online/ca4719f7af550ea00632.png"
    _ -> "https://cdn.ewie.online/ca4719f7af550ea00632.png"
  }
  html.img([
    attribute.class("avatar"),
    attribute.src(src),
    attribute.alt(""),
    attribute.attribute("data-avatar-mask", shape),
  ])
}

fn timestamp(time: Int) -> Element(message) {
  let time = timestamp.from_unix_seconds(time)
  let #(date, _) = timestamp.to_calendar(time, calendar.utc_offset)
  let month = calendar.month_to_string(date.month)
  let human =
    month <> " " <> int.to_string(date.day) <> ", " <> int.to_string(date.year)

  element.element(
    "relative-time",
    [
      attribute.attribute("update", "1"),
      attribute.attribute("format-style", "short"),
    ],
    [
      html.time(
        [attribute.datetime(timestamp.to_rfc3339(time, calendar.utc_offset))],
        [html.text(human)],
      ),
    ],
  )
}
