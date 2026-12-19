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
test "factor re-tokenizes through strings, vocabularies and stack effects" {
  let text =
    #|USING: kernel math
    #|  sequences ;
    #|: sq ( x
    #|  -- y ) dup * ;
    #|"two
    #|lines" print
    #|STRING: banner
    #|Hello
    #|;
    #|TUPLE: point x y ;
  let counts = check("factor", text, [
    // Closing the vocabulary list early.
    (0, 1, "USING: kernel ;"),
    // Opening a string that runs to the end.
    (2, 3, ": sq \"open"),
    // Removing the end of a STRING: block.
    (8, 9, ""),
    (9, 10, "TUPLE: point"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 8, 1, 1]
    ),
  )
}

///|
test "gas re-tokenizes through block comments" {
  let text =
    #|main:
    #|  movl $1, %eax
    #|  /* block
    #|  still */ ret
    #|  pushq %rbp
  let counts = check("gas", text, [
    (1, 2, "  /* opened"),
    (3, 4, "  ret"),
    (0, 1, "x = 5"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 1]
    ),
  )
}

///|
test "wast re-tokenizes through nested block comments" {
  let text =
    #|(module
    #|  (; outer (; inner ;)
    #|     still ;)
    #|  (func $f (result i32)
    #|    i32.const 1))
  let counts = check("wast", text, [
    (2, 3, "     still (; deeper ;)"),
    (1, 2, "  ;; line"),
    (3, 4, "  (; open"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 2]
    ),
  )
}

///|
test "eiffel re-tokenizes through verbatim and continued strings" {
  let text =
    #|class HELLO
    #|feature
    #|  s := "[
    #|    text
    #|  ]"
    #|  t := "a %
    #|    %b"
    #|  x := 1
    #|end
  let counts = check("eiffel", text, [
    (4, 5, "  ]x\""),
    (2, 3, "  s := \"xy{"),
    (5, 6, "  t := \"a\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 7, 2]
    ),
  )
}

///|
test "dylan re-tokenizes through headers, comments and strings" {
  let text =
    #|Module: hello
    #|Author: me
    #|
    #|define method f () /* a /* b */
    #|  c */ 1
    #|end method;
    #|format-out("x\
    #|y");
  let counts = check("dylan", text, [
    (2, 3, "Synopsis: more"),
    (4, 5, "  c */ */ 2"),
    (6, 7, "format-out(\"x\");"),
    (0, 1, "define constant $x = 1;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 1, 2, 3]
    ),
  )
}

///|
test "sas re-tokenizes through statements, comments and strings" {
  let text =
    #|data out;
    #|  x = 1;
    #|  * comment
    #|    continued;
    #|  title "two
    #|lines";
    #|run;
  let counts = check("sas", text, [
    (1, 2, "  x = 1"),
    (3, 4, "    still"),
    (4, 5, "  title \"one\";"),
    (0, 1, "/* open"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 3, 3, 7]
    ),
  )
}
