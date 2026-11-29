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
  let s = @slim.State::new(resolve_filter=name => {
    guard name == "markdown" else { return None }
    let md = @markdown.State::new(resolve_fence=label => {
      guard label == "cmake" else { return None }
      let cmake = @cmake.State::new()
      Some(@markdown.FencedMode::new((line, _) => cmake.tokenize_line(line)))
    })
    Some(
      @slim.Filter::new(line => {
        (start, pos) => md.raw_line_reader(line)(start, pos)
      }),
    )
  })
  ignore(words(s, "markdown:"))
  ignore(words(s, "      ~~~cmake"))
  let tokens = s.tokenize_line("  \t  message(1)", tab_size=4)
  assert_true(tokens.contains({ start: 5, end: 12, style: Some("def"), }))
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
