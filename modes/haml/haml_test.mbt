///|
fn words(s : @haml.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Haml tag shorthand and Ruby attributes hand off to HTML text" {
  let s = @haml.State::new()
  assert_eq(words(s, "%p.title(label=\"A\") Hello"), [
    ("%p", Some("tag")),
    (".title", Some("attribute")),
    ("(", None),
    ("label", Some("variable")),
    ("=", Some("operator")),
    ("\"A\"", Some("string")),
    (")", None),
    (" ", None),
    ("Hello", None),
  ])
  assert_eq(words(s, "%x{%rest\u2028<p>ok"), [
    ("%x", Some("tag")),
    ("{%rest\u2028", None),
    ("<", Some("tag bracket")),
    ("p", Some("tag")),
    (">", Some("tag bracket")),
    ("ok", None),
  ])
}

///|
test "Haml indented comments and Ruby continuation across lines" {
  let s = @haml.State::new()
  assert_eq(words(s, "-# 😀"), [("-# 😀", Some("comment"))])
  assert_eq(words(s, "\tchild"), [("\t", None), ("child", Some("comment"))])
  assert_eq(words(s, "= render foo,"), [
    ("=", Some("operator")),
    (" ", None),
    ("render", Some("variable")),
    (" ", None),
    ("foo", Some("variable")),
    (",", None),
  ])
  assert_eq(words(s, "  bar"), [("  ", None), ("bar", Some("variable"))])
  assert_eq(words(s, "html"), [("html", None)])
  let span = @haml.tokenize("= '😀'\r\n")[0]
  assert_eq(span.last().unwrap().end, 6)
}

///|
test "assigned tags and nested HTMLMixed script content share child state" {
  let s = @haml.State::new()
  assert_eq(words(s, "%abc.x= foo.bar"), [
    ("%abc.x=", Some("tag")),
    (" ", None),
    ("foo", Some("variable")),
    (".", Some("operator")),
    ("bar", Some("property")),
  ])
  ignore(words(s, "<script>"))
  assert_true(words(s, "const x=1").contains(("x", Some("def"))))
  assert_true(words(s, "</script>").contains(("</", Some("tag bracket"))))
}

///|
test "an EOL child read after a Haml hash keeps the current style or script embedded" {
  let css = @haml.State::new()
  ignore(words(css, "<style>"))
  assert_eq(words(css, "%a{%skip"), [
    ("%a", Some("tag")),
    ("{%skip", Some("tag")),
  ])
  assert_true(words(css, "p{color:red}").contains(("color", Some("property"))))
  let js = @haml.State::new()
  ignore(words(js, "<script>"))
  ignore(words(js, "%a{%skip"))
  // The existing MoonBit editor keeps the tag style on the empty child callback
  // and consequently runs this line through Ruby.
  assert_true(words(js, "({x:1})").contains(("x:", Some("atom"))))
}

///|
test "Haml preserves closing tags in consumed prefixes and empty CSS callbacks" {
  for tag in ["style", "script"] {
    let s = @haml.State::new()
    ignore(words(s, "<" + tag + ">"))
    let close = words(s, "%a{%</" + tag + ">")
    assert_true(close.contains(("</", Some("tag bracket"))))
    assert_eq(words(s, "p{color:red}"), [("p{color:red}", None)])
  }
  let s = @haml.State::new()
  ignore(words(s, "<style>"))
  ignore(words(s, "p{background:url(foo"))
  assert_true(words(s, "%a){color:red}").contains(("color", Some("property"))))
  let quoted = @haml.State::new()
  ignore(words(quoted, "<style>"))
  ignore(words(quoted, "a{content:'foo\\"))
  assert_true(words(quoted, "%a{%skip").contains(("{%skip", Some("string"))))
}

///|
test "Haml preserves the physical JavaScript prefix inside and before closing script tags" {
  for close in ["", "</script>"] {
    let s = @haml.State::new()
    ignore(words(s, "<script>"))
    ignore(words(s, "a =>"))
    let xs = words(s, "%a{}x=>x" + close).filter(token => token.0 == "x")
    assert_eq(xs, [("x", Some("variable")), ("x", Some("variable"))])
    if close == "" {
      ignore(words(s, "</script>"))
    }
  }
}

///|
test "a supplementary CSS selector keeps the first UTF-16 unit's style" {
  let s = @haml.State::new()
  ignore(words(s, "<style>"))
  let spans = s.tokenize_line("😀foo(x)")
  assert_eq(spans[0], { start: 0, end: 2, style: None, })
  assert_eq(spans[1], { start: 2, end: 5, style: Some("variable callee"), })
}
