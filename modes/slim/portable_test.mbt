///|
fn words(s : @slim.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Slim combines tag shorthand with HTML and Ruby interpolation" {
  let s = @slim.State::new()
  assert_eq(words(s, "p#card.title Hello #{user}"), [
    ("p", Some("tag")),
    ("#card", Some("attribute def")),
    (".title", Some("attribute qualifier")),
    (" ", None),
    ("Hello ", None),
    ("#{", None),
    ("user", Some("variable")),
    ("}", None),
  ])
  let spans = s.tokenize_line("p title='😀'")
  assert_eq(spans.last().unwrap().end, 12)
}

///|
test "a Ruby filter releases back to Slim after a visual dedent" {
  let s = @slim.State::new()
  assert_eq(words(s, "ruby:"), [("ruby:", Some("keyword special"))])
  assert_true(words(s, "\tfoo.bar(1)").contains(("bar", Some("property"))))
  ignore(words(s, ""))
  assert_eq(words(s, "p hello"), [
    ("p", Some("tag")),
    (" ", None),
    ("hello", None),
  ])
}

///|
test "built-in filters keep their own lexical state on each physical line" {
  for
    (name, line, word, style) in [
      ("css", "  body { color: red }", "color", "property"),
      ("javascript", "  let x = 1", "x", "def"),
      ("coffee", "  fn = (a) ->", "fn", "variable"),
      ("styl", "  body", "body", "tag"),
      ("textile", "  h1. Heading", "h1", "header header-1"),
    ] {
    let s = @slim.State::new()
    ignore(words(s, name + ":"))
    assert_true(words(s, line).contains((word, Some(style))), msg=name)
  }
}

///|
test "a configured Markdown fence receives mixed tab indentation at the physical offset" {
  let calls = []
  let s = @slim.State::new(resolve_filter=name => {
    guard name == "markdown" else { return None }
    let md = @markdown.State::new(resolve_fence=label => {
      guard label == "cmake" else { return None }
      let cmake = @cmake.State::new()
      Some(
        @markdown.FencedMode::from_reader(line => {
          calls.push(line.text)
          cmake.raw_line_reader(line)
        }),
      )
    })
    Some(
      @slim.Filter::new(line => md.raw_line_reader(line, detached_stream=true)),
    )
  })
  ignore(words(s, "markdown:"))
  ignore(words(s, "      ~~~cmake"))
  let tokens = s.tokenize_line("  \t  message(1)", tab_size=4)
  assert_true(tokens.contains({ start: 5, end: 12, style: Some("def"), }))
  assert_eq(calls.length(), 1)
  let opened = words(s, "      set(#{x} \"open")
  assert_true(opened.contains(("x", Some("variable"))))
  assert_true(opened.contains(("\"open", Some("string"))))
  assert_true(opened.contains(("(", Some("bracket"))))
  let closed = words(s, "      close\")")
  assert_true(closed.contains(("close\"", Some("string"))))
  assert_true(closed.contains((")", Some("bracket"))))
  assert_eq(calls.length(), 3)
}

///|
test "indented Sass and ERB dispatch back to the original Slim parser" {
  let s = @slim.State::new()
  ignore(words(s, "erb:"))
  let erb = words(s, "  <%= user.name %>")
  assert_true(erb.contains(("name", Some("property"))))
  ignore(words(s, "sass:"))
  ignore(words(s, "  .x"))
  assert_true(words(s, "    color: red").contains(("color", Some("property"))))
  assert_true(words(s, "p tail").contains(("p", Some("tag"))))
}

///|
test "only named filters use the resolver and Ruby interpolation preserves their physical reader" {
  let requested = []
  let lines = []
  let s = @slim.State::new(resolve_filter=name => {
    requested.push(name)
    Some(
      @slim.Filter::new(line => {
        lines.push(line.text)
        (_, pos) => (pos + 1, Some("custom"))
      }),
    )
  })
  ignore(words(s, "<b>content</b>"))
  assert_eq(requested, [])
  ignore(words(s, "ruby:"))
  assert_true(words(s, "  a").contains(("a", Some("custom"))))
  ignore(words(s, "builder:"))
  let ts = words(s, "  a#{x}b#{y}c")
  assert_eq(requested, ["ruby", "builder"])
  assert_eq(lines, ["a", "a#{x}b#{y}c"])
  for ch in ["a", "b", "c"] {
    assert_true(ts.contains((ch, Some("custom"))))
  }
}

///|
test "a zero tab-size option uses physical eight-column tab stops in repeated filter lines" {
  let s = @slim.State::new()
  let ordinary = @slim.State::new()
  for line in ["ruby:", "\tx", "\ty"] {
    assert_eq(
      s.tokenize_line(line, tab_size=0),
      ordinary.tokenize_line(line, tab_size=8),
    )
  }
}

///|
test "a raw CMake fence accepts a signed parent token position" {
  let cmake = @cmake.State::new()
  let source = @tokenizer.Line::new("x")
  assert_eq(cmake.raw_line_reader(source)(-1, -1), (1, None))
  assert_eq(
    cmake.raw_line_reader(@tokenizer.Line::new("xy ("))(-1, -1),
    (3, Some("def")),
  )
  let md = @markdown.State::new(resolve_fence=_ => {
    Some(@markdown.FencedMode::from_reader(line => cmake.raw_line_reader(line)))
  })
  ignore(md.tokenize_line("```cmake"))
  assert_eq(md.raw_line_reader(source)(-1, -1), (1, None))
}

///|
test "detached Markdown paragraphs retain every emphasis after a long prefix" {
  let slim = @slim.State::new()
  ignore(words(slim, "markdown:"))
  ignore(words(slim, "  hello"))
  let line = "  " + " ".repeat(256) + "*x*".repeat(256)
  let spans = slim.tokenize_line(line)
  assert_eq(spans.last().unwrap().end, line.length())
  assert_true(spans.length() >= 512)
}

///|
test "CSS filter blocks start fresh parsers and keep their dialect token history" {
  for name in ["css", "less", "scss"] {
    let state = @slim.State::new()
    ignore(words(state, name + ":"))
    ignore(words(state, "  body {"))
    ignore(words(state, "p"))
    ignore(words(state, name + ":"))
    assert_true(
      words(state, "  -foo { color: red }").contains(
        ("foo", Some(if name == "css" { "property error" } else { "tag" })),
      ),
      msg=name,
    )
    let word = @slim.State::new()
    ignore(words(word, name + ":"))
    ignore(words(word, "  body"))
    ignore(words(word, "p back"))
    ignore(words(word, name + ":"))
    assert_true(words(word, "  -").contains(("-", Some("tag"))), msg=name)
  }
}

///|
test "Slim's Markdown filter retains a JavaScript block comment across lines" {
  let mode = @slim.State::new()
  for text in ["markdown:", "  ~~~javascript", "  /*abc"] {
    ignore(mode.tokenize_line(text))
  }
  assert_true(words(mode, "  z").contains(("z", Some("comment"))))
  assert_true(words(mode, "  */let x").contains(("let", Some("keyword"))))
}
