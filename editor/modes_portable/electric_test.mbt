///|
test "headless editor re-indents electric input on every target" {
  let cases : Array[(String, String, String, String)] = [
    ("moonbit", "fn f() {\n  let x = 1\n    ", "}", "fn f() {\n  let x = 1\n}"),
    (
      "rocq", "Proof.\n  split.\n  - auto.\n    ", "-", "Proof.\n  split.\n  - auto.\n  -",
    ),
    ("rocq", "Proof.\n  auto.\n  Qed", ".", "Proof.\n  auto.\nQed."),
    ("jasmin", "fn f() {\n  x = 1;\n  ", "}", "fn f() {\n  x = 1;\n}"),
    (
      "rust", "fn main() {\n  let x = 1;\n    ", "}", "fn main() {\n  let x = 1;\n}",
    ),
    (
      "javascript", "function f() {\n  return 1;\n    ", "}", "function f() {\n  return 1;\n}",
    ),
    (
      "text/x-csrc", "int f() {\n  return 1;\n    ", "}", "int f() {\n  return 1;\n}",
    ),
    ("python", "if x:\n  pass\n  else", ":", "if x:\n  pass\nelse:"),
    (
      "xml", "<div>\n  <span></span>\n    </div", ">", "<div>\n  <span></span>\n</div>",
    ),
  ]
  for entry in cases {
    let (mode, initial, typed, expected) = entry
    let ed = @headless.Editor::new(
      initial,
      mode=@mode.ModeSpec::new(mode),
      config=@mode.ModeConfig::new(indent_unit=2, tab_size=4),
    )
    let doc = ed.doc()
    let last_line = doc.last_line()
    let end_ch = doc.get_line(last_line).unwrap().length()
    doc.set_cursor(@selection.Pos::new(last_line, end_ch))
    ed.insert_text(typed)
    assert_eq(doc.get_value(), expected, msg=mode)
    ed.dispose()
  }
}

///|
test "headless session highlights embedded htmlmixed, markdown, css and sql on every target" {
  let html = @headless.Session::new(
    "<style>p { color: red; }</style><script>const x = 1;</script>",
    mode=@mode.ModeSpec::new("text/html"),
  )
  ignore(html.highlight_to(html.doc().line_count()))
  let html_spans = html.line_spans(0).unwrap()
  assert_true(html_spans.any(s => s.style == Some("property")))
  assert_true(html_spans.any(s => s.style == Some("keyword")))
  html.dispose()

  let md = @headless.Session::new(
    "# Heading\n\n```javascript\nconst x = 1;\n```",
    mode=@mode.ModeSpec::new("text/markdown"),
  )
  ignore(md.highlight_to(md.doc().line_count()))
  assert_true(md.line_spans(0).unwrap().length() > 0)
  // Embedded fenced JavaScript on line 3 is highlighted by the javascript mode.
  let js_spans = md.line_spans(3).unwrap()
  assert_true(js_spans.any(s => s.style == Some("keyword")))
  md.dispose()

  for
    entry in [
      ("text/css", "body { color: red; }", "property"),
      ("text/x-pgsql", "SELECT id FROM users WHERE active = TRUE;", "keyword"),
    ] {
    let (mime, src, expected_style) = entry
    let sess = @headless.Session::new(src, mode=@mode.ModeSpec::new(mime))
    ignore(sess.highlight_to(sess.doc().line_count()))
    let spans = sess.line_spans(0).unwrap()
    assert_true(spans.any(s => s.style == Some(expected_style)), msg=mime)
    sess.dispose()
  }
}
