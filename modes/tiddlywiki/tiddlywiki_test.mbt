///|
fn tokens(s : @tiddlywiki.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "wiki block markers, inline code and scalar boundaries" {
  let s = @tiddlywiki.State::new()
  assert_eq(tokens(s, "{{{"), [("{{{", Some("comment"))])
  assert_eq(tokens(s, "a 😀"), [
    ("a", Some("comment")),
    (" ", None),
    ("😀", Some("comment")),
  ])
  assert_eq(tokens(s, "}}}"), [("}}}", Some("comment"))])
  assert_eq(tokens(s, "!title"), [("!title", Some("header"))])
  assert_eq(tokens(s, "{{{open\u2028x}}}"), [
    ("{{{o", Some("comment")),
    ("p", Some("comment")),
    ("e", Some("comment")),
    ("n", Some("comment")),
    ("\u2028", None),
    ("x}}}", Some("comment")),
  ])
  assert_eq(tokens(s, "<<<"), [("<<<", Some("quote"))])
  assert_eq(tokens(s, "----"), [("----", Some("hr"))])
}

///|
test "wiki macros, URL endpoints and paired styles" {
  let s = @tiddlywiki.State::new()
  assert_eq(tokens(s, "<<list tags>>"), [
    ("<<", Some("macro")),
    ("list", Some("keyword")),
    (" ", None),
    ("tags", Some("keyword")),
    (">>", Some("macro")),
  ])
  assert_eq(tokens(s, "http://a.b?! FTP://b/c,;"), [
    ("http://a.b", Some("link")),
    ("?", None),
    ("!", None),
    (" ", None),
    ("FTP://b/c", Some("link")),
    (",", None),
    (";", None),
  ])
  assert_eq(tokens(s, "__under"), [("__under", Some("underlined"))])
  assert_eq(tokens(s, "lined__ ''bold'' //em//"), [
    ("lined__", Some("underlined")),
    (" ", None),
    ("''bold''", Some("strong")),
    (" ", None),
    ("//em//", Some("em")),
  ])
  assert_eq(@tiddlywiki.tokenize("a\r\n").length(), 2)
}

///|
test "unfinished inline code keeps per-unit callbacks with linear lookahead" {
  let s = @tiddlywiki.State::new()
  let first = s.tokenize_line("{{{" + "x".repeat(4096))
  assert_eq(first.length(), 4096)
  assert_eq(first[0].end, 4)
  assert_eq(tokens(s, "z}}}"), [("z}}}", Some("comment"))])
}
