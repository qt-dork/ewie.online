//// Sanitize markdown from comments and stuff

import gleam/dict
import gleam/list
import gleam/string
import mork
import mork/document.{
  type Block, type Destination, type Document, type Inline, type LinkData,
  type ListItem, Absolute, Anchor, Autolink, BlockQuote, BulletList, Checkbox,
  Code, CodeSpan, Delim, Document, EmailAutolink, Emphasis, Empty, Footnote,
  FullImage, FullLink, HardBreak, Heading, Highlight, HtmlBlock, InlineFootnote,
  InlineHtml, ListItem, Newline, OrderedList, Paragraph, RawHtml, RefImage,
  RefLink, Relative, SoftBreak, Strikethrough, Strong, Table, Text,
  ThematicBreak,
}

/// Convert untrusted markdown to safe markdown
pub fn untrusted_to_html(markdown: String) -> String {
  let document =
    mork.configure()
    |> mork.footnotes(False)
    |> mork.parse_with_options(markdown)

  document
  |> sanitize_markdown
  |> mork.to_html
  // label links as user-generated content
  |> string.replace("<a href=\"", "<a rel=\"nofollow ugc\" href=\"")
}

fn sanitize_markdown(document: Document) -> Document {
  let links =
    dict.filter(document.links, fn(_label, link) { is_link_safe(link) })
  Document(
    ..document,
    links:,
    blocks: list.map(document.blocks, sanitize_block(_, links)),
  )
}

fn sanitize_block(block: Block, links: dict.Dict(String, LinkData)) -> Block {
  case block {
    Paragraph(raw, inlines) -> Paragraph(raw, sanitize_inlines(inlines, links))
    Heading(raw:, inlines:, ..) ->
      Paragraph(raw, [Strong(sanitize_inlines(inlines, links))])
    HtmlBlock(raw) -> Paragraph(raw, [Text(string.trim_end(raw))])
    BlockQuote(blocks) -> BlockQuote(list.map(blocks, sanitize_block(_, links)))
    BulletList(pack, items) ->
      BulletList(pack, list.map(items, sanitize_li(_, links)))
    OrderedList(pack, items, start) ->
      OrderedList(pack, list.map(items, sanitize_li(_, links)), start)
    Table(..) -> Empty
    Code(..) | Empty | Newline | ThematicBreak -> block
  }
}

fn sanitize_li(item: ListItem, links: dict.Dict(String, LinkData)) -> ListItem {
  ListItem(..item, blocks: list.map(item.blocks, sanitize_block(_, links)))
}

fn sanitize_inlines(
  inlines: List(Inline),
  links: dict.Dict(String, LinkData),
) -> List(Inline) {
  list.flat_map(inlines, sanitize_inline(_, links))
}

fn sanitize_inline(
  inline: Inline,
  links: dict.Dict(String, LinkData),
) -> List(Inline) {
  case inline {
    RawHtml(html) -> [Text(html)]
    InlineHtml(children:, ..) -> sanitize_inlines(children, links)

    FullLink(text, link) | FullImage(text, link) ->
      case is_link_safe(link) {
        True -> [FullLink(sanitize_inlines(text, links), link)]
        False -> sanitize_inlines(text, links)
      }
    RefLink(text, label) | RefImage(text, label) ->
      case dict.has_key(links, label) {
        True -> [RefLink(sanitize_inlines(text, links), label)]
        False -> sanitize_inlines(text, links)
      }
    Autolink(uri, _) ->
      case is_link_destination_safe(Absolute(uri)) {
        True -> [inline]
        False -> [Text(uri)]
      }

    Emphasis(children) -> [Emphasis(sanitize_inlines(children, links))]
    Strong(children) -> [Strong(sanitize_inlines(children, links))]
    Strikethrough(children) -> [
      Strikethrough(sanitize_inlines(children, links)),
    ]
    Highlight(children) -> [Highlight(sanitize_inlines(children, links))]
    InlineFootnote(num, children) -> [
      InlineFootnote(num, sanitize_inlines(children, links)),
    ]

    Checkbox(..)
    | CodeSpan(..)
    | Delim(..)
    | EmailAutolink(..)
    | Footnote(..)
    | HardBreak
    | SoftBreak
    | Text(..) -> [inline]
  }
}

// Maybe it'd be easier to have a blacklist than a whitelist?
fn is_link_safe(link: LinkData) -> Bool {
  is_link_destination_safe(link.dest)
}

fn is_link_destination_safe(destination: Destination) -> Bool {
  case destination {
    Anchor(_) -> True
    Relative(uri) -> string.starts_with(uri, "/")
    Absolute(uri) -> {
      let uri = string.lowercase(uri)
      string.starts_with(uri, "https://")
      || string.starts_with(uri, "http:/")
      || string.starts_with(uri, "mailto:")
    }
  }
}
