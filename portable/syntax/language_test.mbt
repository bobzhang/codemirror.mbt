///|
/// A language whose tokenizer marks every line with `tag`.
fn marking(
  name : String,
  aliases : ReadOnlyArray[String],
  tag : @syntax.TokenType,
) -> @syntax.Language {
  {
    name,
    aliases,
    build: _ => {
      @syntax.Mode::new(name, initial=(), tokenize_line=(line, state, sink) => {
        sink.push(0, line.length(), @syntax.Tag::new(tag))
        state
      }).tokenizer()
    },
  }
}

///|
/// A language that highlights each line in the language `inner` names, as
/// a Markdown fence does, or leaves it plain when the registry has none.
fn hosting(inner : String) -> @syntax.Language {
  {
    name: "host",
    aliases: [],
    build: resolve => {
      let embedded = resolve(inner)
      @syntax.Mode::new("host", initial=(), tokenize_line=(line, state, sink) => {
        if embedded is Some(t) {
          ignore(sink.embed(0, t, line, t.initial))
        }
        state
      }).tokenizer()
    },
  }
}

///|
test "a registry finds languages by name or alias, in any case" {
  let registry = @syntax.Registry::new([
    marking("python", ["py", "python3"], Keyword),
    marking("ruby", ["rb"], String),
  ])
  let found = ["python", "PY", "Python3", "rb", "Ruby", "perl", ""].map(name => {
    "\{name}: \{registry.tokenizer(name).map(t => t.name).unwrap_or("-")}"
  })
  inspect(
    found,
    content=(
      #|[python: python, PY: python, Python3: python, rb: ruby, Ruby: ruby, perl: -, : -]
    ),
  )
  inspect(
    registry.names(),
    content=(
      #|[python, py, python3, ruby, rb]
    ),
  )
}

///|
test "each lookup builds a new tokenizer" {
  let registry = @syntax.Registry::new([marking("python", [], Keyword)])
  guard registry.tokenizer("python") is Some(a) else { fail("no python") }
  guard registry.tokenizer("python") is Some(b) else { fail("no python") }
  inspect(physical_equal(a, b), content="false")
}

///|
test "embedded languages resolve in the same registry" {
  let text = "x = 1"
  let with_python = @syntax.Registry::new([
    hosting("python"),
    marking("python", [], Keyword),
  ])
  let without = @syntax.Registry::new([hosting("python")])
  let rendered = [with_python, without].map(registry => {
    guard registry.tokenizer("host") is Some(host) else { abort("no host") }
    @syntax.render(text, host.tokenize(text)[:])
  })
  // The second registry knows only the host, so the line it would embed
  // stays plain.
  inspect(
    rendered,
    content=(
      #|[1|[keyword x = 1]
      #|, 1|x = 1
      #|]
    ),
  )
}

///|
test "panic a name two languages share aborts" {
  ignore(
    @syntax.Registry::new([
      marking("javascript", ["js"], Keyword),
      marking("jsx", ["JS"], Keyword),
    ]),
  )
}
