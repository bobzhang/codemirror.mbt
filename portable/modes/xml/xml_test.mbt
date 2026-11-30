///|
fn tokens(s : @xml.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "entities and Unicode XML names retain exact UTF-16 boundaries" {
  let s = @xml.State::new()
  assert_eq(
    s.tokenize_line("😀<𐐀/>").map(t => (t.start, t.end, t.style)),
    [
      (0, 2, None),
      (2, 3, Some("tag bracket")),
      (3, 5, Some("tag")),
      (5, 7, Some("tag bracket")),
    ],
  )
  assert_eq(tokens(s, "&#42;&#xAF;&amp;&bogus &#x;"), [
    ("&#42;", Some("atom")),
    ("&#xAF;", Some("atom")),
    ("&amp;", Some("atom")),
    ("&bogus", Some("error")),
    (" ", None),
    ("&#x", Some("error")),
    (";", None),
  ])
}

///|
test "context matching and quoted multiline attribute indentation" {
  let s = @xml.State::new(indent_unit=3, base_indent=2)
  ignore(s.tokenize_line("\t<𐐀", tab_size=4))
  assert_eq(s.indent("attribute"), Some(8))
  ignore(s.tokenize_line("\t a=\"long", tab_size=4))
  assert_eq(s.indent("still quoted"), Some(8))
  assert_eq(tokens(s, " end\">"), [
    (" ", None),
    ("end\"", Some("string")),
    (">", Some("tag bracket")),
  ])
  assert_eq(s.indent("next"), Some(7))
  assert_eq(tokens(s, "</other>"), [
    ("</", Some("tag bracket")),
    ("other", Some("tag error")),
    (">", Some("tag bracket error")),
  ])
  assert_eq(s.indent("next"), Some(2))
}

///|
test "nested declarations, multiline comments, processing instructions and CDATA" {
  let s = @xml.State::new(options={ "alignCDATA": true })
  assert_eq(tokens(s, "<!DoCtYpE test [ <!ELEMENT test"), [
    ("<!DoCtYpE test [ <!ELEMENT test", Some("meta")),
  ])
  assert_eq(s.indent("open", full_line="\t  open"), Some(3))
  assert_eq(tokens(s, ">]><root>"), [
    (">]>", Some("meta")),
    ("<", Some("tag bracket")),
    ("root", Some("tag")),
    (">", Some("tag bracket")),
  ])
  assert_eq(s.indent("<![CDATA["), Some(0))
  assert_eq(tokens(s, "<?xml foo?> <!--😀-->"), [
    ("<?xml", Some("meta")),
    (" ", None),
    ("foo?>", Some("meta")),
    (" ", None),
    ("<!--😀-->", Some("comment")),
  ])
  assert_eq(tokens(s, "<![CDATA[😀"), [("<![CDATA[😀", Some("atom"))])
  assert_eq(tokens(s, " ]]>"), [(" ", None), ("]]>", Some("atom"))])
  assert_eq(@xml.tokenize("a\r\n\rb\n").map(l => l.length()), [1, 0, 1, 0])
}

///|
test "HTML optional closing tags, attributes and pre indentation" {
  let s = @xml.State::new(options={ "htmlMode": true })
  ignore(tokens(s, "<ul>"))
  ignore(tokens(s, "  <li>one"))
  assert_eq(s.indent("<li>"), Some(2))
  ignore(tokens(s, "  <li>two"))
  assert_eq(s.indent("</ul>"), Some(0))
  assert_eq(tokens(s, "</ul>"), [
    ("</", Some("tag bracket")),
    ("ul", Some("tag")),
    (">", Some("tag bracket")),
  ])
  assert_eq(tokens(s, "<input checked type=text>"), [
    ("<", Some("tag bracket")),
    ("input", Some("tag")),
    (" ", None),
    ("checked", Some("attribute")),
    (" ", None),
    ("type", Some("attribute")),
    ("=", None),
    ("text", Some("string")),
    (">", Some("tag bracket")),
  ])
  ignore(tokens(s, "<pre>"))
  assert_eq(s.indent("next"), None)
}

///|
test "a trailing slash run preserves one raw word per slash before the self-close" {
  let spans = @xml.State::new().tokenize_line("<a q" + "/".repeat(5000) + ">")
  assert_eq(spans.length(), 5004)
  assert_eq(spans[3].style, Some("attribute"))
  assert_eq(spans[4].end, 5)
  assert_eq(spans.last().unwrap().style, Some("tag bracket error"))
  assert_eq(tokens(@xml.State::new(), "<a/b///x/>"), [
    ("<", Some("tag bracket")),
    ("a/b///x", Some("tag")),
    ("/>", Some("tag bracket")),
  ])
}

///|
test "zero tab size inherits the editor default of eight columns" {
  let s = @xml.State::new()
  ignore(s.tokenize_line("\t<a>", tab_size=0))
  assert_eq(s.indent("next"), Some(10))
}

///|
test "large unquoted attributes stop at the same delimiter in every search window" {
  for n in [63, 64, 65, 191, 192, 193, 4096] {
    let s = @xml.State::new(options={ "htmlMode": true })
    let value = "𐐀".repeat(n) + "/part"
    assert_eq(tokens(s, "<img src=" + value + "\u202Fx/>"), [
      ("<", Some("tag bracket")),
      ("img", Some("tag")),
      (" ", None),
      ("src", Some("attribute")),
      ("=", None),
      (value, Some("string")),
      ("\u202F", None),
      ("x", Some("attribute")),
      ("/>", Some("tag bracket")),
    ])
  }
}

///|
test "the scalar XML reader ignores surrogate delimiters" {
  let s = @xml.State::new()
  let text = "a😀b"
  let read = s.line_reader_until(@tokenizer.Line::new(text), 0xDE00)
  let spans = @tokenizer.spans(text, read).collect()
  assert_eq(spans, [{ start: 0, end: 4, style: None, }])
}

///|
test "XML factories retain their first-class signatures for enclosing modes" {
  let single : (@xml.State, @tokenizer.Line) -> (Int32) -> (Int32, String?) = @xml.State::line_reader
  let raw : (@xml.State, @tokenizer.Line) -> (Int32, Int32) -> (Int32, String?) = @xml.State::raw_line_reader
  let line = @tokenizer.Line::new("text")
  assert_eq(
    single(@xml.State::new(), line)(0),
    raw(@xml.State::new(), line)(0, 0),
  )
}

///|
test "a whitespace delimiter can interrupt an XML text whitespace run" {
  let read = @xml.State::new().line_reader_until(
    @tokenizer.Line::new("<A> \tvalue</A>"),
    '\t',
  )
  ignore(read(0))
  ignore(read(1))
  ignore(read(2))
  assert_eq(read(3), (4, None))
}

///|
#cfg(target="js")
test "XML editor states share the mode token type, independent documents start empty" {
  let original = @xml.State::new()
  let read = original.raw_line_reader(@tokenizer.Line::new("<a>"))
  ignore(read(0, 0))
  let copy = original.copy_for_editor()
  let fresh = original.start_for_editor()
  assert_eq(fresh.get_property_for_editor("type"), Json::string("openTag"))
  ignore(read(1, 1))
  ignore(read(2, 2))
  assert_eq(copy.get_property_for_editor("type"), Json::string("endTag"))
  assert_eq(fresh.get_property_for_editor("type"), Json::string("endTag"))
  assert_eq(@xml.State::new().get_property_for_editor("type"), Json::null())
}

///|
test "a partial tag name is distinct from a literal replacement character" {
  let state = @xml.State::new()
  let read = (start, pos) => {
    state.read_raw("<😀x>", start, pos, sol=pos == 0, indentation=() => 0, column=() =>
      start)
  }
  ignore(read(0, 0))
  assert_eq(read(2, 3), (4, Some("tag")))
  assert_eq(state.tag_name(), None)
  ignore(read(4, 4))
  assert_eq(state.tokenize_line("</�x>")[1].style, Some("tag error"))
  let read = @xml.State::new()
  let tokenize = read.raw_line_reader(@tokenizer.Line::new("<😀x>"))
  ignore(tokenize(0, 0))
  ignore(tokenize(2, 3))
  assert_eq(read.tag_name(), None)
  ignore(tokenize(4, 4))
  assert_eq(read.tokenize_line("</�x>")[1].style, Some("tag error"))
  let valid = @xml.State::new()
  ignore(valid.tokenize_line("<�x"))
  assert_eq(valid.tag_name(), Some("�x"))
}
