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
let tcl_text : String =
  #|# setup \
  #|  still a comment
  #|proc greet {name} {
  #|  set msg "Hello,
  #|$name"
  #|  exec echo \
  #|    $msg
  #|}
  #|greet world

///|
test "tcl re-tokenizes through strings, comments and continuations" {
  let counts = check("tcl", tcl_text, [
    // Ending the comment's continuation frees the next line.
    (0, 1, "# setup"),
    // Closing the string on its first line.
    (3, 4, "  set msg \"Hello\""),
    // Opening a string that runs to the end.
    (8, 9, "greet \"world"),
    // Removing a continuation backslash.
    (5, 6, "  exec echo"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 6, 1, 2]
    ),
  )
}

///|
let puppet_text : String =
  #|/* header
  #|   comment */
  #|class web {
  #|  $motd = "Welcome
  #|  to ${::fqdn}"
  #|  $body = @("END")
  #|    Hello $name
  #|    | END
  #|  file { '/etc/motd': content => $motd }
  #|}

///|
test "puppet re-tokenizes through comments, strings and heredocs" {
  let counts = check("puppet", puppet_text, [
    // Closing the block comment on its first line.
    (0, 1, "/* header */"),
    // Closing the string on its first line.
    (3, 4, "  $motd = \"Welcome\""),
    // Removing the heredoc's end tag runs it to the end.
    (7, 8, "    | NOT_END"),
    // Opening a single-quoted string.
    (8, 9, "  file { '/etc/motd: content => $motd }"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 7, 3, 2]
    ),
  )
}

///|
let pig_text : String =
  #|/* Load
  #|   the data */
  #|A = LOAD 'in' AS (x:int);
  #|B = FILTER A BY x > 1;
  #|DUMP B;

///|
test "pig re-tokenizes through block comments" {
  let counts = check("pig", pig_text, [
    (0, 1, "/* Load */"),
    (2, 3, "A = LOAD 'in'; /* open"),
    (3, 4, "B = FILTER A BY x > 2;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3, 1]
    ),
  )
}

///|
let q_text : String =
  #|/ functions
  #|f:{x+1}
  #|/
  #|block comment
  #|\
  #|s:"two
  #|lines"
  #|g:f each 1 2 3

///|
test "q re-tokenizes through block comments, strings and the tail" {
  let counts = check("q", q_text, [
    // Turning the block opener into a line comment.
    (2, 3, "/ not a block"),
    // Closing the string on its first line.
    (5, 6, "s:\"one\""),
    // A lone backslash comments out the rest of the file.
    (1, 2, "\\"),
    // An ordinary edit.
    (7, 8, "g:f each til 3"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 3, 7, 1]
    ),
  )
}
