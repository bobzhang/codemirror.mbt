///|
fn tokens(s : @smarty.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Smarty properties, filters, keyword attributes and plain-text boundaries" {
  let s = @smarty.State::new()
  assert_eq(tokens(s, "😀{$x.foo|escape}!"), [
    ("😀", None),
    ("{", Some("tag")),
    ("$x", Some("variable-2")),
    (".", Some("operator")),
    ("foo", Some("property")),
    ("|", Some("operator")),
    ("escape", Some("qualifier")),
    ("}", Some("tag")),
    ("!", None),
  ])
  assert_eq(tokens(s, "{include file=\"ok\"}"), [
    ("{", Some("tag")),
    ("include", Some("keyword")),
    (" ", None),
    ("file", Some("attribute")),
    ("=", Some("operator")),
    ("\"", Some("string")),
    ("ok\"", Some("string")),
    ("}", Some("tag")),
  ])
}

///|
test "Smarty keeps multiline comments and uses configured delimiters" {
  let s = @smarty.State::new(left_delimiter="[[", right_delimiter="]]")
  assert_eq(tokens(s, "a[[*x"), [("a", None), ("[[*x", Some("comment"))])
  assert_eq(tokens(s, " still*]]b"), [
    (" still*]]", Some("comment")),
    ("b", None),
  ])
  assert_eq(tokens(s, "[[$x]]"), [
    ("[[", Some("tag")),
    ("$x", Some("variable-2")),
    ("]]", Some("tag")),
  ])
  let empty = @smarty.State::new(left_delimiter="", right_delimiter="")
  assert_eq(tokens(empty, "{$x}"), [
    ("{", Some("tag")),
    ("$x", Some("variable-2")),
    ("}", Some("tag")),
  ])
}

///|
test "Smarty 3 ignores whitespace-surrounded opens and closes nested tags one at a time" {
  let s = @smarty.State::new(version=3)
  assert_eq(tokens(s, "a{ x}b{"), [("a{ x}b{", None)])
  assert_eq(tokens(s, "{{x}}z"), [
    ("{", Some("tag")),
    ("{", Some("tag")),
    ("x", Some("tag")),
    ("}", Some("tag")),
    ("}", Some("tag")),
    ("z", None),
  ])
  assert_eq(@smarty.tokenize("x\r\n").length(), 2)
}

///|
test "the first surrogate owns the filter style while following ASCII keeps its own state" {
  let spans = @smarty.State::new().tokenize_line("{|😀a}")
  assert_eq(spans.map(t => (t.start, t.end, t.style)), [
    (0, 1, Some("tag")),
    (1, 2, Some("operator")),
    (2, 4, Some("qualifier")),
    (4, 5, Some("tag")),
    (5, 6, Some("tag")),
  ])
}
