///|
let registry : @syntax.Registry = @syntax.Registry::new(
  [
    ..@moonbit.languages(),
    ..@markdown.languages(),
    ..@javascript.languages(),
    ..@python.languages(),
    ..@css.languages(),
  ],
) catch {
  clash => abort("\{clash}")
}

///|
fn init {
  @native_mode.define_mode(registry)
}

///|
fn spec(language : String) -> @mode.ModeSpec {
  @mode.ModeSpec::new("native", options={ "language": Json::string(language) })
}

///|
/// The style of each code unit of each line, as the tokenizer gives it.
fn expected(language : String, text : String) -> Array[Array[String?]] {
  let tokenizer = registry.tokenizer(language).unwrap()
  let lines = text.split("\n").map(line => line.to_owned()).collect()
  let (tokens, _) = tokenizer.tokenize_lines(lines.map(line => line[:]), Abort)
  lines.mapi((i, line) => {
    let styles : Array[String?] = Array::make(line.length(), None)
    for token in tokens[i] {
      for at in token.start..<token.end {
        styles[at] = Some(@native_mode.style(token.tag))
      }
    }
    styles
  })
}

///|
/// The style of each code unit of each line, as the editor shows it.
fn shown(session : @headless.Session) -> Array[Array[String?]] {
  let doc = session.doc()
  ignore(session.highlight_to(doc.line_count()))
  Array::makei(doc.line_count(), i => {
    let line = doc.get_line(i).unwrap()
    let styles : Array[String?] = Array::make(line.length(), None)
    for span in session.line_spans(i).unwrap_or([]) {
      for at in span.start..<span.end {
        styles[at] = span.style
      }
    }
    styles
  })
}

///|
let samples : Array[(String, String)] = [
  (
    "moonbit",
    (
      #|///|
      #|fn main {
      #|  let greeting = "hello"
      #|  // language = markdown
      #|  let doc =
      #|    #|# Notes for \{greeting}
      #|    #|
      #|    #|Some *emphasis* and a fence:
      #|    #|```python
      #|    #|def f(): return 1
      #|    #|```
      #|  println(doc)
      #|}
    ),
  ),
  (
    "markdown",
    (
      #|Title
      #|=====
      #|
      #|- item with `code`
      #|
      #|```js
      #|const x = /re/g;
      #|
      #|let y = `t ${x}`;
      #|```
      #|
      #|```css
      #|a { color: red; }
      #|```
      #|Subtitle
      #|--------
    ),
  ),
  (
    "python",
    (
      #|def f(x):
      #|    """A docstring
      #|
      #|    across a blank line."""
      #|    return x ** 2  # square
    ),
  ),
  ("javascript", "let a = 1;\n\n/* open\n\nclosed */ a += 2;\n"),
]

///|
test "the editor shows the tokens the tokenizer gives" {
  for sample in samples {
    let (language, text) = sample
    let session = @headless.Session::new(text, mode=spec(language))
    assert_eq(shown(session), expected(language, text), msg=language)
    session.dispose()
  }
}

///|
test "an edit re-highlights the lines that read ahead into it" {
  // Whether "Title" is a heading depends on the line after it.
  let session = @headless.Session::new("Title\nplain\nmore", mode=spec("md"))
  assert_eq(shown(session), expected("md", "Title\nplain\nmore"))
  let doc = session.doc()
  doc.replace_range(
    "=====",
    @selection.Pos::new(1, 0),
    to=@selection.Pos::new(1, 5),
  )
  assert_eq(shown(session), expected("md", "Title\n=====\nmore"))
  assert_true(shown(session)[0].all(s => s == Some("header")))
  // And an edit that opens a block comment re-highlights what follows.
  session.set_mode(spec("javascript"))
  doc.set_value("a;\nb;\nc;")
  ignore(shown(session))
  doc.replace_range("/*", @selection.Pos::new(0, 0))
  assert_eq(shown(session), expected("javascript", "/*a;\nb;\nc;"))
  session.dispose()
}

///|
test "borrowing that leads back to a native mode ends" {
  // Two native modes, each borrowing from the other through a MIME type.
  @native_mode.define_mode(registry, name="native-2")
  @mode.define_mime(
    "text/x-loop-a",
    @mode.ModeSpec::new("native", options={
      "language": Json::string("python"),
      "like": Json::string("text/x-loop-b"),
    }),
  )
  @mode.define_mime(
    "text/x-loop-b",
    @mode.ModeSpec::new("native-2", options={
      "language": Json::string("python"),
      "like": Json::string("text/x-loop-a"),
    }),
  )
  let config = @mode.ModeConfig::new()
  let mode = @mode.get_mode(config, @mode.ModeSpec::new("text/x-loop-a"))
  debug_inspect(
    (mode.name, mode.line_comment),
    content=(
      #|("native", None)
    ),
  )
  // The config the caller passed is unchanged, so borrowing still works.
  inspect(config.extra.is_empty(), content="true")
}

///|
test "an unknown language is plain text" {
  let session = @headless.Session::new("let x = 1", mode=spec("cobol"))
  assert_true(shown(session)[0].all(s => s is None))
  session.dispose()
}

///|
test "styles are CodeMirror classes" {
  let tags = [
    @syntax.Tag::new(Keyword),
    @syntax.Tag::new(Variable).add(Declaration),
    @syntax.Tag::new(Variable).add(Readonly).add(Builtin),
    @syntax.Tag::new(Function),
    @syntax.Tag::new(Type).add(Builtin),
    @syntax.Tag::new(Heading),
    @syntax.Tag::new(Invalid),
  ]
  debug_inspect(
    tags.map(@native_mode.style),
    content=(
      #|["keyword", "def", "atom", "variable-2", "builtin", "header", "error"]
    ),
  )
}

///|
test "the native mode borrows comment syntax from the mode it is like" {
  // One map for every fake-c mode, so a change through an alias would show.
  let fake_props : Map[String, Json] = { "fold": Json::string("brace") }
  @mode.define_mode("fake-c", (_, _) => {
    @mode.Mode::new("fake-c", _ => panic(), line_comment="//", props=fake_props)
  })
  let config = @mode.ModeConfig::new()
  let like = @mode.get_mode(
    config,
    @mode.ModeSpec::new("native", options={
      "language": Json::string("js"),
      "like": Json::string("fake-c"),
    }),
  )
  debug_inspect(
    (like.name, like.line_comment, like.get_prop("fold")),
    content=(
      #|("native", Some("//"), Some(String("brace")))
    ),
  )
  let alone = @mode.get_mode(config, spec("css"))
  debug_inspect(alone.line_comment, content="None")
  // Without `like`, the language's own name is used, not the alias.
  @mode.define_mode("python", (_, _) => {
    @mode.Mode::new("python", _ => panic(), line_comment="#")
  })
  let py = @mode.get_mode(config, spec("PY"))
  debug_inspect(
    py.line_comment,
    content=(
      #|Some("#")
    ),
  )
  // Changing the native mode's properties leaves the borrowed ones alone.
  like.props["fold"] = Json::string("indent")
  debug_inspect(
    @mode.get_mode(config, @mode.ModeSpec::new("fake-c")).get_prop("fold"),
    content=(
      #|Some(String("brace"))
    ),
  )
}
