///|
test "tags pack a type and modifiers" {
  let tag = @syntax.Tag::new(Type).add(Declaration).add(Builtin)
  inspect(tag, content="type+declaration+builtin")
  inspect(tag.token_type() == Type, content="true")
  inspect(tag.has(Doc), content="false")
  for t in @syntax.token_types {
    assert_eq(@syntax.Tag::new(t).token_type(), t)
  }
}

///|
test "the sink skips gaps and merges equal neighbours" {
  let sink = @syntax.TokenSink::new(Abort)
  let s = @syntax.Tag::new(String)
  sink.push(0, 1, s)
  sink.push(1, 3, s)
  sink.push(3, 3, @syntax.Tag::new(Keyword))
  sink.push(4, 5, s)
  sink.push(5, 6, @syntax.Tag::new(Escape))
  inspect(
    @syntax.render_line("\"ab c\\n", sink.tokens()),
    content=(
      #|[string "ab] [string c][escape \]n
    ),
  )
}

///|
test "codemirror styles map through the table" {
  let cases = [
    "keyword", "def", "builtin", "variable-3", "header header-1", "comment variable-2",
    "string url", "link image image-alt-text", "comment doc", "bracket", "tlv-tab",
  ]
  let out = StringBuilder()
  for style in cases {
    let tag = @syntax.tag_of_codemirror_style(style)
    out.write_string(
      "\{style} -> \{tag.map(t => t.to_string()).unwrap_or("-")}\n",
    )
  }
  inspect(
    out.to_string(),
    content=(
      #|keyword -> keyword
      #|def -> variable+declaration
      #|builtin -> type+builtin
      #|variable-3 -> type
      #|header header-1 -> heading
      #|comment variable-2 -> comment
      #|string url -> string
      #|link image image-alt-text -> link
      #|comment doc -> comment+doc
      #|bracket -> punctuation
      #|tlv-tab -> -
      #|
    ),
  )
}

///|
/// A toy mode: `(` opens a nesting level and `)` closes one; the state is the
/// depth. Text inside parentheses is a string.
fn depth_mode() -> @syntax.Mode[Int32] {
  @syntax.Mode::new("depth", initial=0, tokenize_line=(line, depth, sink) => {
    let mut depth = depth
    for i in 0..<line.length() {
      match line[i] {
        '(' => depth += 1
        ')' => depth = if depth > 0 { depth - 1 } else { 0 }
        _ => if depth > 0 { sink.push(i, i + 1, @syntax.Tag::new(String)) }
      }
    }
    depth
  })
}

///|
test "erasing interns equal states to equal ids" {
  let tokenizer = depth_mode().tokenizer()
  let (_, states) = tokenizer.tokenize_lines(
    @syntax.lines("(a\n(b\n)\nc)\n(")[:],
    Abort,
  )
  debug_inspect(
    states.map(s => s.to_string()),
    content=(
      #|["#0", "#1", "#2", "#1", "#0", "#1"]
    ),
  )
  inspect(tokenizer.state_count(), content="3")
}

///|
test "lines split at every line ending" {
  debug_inspect(
    @syntax.lines("a\r\nb\rc\n").map(l => l.to_owned()),
    content=(
      #|["a", "b", "c", ""]
    ),
  )
}

///|
test "embedded tokens shift, and lookahead is the tighter limit" {
  let peek = @syntax.Mode::new("peek", initial=(), lookahead=2, tokenize_line=(
    line,
    _,
    sink,
  ) => {
    // Mark the line as a keyword when the next line says so.
    if sink.next_line(1) is Some("keyword") {
      sink.push(0, line.length(), @syntax.Tag::new(Keyword))
    }
  }).tokenizer()
  let host = @syntax.Mode::new("host", initial=peek.initial, lookahead=1, tokenize_line=(
    line,
    inner,
    sink,
  ) => sink.embed(2, peek, line[2:], inner)).tokenizer()
  let text = "> one\nkeyword"
  inspect(
    @syntax.render(text, host.tokenize(text)[:]),
    content=(
      #|1|> [keyword one]
      #|2|keyword
      #|
    ),
  )
}

///|
test "panic reading past the declared lookahead" {
  let greedy = @syntax.Mode::new("greedy", initial=(), lookahead=1, tokenize_line=(
    _,
    _,
    sink,
  ) => ignore(sink.next_line(2))).tokenizer()
  ignore(greedy.tokenize("a\nb\nc"))
}

///|
/// A mode that pushes tokens backwards and past the end of its line, and
/// reads further ahead than it declared.
fn careless() -> @syntax.Tokenizer {
  @syntax.Mode::new("careless", initial=(), tokenize_line=(line, state, sink) => {
    sink.push(2, 4, @syntax.Tag::new(Keyword))
    sink.push(0, 3, @syntax.Tag::new(String))
    sink.push(3, line.length() + 5, @syntax.Tag::new(Comment))
    ignore(sink.next_line(1))
    state
  }).tokenizer()
}

///|
test "a lenient sink trims a careless mode's tokens instead of aborting" {
  let sink = @syntax.TokenSink::new(Repair)
  ignore(careless().tokenize_line("abcdef", careless().initial, sink))
  inspect(
    @syntax.render_line("abcdef", sink.tokens()),
    content=(
      #|ab[keyword cd][comment ef]
    ),
  )
  inspect(
    sink.mistakes(),
    content=(
      #|3
    ),
  )
  let tokens = careless().tokenize_lines(@syntax.lines("abcdef\nxy")[:], Repair).0
  inspect(
    tokens.length(),
    content=(
      #|2
    ),
  )
}

///|
test "panic a strict sink aborts on a token out of order" {
  let sink = @syntax.TokenSink::new(Abort)
  ignore(careless().tokenize_line("abcdef", careless().initial, sink))
}

///|
/// Reads one line ahead and tags the line `heading` when one follows.
fn peeking() -> @syntax.Tokenizer {
  @syntax.Mode::new("peeking", initial=(), lookahead=1, tokenize_line=(
    line,
    state,
    sink,
  ) => {
    if sink.next_line(1) is Some(_) {
      sink.push(0, line.length(), @syntax.Tag::new(Heading))
    }
    state
  }).tokenizer()
}

///|
test "an embedded mode reads no further than its host allows" {
  let inner = peeking()
  let host = @syntax.Mode::new("host", initial=(), tokenize_line=(
    line,
    state,
    sink,
  ) => {
    ignore(sink.embed(0, inner, line, inner.initial))
    state
  }).tokenizer()
  // The host declares no lookahead: to the embedded mode the document ends
  // at every line, so nothing aborts and nothing is a heading.
  inspect(
    host.tokenize("a\nb").map(t => t.length()),
    content=(
      #|[0, 0]
    ),
  )
  inspect(
    peeking().tokenize("a\nb").map(t => t.length()),
    content=(
      #|[1, 0]
    ),
  )
}

///|
/// Pushes one token over the whole slice it is given.
fn whole() -> @syntax.Tokenizer {
  @syntax.Mode::new("whole", initial=(), tokenize_line=(line, state, sink) => {
    sink.push(0, line.length(), @syntax.Tag::new(String))
    state
  }).tokenizer()
}

///|
/// A host that embeds `inner` wrongly: at `at`, over `slice` of its own
/// choosing.
fn careless_host(
  at : Int32,
  slice : (StringView) -> StringView,
) -> @syntax.Tokenizer {
  let inner = whole()
  @syntax.Mode::new("host", initial=(), tokenize_line=(line, state, sink) => {
    ignore(sink.embed(at, inner, slice(line), inner.initial))
    state
  }).tokenizer()
}

///|
fn repaired(tokenizer : @syntax.Tokenizer, line : String) -> String {
  let sink = @syntax.TokenSink::new(Repair)
  ignore(tokenizer.tokenize_line(line, tokenizer.initial, sink))
  "\{@syntax.render_line(line, sink.tokens())} (\{sink.mistakes()} mistakes)"
}

///|
test "an embedded mode cannot write outside its host's line" {
  // The host passes its whole line instead of the slice after `at`.
  inspect(
    repaired(careless_host(2, line => line), "abc"),
    content=(
      #|ab[string c] (1 mistakes)
    ),
  )
  // A negative offset.
  inspect(
    repaired(careless_host(-2, line => line[1:]), "abc"),
    content=(
      #|[string ab]c (1 mistakes)
    ),
  )
  // An offset past the line.
  inspect(
    repaired(careless_host(9, line => line), "abc"),
    content=(
      #|abc (2 mistakes)
    ),
  )
}

///|
test "a huge end offset does not wrap around" {
  let inner = @syntax.Mode::new("huge", initial=(), tokenize_line=(
    _,
    state,
    sink,
  ) => {
    sink.push(0, 0x7fffffff, @syntax.Tag::new(Keyword))
    state
  }).tokenizer()
  let host = @syntax.Mode::new("host", initial=(), tokenize_line=(
    line,
    state,
    sink,
  ) => {
    ignore(sink.embed(1, inner, line[1:], inner.initial))
    state
  }).tokenizer()
  inspect(
    repaired(host, "abcd"),
    content=(
      #|a[keyword bcd] (1 mistakes)
    ),
  )
}

///|
test "panic an abort sink stops an embedded token past the line" {
  ignore(careless_host(2, line => line).tokenize("abc"))
}
