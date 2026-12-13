import ewie/markdown

import gleam/list

pub fn sanitize_html_element_test() {
  let in = "<img src=\"x\" onerror=\"alert(1)\">"
  assert markdown.untrusted_to_html(in)
    == "<p>&lt;img src=&quot;x&quot; onerror=&quot;alert(1)&quot;&gt;</p>\n"
}

pub fn sanitize_illegal_element_set_test() {
  let illegal_html_fn = fn(elem: String) -> Nil {
    let in = "<" <> elem <> " src=\"evil\">payload</" <> elem <> ">"
    assert markdown.untrusted_to_html(in)
      == "<p>&lt;"
      <> elem
      <> " src=&quot;evil&quot;&gt;payload&lt;/"
      <> elem
      <> "&gt;</p>\n"
  }

  let in = ["script", "iframe", "object", "embed"]
  list.each(in, illegal_html_fn)
}

pub fn sanitize_headers_test() {
  let in = "# Here's my wet dog"
  assert markdown.untrusted_to_html(in)
    == "<p><strong>Here's my wet dog</strong></p>\n"
}
// I also tested links but my tests sucked so i'll write good ones later
