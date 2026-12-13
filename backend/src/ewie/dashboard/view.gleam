import ewie/comment/comment.{type PendingComment}
import ewie/comment/view as comment_view
import ewie/dashboard/dashboard.{
  type LoginError, DatabaseError, LoginClosed, TooManyTries, WrongPassword,
}
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html

pub fn login(problem: String) -> String {
  let problem = case problem {
    "" -> element.none()
    text -> html.p([attribute.class("field-error")], [html.text(text)])
  }
  html.section([attribute.class("stack post-wrapper shadow-med")], [
    html.h2([], [html.text("Log in")]),
    html.form(
      [
        attribute.class("login-form"),
        attribute.attribute("hx-post", "/dashboard/login"),
      ],
      [
        html.label([attribute.for("login-password")], [html.text("Password")]),
        html.input([
          attribute.type_("password"),
          attribute.id("login-password"),
          attribute.name("password"),
          attribute.autocomplete("current-password"),
          attribute.required(True),
          attribute.autofocus(True),
        ]),
        problem,
        element.element("comment-action", [], [
          html.span([attribute.class("aside")], [
            html.text("Sorry, this is admin only for now."),
          ]),
          html.button([attribute.type_("submit")], [
            html.text("Log in"),
          ]),
        ]),
      ],
    ),
  ])
  |> element.to_string
}

pub fn login_problem(problem: LoginError) -> String {
  case problem {
    WrongPassword -> "Wrong password, bozo."
    TooManyTries -> "Too many wrong passwords. Wait 15 minutes and try again."
    LoginClosed -> "I turned off log-ins."
    DatabaseError(_) -> "Something broke. Try again in a minute."
  }
}

pub fn queue(pending: List(PendingComment)) -> String {
  let waiting = case pending {
    [] -> [nothing_waiting()]
    _ -> [
      html.ol(
        [attribute.class("queue")],
        list.map(pending, fn(item) { html.li([], queue_item(item)) }),
      ),
    ]
  }
  [
    html.div([attribute.class("thread-heading")], [
      html.h2([], [html.text(queue_heading(list.length(pending)))]),
      html.button(
        [
          attribute.class("quiet"),
          attribute.type_("button"),
          attribute.attribute("hx-post", "/dashboard/logout"),
          attribute.attribute("hx-swap", "none"),
        ],
        [html.text("Log out")],
      ),
    ]),
    ..waiting
  ]
  |> list.map(element.to_string)
  |> string.concat
}

fn queue_heading(amt: Int) -> String {
  case amt {
    0 -> "No more comments awaiting review"
    1 -> "1 comment awaiting review"
    n -> int.to_string(n) <> " comments awaiting review"
  }
}

fn nothing_waiting() -> Element(message) {
  html.section([attribute.class("stack post-wrapper shadow-med")], [
    html.p([attribute.class("nothing-waiting")], [html.text("Inbox zero.")]),
  ])
}

fn queue_item(item: PendingComment) -> List(Element(message)) {
  let id = int.to_string(item.comment.id)
  let replying_to = case item.replying_to {
    Some(name) -> [html.text(", replying to "), html.b([], [html.text(name)])]
    None -> []
  }
  let interactibles =
    html.div([attribute.class("interactibles")], [
      html.button(
        [
          attribute.class("quiet"),
          attribute.type_("button"),
          attribute.attribute(
            "hx-post",
            "/dashboard/comments/" <> id <> "/delete",
          ),
        ],
        [html.text("Delete")],
      ),
      html.button(
        [
          attribute.class("primary"),
          attribute.type_("button"),
          attribute.attribute(
            "hx-post",
            "/dashboard/comments/" <> id <> "/approve",
          ),
        ],
        [html.text("Approve")],
      ),
    ])
  [
    html.p([attribute.class("where")], [
      html.text("On "),
      html.a([attribute.href(item.post_path)], [html.text(item.post_title)]),
      ..replying_to
    ]),
    comment_view.comment_card(item.comment, "comment", [], interactibles),
  ]
}

pub fn menu_for_visitor() -> String {
  html.li([], [html.a([attribute.href("/dashboard/")], [html.text("Log in")])])
  |> element.to_string
}

pub fn menu_for_evie(badge: Bool) -> String {
  let dot = case badge {
    True -> [
      html.text(" "),
      html.span([attribute.class("waiting-dot")], [
        html.span([attribute.class("visually-hidden")], [
          html.text("(Things to check)"),
        ]),
      ]),
    ]
    False -> []
  }
  [
    html.li([], [
      html.a([attribute.href("/dashboard/")], [html.text("Dashboard")]),
      ..dot
    ]),
    html.li([], [
      html.button(
        [
          attribute.class("quiet"),
          attribute.type_("button"),
          attribute.attribute("hx-post", "/dashboard/logout"),
          attribute.attribute("hx-swap", "none"),
        ],
        [html.text("Log out")],
      ),
    ]),
  ]
  |> list.map(element.to_string)
  |> string.concat
}
