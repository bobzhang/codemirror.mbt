// Re-tokenizing after an edit must give exactly what tokenizing the edited
// document from scratch gives. The incremental pass starts `lookahead` lines
// above the edit, from the state saved there, and stops as soon as it
// reaches an unchanged line in the same state as before: state equality is
// what lets it stop.

///|
/// A tokenized document: its lines, the tokens of each line, and the state
/// at the start of each line plus the end.
priv struct Tokenized {
  lines : Array[StringView]
  tokens : Array[Array[@syntax.Token]]
  states : Array[@syntax.TokenizerState]
}

///|
fn scratch(tokenizer : @syntax.Tokenizer, text : String) -> Tokenized {
  let lines = @syntax.lines(text)
  let (tokens, states) = tokenizer.tokenize_lines(lines[:])
  { lines, tokens, states, }
}

///|
/// Replace lines `from..<to` of `old` with `inserted` and re-tokenize only
/// what the edit can change. Returns the result and how many lines were
/// tokenized again.
fn edit(
  tokenizer : @syntax.Tokenizer,
  old : Tokenized,
  from : Int32,
  to : Int32,
  inserted : Array[StringView],
) -> (Tokenized, Int32) {
  let lines = [..old.lines[:from], ..inserted, ..old.lines[to:]]
  let shift = inserted.length() - (to - from)
  let start = @cmp.maximum(from - tokenizer.lookahead, 0)
  let tokens = old.tokens[:start].to_owned()
  let states = old.states[:start + 1].to_owned()
  let mut current = start
  let sink = @syntax.TokenSink::new(next_line=n => lines.get(current + n))
  let mut state = old.states[start]
  let mut redone = 0
  while current < lines.length() {
    // Past the edit, an unchanged line in its old state, with unchanged
    // lines below it, tokenizes as before: reuse the rest.
    let old_index = current - shift
    if current >= from + inserted.length() && state == old.states[old_index] {
      for i in old_index..<old.lines.length() {
        tokens.push(old.tokens[i])
        states.push(old.states[i + 1])
      }
      break
    }
    state = tokenizer.tokenize_line(lines[current], state, sink)
    tokens.push(sink.take())
    states.push(state)
    redone += 1
    current += 1
  }
  ({ lines, tokens, states, }, redone)
}

///|
/// Apply each edit to `text` both ways and compare. Returns the number of
/// lines each incremental pass tokenized again.
fn check(
  language : String,
  text : String,
  edits : Array[(Int32, Int32, String)],
) -> Array[Int32] raise {
  let tokenizer = @languages.tokenizer(language).unwrap()
  let old = scratch(tokenizer, text)
  let counts = []
  for e in edits {
    let (from, to, replacement) = e
    let inserted = if replacement == "" {
      []
    } else {
      @syntax.lines(replacement)
    }
    let (incremental, redone) = edit(tokenizer, old, from, to, inserted)
    let edited = incremental.lines.map(l => l.to_owned()).join("\n")
    let fresh = scratch(tokenizer, edited)
    assert_eq(incremental.tokens, fresh.tokens)
    assert_eq(incremental.states, fresh.states)
    counts.push(redone)
  }
  counts
}

///|
let moonbit_text : String =
  #|///|
  #|/// A sample.
  #|pub fn[T : Show] Box::show(self : Box[T], x~ : Int) -> String {
  #|  let label = "value: \{self.value} \n"
  #|  match x {
  #|    0 => label
  #|    n => label + n.to_string()
  #|  }
  #|}
  #|
  #|struct Box[T] {
  #|  value : T
  #|}
  #|
  #|test {
  #|  inspect(Box::{ value: 1 }.show(x=2))
  #|}

///|
test "moonbit re-tokenizes only the edited line" {
  let counts = check("moonbit", moonbit_text, [
    (4, 5, "  match \"unterminated"),
    (8, 8, "fn extra() -> Unit {}\nlet y = 'c'"),
    (0, 3, ""),
    (16, 17, "}\n// trailing"),
  ])
  // MoonBit's state never changes, so each pass stops right after the edit.
  debug_inspect(counts, content="[1, 2, 0, 2]")
}

///|
let markdown_text : String =
  #|# Title
  #|
  #|Some *text* here
  #|and more.
  #|
  #|```moonbit
  #|let s = "a\{b}"
  #|fn f() -> Int { 1 }
  #|```
  #|
  #|- item
  #|  continued
  #|
  #|Last paragraph
  #|with two lines.
  #|
  #|~~~
  #|raw
  #|~~~

///|
test "markdown re-tokenizes through fences and underlines" {
  let counts = check("markdown", markdown_text, [
    // Underlining a paragraph line changes the line above it (lookahead).
    (4, 4, "==="),
    // Opening a fence changes every line until a fence closes.
    (1, 1, "```"),
    // Editing inside a fence changes the embedded MoonBit state.
    (7, 8, "fn g() -> String { \"x\" }"),
    // Removing the closing fence re-tokenizes the rest of the document.
    (8, 9, ""),
    // Emphasis left open runs to the end of the paragraph.
    (13, 14, "Last *paragraph"),
    // Replacing the whole document.
    (0, 19, "plain"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 10, 2, 11, 4, 1]
    ),
  )
}

///|
let css_text : String =
  #|/* header */
  #|.card {
  #|  color: red;
  #|  background: url(a.png);
  #|}
  #|
  #|@media screen {
  #|  a:hover { color: blue }
  #|}

///|
test "css re-tokenizes through comments and blocks" {
  let counts = check("css", css_text, [
    // Opening a comment runs to the end of the document.
    (1, 1, "/* open"),
    // Closing a block early changes the contexts below it.
    (3, 3, "}"),
    // A value edited in place.
    (2, 3, "  color: #fff;"),
    // A string continued by a backslash.
    (5, 5, "a { content: \"x\\"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[9, 3, 1, 5]
    ),
  )
}

///|
let scss_text : String =
  #|$size: 1px;
  #|.a {
  #|  &:hover { margin: #{$size}; }
  #|  // note
  #|}

///|
test "scss re-tokenizes nested rules" {
  let counts = check("scss", scss_text, [
    (2, 3, "  &:hover { margin: #{$size"),
    (0, 0, "/*"),
  ])
  debug_inspect(counts, content="[3, 6]")
}

///|
let javascript_text : String =
  #|/**
  #| * Doc.
  #| */
  #|export function f({ a, b = 1 }) {
  #|  const s = `x ${a} and
  #|  ${b}`
  #|  return s.replace(/a/g, "b")
  #|}
  #|class C {
  #|  m() { return 1 }
  #|}

///|
test "javascript re-tokenizes comments and template strings" {
  let counts = check("javascript", javascript_text, [
    // Closing the doc comment early.
    (1, 2, " */"),
    // Opening a template string runs to the next backtick.
    (6, 7, "  return `s"),
    // Editing inside the template's second line.
    (5, 6, "  ${b + 1}`"),
    // Unbalancing a brace changes every context below.
    (3, 4, "export function f({ a, b = 1 }) {{"),
    // A line in the class body.
    (9, 10, "  static n = 2"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 5, 1, 8, 2]
    ),
  )
}

///|
let typescript_text : String =
  #|interface Shape {
  #|  kind: "a" | "b";
  #|}
  #|const x: Shape = { kind: "a" };

///|
test "typescript re-tokenizes object types" {
  let counts = check("typescript", typescript_text, [
    (1, 2, "  kind: {"),
    (3, 4, "const x: Array<Shape> = [];"),
  ])
  debug_inspect(counts, content="[3, 1]")
}

///|
let jsx_text : String =
  #|const el = (
  #|  <div className="a">
  #|    {items.map(i => (
  #|      <li>{i}</li>
  #|    ))}
  #|    text
  #|  </div>
  #|)
  #|const y = a / b

///|
test "jsx re-tokenizes through elements and holes" {
  let counts = check("jsx", jsx_text, [
    // Closing the element early.
    (5, 6, "  </div>"),
    // Inside a hole inside an element.
    (3, 4, "      <li>{i + 1}</li>"),
    // An element opened and left open.
    (8, 9, "const y = <b>"),
    // Text in the element.
    (5, 6, "    more text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 1, 1, 1]
    ),
  )
}

///|
let continued_text : String =
  #|type Result =
  #|  | Foo
  #|  | number
  #|const el = <path d="M 0 0
  #|  L 10 10" />
  #|let a = 1
  #|foo()

///|
test "tsx re-tokenizes continued statements and attribute strings" {
  let counts = check("tsx", continued_text, [
    // A line that no longer continues the type.
    (2, 3, "let n = 2"),
    // Closing the attribute string on its first line.
    (3, 4, "const el = <path d=\"M 0 0\""),
    // Continuing the declaration on the next line.
    (6, 7, "  + foo()"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 4, 1]
    ),
  )
}
