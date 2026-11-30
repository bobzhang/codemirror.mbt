///|
fn styled(s : @jsx.State, text : String) -> Array[(String, String?)] {
  s
  .tokenize_line(text, tab_size=4)
  .map(t => (text[t.start:t.end].to_owned(), t.style))
}

///|
test "JSX enters nested expressions, elements and fragments then resumes JavaScript" {
  let s = @jsx.State::new()
  assert_eq(styled(s, "<>😀{<B/>}</>;"), [
    ("<", Some("tag bracket")),
    (">", Some("tag bracket")),
    ("😀", None),
    ("{", None),
    ("<", Some("tag bracket")),
    ("B", Some("tag")),
    ("/>", Some("tag bracket")),
    ("}", None),
    ("</", Some("tag bracket")),
    (">", Some("tag bracket")),
    (";", None),
  ])
  assert_eq(styled(s, "x / 2"), [
    ("x", Some("variable")),
    (" ", None),
    ("/", Some("operator")),
    (" ", None),
    ("2", Some("number")),
  ])
  assert_eq(@jsx.tokenize("x\r\n").length(), 2)
}

///|
test "TSX generic arrow parameters remain TypeScript before a JSX element" {
  let s = @jsx.State::new(typescript=true)
  let ts = styled(s, "const f = <T,>(x: T) => <B v={x}/>;")
  assert_eq(ts[6], ("<", Some("operator")))
  assert_eq(ts[14], ("T", Some("type")))
  assert_eq(ts[19], ("<", Some("tag bracket")))
  assert_eq(ts[25], ("x", Some("variable")))
}

///|
test "JSX comments inside a tag and nested braced indentation survive line breaks" {
  let s = @jsx.State::new()
  ignore(styled(s, "let x=<A /*hi"))
  assert_eq(s.indent("*/ foo={"), Some(8))
  assert_eq(styled(s, "\t*/ foo={"), [
    ("\t*/", Some("comment")),
    (" ", None),
    ("foo", Some("attribute")),
    ("=", None),
    ("{", None),
  ])
  assert_eq(s.indent("a: 1"), Some(8))
  ignore(styled(s, "  a: 1"))
  assert_eq(s.indent("}/>;"), Some(6))
  assert_eq(styled(s, "}/>;"), [
    ("}", None),
    ("/>", Some("tag bracket")),
    (";", None),
  ])
}

///|
test "JSX stops XML text at expressions while retaining quoted braces and comments" {
  let text = "<A p=\"{word}\"><!--{note}-->" + "x{v}".repeat(300) + "</A>"
  let items = styled(@jsx.State::new(), text)
  assert_true(items.contains(("\"{word}\"", Some("string"))))
  assert_true(items.contains(("<!--{note}-->", Some("comment"))))
  assert_eq(items.filter(t => t == ("x", None)).length(), 300)
  assert_eq(items.filter(t => t == ("v", Some("variable"))).length(), 300)
}

///|
test "long TSX comparison lists and nested generic arguments retain their routing" {
  let s = @jsx.State::new(typescript=true)
  let line = "a<b;".repeat(1024) + "const f=<X<Y>, >(v:X)=>v;"
  let spans = s.tokenize_line(line)
  assert_eq(
    spans
    .filter(t => t.style == Some("operator") && line[t.start:t.end] == "<")
    .length(),
    1026,
  )
  assert_eq(spans.last().unwrap().end, line.length())
}

///|
test "a braced JSX expression releases function parameter scope in JSX and TSX" {
  let lines = ["function f(a) {", "  <A>{0}</A>", "  \\u0062()", "}", "a"]
  for typescript in [false, true] {
    let state = @jsx.State::new(typescript~)
    for i in 0..<4 {
      ignore(state.tokenize_line(lines[i]))
    }
    assert_eq(styled(state, "a"), [("a", Some("variable"))])
    assert_eq(@jsx.tokenize(lines.join("\n"), typescript~)[4], [
      { start: 0, end: 1, style: Some("variable"), },
    ])
  }
}

///|
test "a tag comment closer after a JavaScript line terminator stays in the comment" {
  for stop in ["\r", "\n", "\u2028", "\u2029"] {
    let state = @jsx.State::new()
    ignore(state.tokenize_line("<A /* start"))
    let line = "text" + stop + "*/ after"
    assert_eq(styled(state, line), [(line, Some("comment"))])
    assert_eq(styled(state, "end */ />")[0], ("end */", Some("comment")))
  }
}
