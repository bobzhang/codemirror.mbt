///|
/// A tokenizer that marks every line with `tag`.
fn marker(name : String, tag : @syntax.TokenType) -> @syntax.Tokenizer {
  @syntax.Mode::new(name, initial=(), tokenize_line=(line, state, sink) => {
    sink.push(0, line.length(), @syntax.Tag::new(tag))
    state
  }).tokenizer()
}

///|
/// A language whose tokenizer marks every line with `tag`.
fn marking(
  name : String,
  aliases : ReadOnlyArray[String],
  tag : @syntax.TokenType,
) -> @syntax.Language {
  @syntax.Language::new(name, aliases~, build=_ => marker(name, tag))
}

///|
/// A language that highlights each line in the language `inner` names, as
/// a Markdown fence does, or leaves it plain when the registry has none. It
/// looks the language up when a line needs it, as a mode should.
fn hosting(inner : String) -> @syntax.Language {
  @syntax.Language::new("host", build=resolve => {
    @syntax.Mode::new("host", initial=(), tokenize_line=(line, state, sink) => {
      if resolve(inner) is Some(t) {
        ignore(sink.embed(0, t, line, t.initial))
      }
      state
    }).tokenizer()
  })
}

///|
/// A language that looks `inner` up while it is being built, which a mode
/// should not do, and embeds it when found.
fn eager(name : String, inner : String) -> @syntax.Language {
  @syntax.Language::new(name, build=resolve => {
    let embedded = resolve(inner)
    @syntax.Mode::new(name, initial=(), tokenize_line=(line, state, sink) => {
      match embedded {
        Some(t) => ignore(sink.embed(0, t, line, t.initial))
        None => sink.push(0, line.length(), @syntax.Tag::new(Comment))
      }
      state
    }).tokenizer()
  })
}

///|
fn registry(languages : Array[@syntax.Language]) -> @syntax.Registry {
  @syntax.Registry::new(languages) catch {
    clash => abort("unexpected clash: \{clash}")
  }
}

///|
fn render_with(registry : @syntax.Registry, name : String) -> String {
  let text = "x = 1"
  guard registry.tokenizer(name) is Some(t) else { return "-" }
  @syntax.render_line(text, t.tokenize(text)[0][:])
}

///|
test "a registry finds languages by name or alias, in any case" {
  let registry = registry([
    marking("python", ["py", "python3"], Keyword),
    marking("ruby", ["rb"], String),
  ])
  let found = ["python", "PY", "Python3", "rb", "Ruby", "perl", ""].map(name => {
    "\{name}: \{registry.tokenizer(name).map(t => t.name).unwrap_or("-")}"
  })
  debug_inspect(
    found,
    content=(
      #|[
      #|  "python: python",
      #|  "PY: python",
      #|  "Python3: python",
      #|  "rb: ruby",
      #|  "Ruby: ruby",
      #|  "perl: -",
      #|  ": -",
      #|]
    ),
  )
  debug_inspect(
    registry.names(),
    content=(
      #|["python", "py", "python3", "ruby", "rb"]
    ),
  )
}

///|
test "each lookup builds a new tokenizer" {
  let registry = registry([marking("python", [], Keyword)])
  guard registry.tokenizer("python") is Some(a) else { fail("no python") }
  guard registry.tokenizer("python") is Some(b) else { fail("no python") }
  inspect(physical_equal(a, b), content="false")
}

///|
test "embedded languages resolve in the same registry" {
  let with_python = registry([hosting("python"), marking("python", [], Keyword)])
  // This registry knows only the host, so the line it would embed stays
  // plain.
  let without = registry([hosting("python")])
  debug_inspect(
    [render_with(with_python, "host"), render_with(without, "host")],
    content=(
      #|["[keyword x = 1]", "x = 1"]
    ),
  )
}

///|
test "a cycle of eager lookups ends in plain text" {
  // `a` looks up `b` while it is built, and `b` looks up `a`: the inner
  // lookup of `a` finds it still building and gets None, so that `b` marks
  // its lines as comments, and `a` embeds it.
  let pair = registry([eager("a", "b"), eager("b", "a")])
  // A language that looks itself up gets None the same way.
  let selfish = registry([eager("self", "self")])
  debug_inspect(
    [
      render_with(pair, "a"),
      render_with(pair, "b"),
      render_with(selfish, "self"),
    ],
    content=(
      #|["[comment x = 1]", "[comment x = 1]", "[comment x = 1]"]
    ),
  )
}

///|
test "two languages may not share a name" {
  let clash = try {
    ignore(
      @syntax.Registry::new([
        marking("javascript", ["js"], Keyword),
        marking("jsx", ["JS"], Keyword),
      ]),
    )
    None
  } catch {
    clash => Some(clash)
  }
  debug_inspect(
    clash,
    content=(
      #|Some(NameClash(name="JS", first="javascript", second="jsx"))
    ),
  )
  inspect(
    clash.unwrap(),
    content=(
      #|the name JS belongs to both javascript and jsx
    ),
  )
  // The same language listed twice is a clash as well.
  let twice = [marking("python", [], Keyword)]
  let repeated = try {
    ignore(@syntax.Registry::new([..twice, ..twice]))
    None
  } catch {
    clash => Some(clash)
  }
  inspect(
    repeated.unwrap(),
    content=(
      #|the name python belongs to both python and python
    ),
  )
  // A language may list its own name again.
  let again = registry([marking("python", ["PYTHON", "py"], Keyword)])
  debug_inspect(
    again.names(),
    content=(
      #|["python", "PYTHON", "py"]
    ),
  )
}

///|
test "panic a language may not have an empty alias" {
  ignore(marking("python", ["py", ""], Keyword))
}
