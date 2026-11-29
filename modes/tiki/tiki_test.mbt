///|
fn tokens(s : @tiki.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Tiki inline markup ends at the line and box/table markup crosses lines" {
  let s = @tiki.State::new()
  assert_eq(tokens(s, "__bold__ ''em'' ((page)) [link]"), [
    ("__bold__", Some("strong")),
    (" ", None),
    ("''em''", Some("em")),
    (" ", None),
    ("((page))", Some("variable-2")),
    (" ", None),
    ("[link]", Some("variable-3")),
  ])
  assert_eq(tokens(s, "__line"), [("__line", Some("strong"))])
  assert_eq(tokens(s, "||next"), [("||next", Some("comment"))])
  assert_eq(tokens(s, " rest||x"), [
    (" ", None),
    ("rest||", Some("comment")),
    ("x", None),
  ])
  assert_eq(tokens(s, "^box"), [("^box", Some("tw-box"))])
  assert_eq(tokens(s, "exit^!"), [("exit^", Some("tw-box")), ("!", None)])
}

///|
test "Tiki attributes and quoted continuations follow plugin delimiters" {
  let s = @tiki.State::new()
  assert_eq(tokens(s, "{P x=\"Hi"), [
    ("{P", Some("tag")),
    (" ", None),
    ("x", Some("keyword")),
    ("=", Some("operator")),
    ("\"Hi", Some("string")),
  ])
  assert_eq(tokens(s, " there\" y=>no, }"), [
    (" ", None),
    ("there\"", Some("string")),
    (" ", None),
    ("y", Some("keyword")),
    ("=>", Some("operator")),
    ("no,", Some("string")),
    (" ", None),
    ("}", Some("tag")),
  ])
  assert_eq(tokens(s, "{/BOX}"), [("{/BOX", Some("tag")), ("}", Some("tag"))])
}

///|
test "Tiki start-of-line markers and supplementary characters" {
  let s = @tiki.State::new()
  assert_eq(tokens(s, "!title"), [("!title", Some("header string"))])
  assert_eq(tokens(s, " *"), [(" ", None), ("*", None)])
  assert_eq(tokens(s, "* list"), [("* list", Some("tw-listitem bracket"))])
  assert_eq(tokens(s, "😀x"), [("😀", None), ("x", None)])
  assert_eq(@tiki.tokenize("a\r\n").length(), 2)
}
