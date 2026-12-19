// Compare the native MoonBit mode with CodeMirror's portable MoonBit mode on
// about 125k lines of real MoonBit, and measure what erasing the state type
// costs: each `raw` benchmark threads the mode's own state, each `erased`
// one goes through the interning `Tokenizer`.

///|
let copies : Int32 = 40

///|
let moonbit_text : String = {
  let out = StringBuilder()
  for _ in 0..<copies {
    out.write_string(source)
    out.write_char('\n')
  }
  out.to_string()
}

///|
/// The same source as Markdown: every 40 lines of MoonBit become a fenced
/// block between two short paragraphs, one of them an underlined heading.
let markdown_text : String = {
  let out = StringBuilder()
  let lines = @syntax.lines(moonbit_text)
  for i, line in lines {
    if i % 40 == 0 {
      if i > 0 {
        out.write_string("```\n\n")
      }
      out.write_string(
        "Section \{i / 40}\n---\n\nSome *prose* with `code`.\n\n```moonbit\n",
      )
    }
    out.write_view(line)
    out.write_char('\n')
  }
  out.write_string("```\n")
  out.to_string()
}

///|
/// `Tokenizer::tokenize`, but threading the mode's own state: the same
/// line split, sink and per-line arrays, without interning.
fn[S] raw(
  mode : @syntax.Mode[S],
  text : String,
) -> (Array[Array[@syntax.Token]], Array[S]) {
  let lines = @syntax.lines(text)
  let mut current = 0
  let sink = @syntax.TokenSink::new(Abort, next_line=n => lines.get(current + n))
  let tokens = Array(capacity=lines.length())
  let states = Array(capacity=lines.length() + 1)
  let mut state = mode.initial
  states.push(state)
  for i, line in lines {
    current = i
    state = (mode.tokenize_line)(line, state, sink)
    tokens.push(sink.take())
    states.push(state)
  }
  (tokens, states)
}

///|
test "codemirror moonbit mode" (b : @bench.T) {
  b.bench(() => b.keep(@codemirror_moonbit.tokenize(moonbit_text)), count=5)
}

///|
test "native moonbit, erased" (b : @bench.T) {
  b.bench(
    () => b.keep(@moonbit.mode().tokenizer().tokenize(moonbit_text)),
    count=5,
  )
}

///|
test "native moonbit, erased, with language injection" (b : @bench.T) {
  let tokenizer = @languages.tokenizer("moonbit").unwrap()
  b.bench(() => b.keep(tokenizer.tokenize(moonbit_text)), count=5)
}

///|
test "native moonbit, raw" (b : @bench.T) {
  let mode = @moonbit.mode()
  b.bench(() => b.keep(raw(mode, moonbit_text)), count=5)
}

///|
test "markdown with moonbit fences, erased" (b : @bench.T) {
  let tokenizer = @languages.tokenizer("markdown").unwrap()
  b.bench(() => b.keep(tokenizer.tokenize(markdown_text)), count=5)
}

///|
test "markdown with moonbit fences, raw" (b : @bench.T) {
  let mode = @markdown.mode(resolve=@languages.tokenizer)
  b.bench(() => b.keep(raw(mode, markdown_text)), count=5)
}
