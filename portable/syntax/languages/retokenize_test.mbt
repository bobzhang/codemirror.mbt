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
let rst_text : String =
  #|Title
  #|
  #|Some *text* here
  #|and more.
  #|
  #|.. code-block:: moonbit
  #|
  #|   fn f() -> Int {
  #|     1
  #|   }
  #|
  #|Literal::
  #|
  #|   kept as is
  #|
  #|.. a comment
  #|   continued
  #|
  #|Last line.

///|
test "rst re-tokenizes through underlines, directives and literal blocks" {
  let counts = check("rst", rst_text, [
    // Underlining a line makes the line above it a title (lookahead).
    (1, 1, "====="),
    // Removing the underline again.
    (4, 4, "---------"),
    // Editing inside a code block changes the embedded MoonBit state.
    (8, 9, "     \"open"),
    // Dedenting the body ends the code block early.
    (8, 9, "plain"),
    // Turning the comment into a directive.
    (15, 16, ".. note:: Now a directive"),
    // Opening a literal block over the rest of the document.
    (17, 17, "Code::\n\n   x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 5, 5, 6]
    ),
  )
}

///|
let stex_text : String =
  #|\section{Intro}
  #|Inline $x + y$ and
  #|\begin{equation}
  #|  a^2 + b^2 = c^2
  #|\end{equation}
  #|
  #|\begin{verbatim}
  #|raw $text
  #|\end{verbatim}
  #|Done.

///|
test "stex re-tokenizes through math and verbatim" {
  let counts = check("stex", stex_text, [
    // Math left open runs to the blank line.
    (1, 2, "Inline $x + y and"),
    // Removing `\end{equation}` keeps the rest in math.
    (4, 5, ""),
    // Opening a verbatim environment.
    (0, 0, "\\begin{verbatim}"),
    // Closing math inside the verbatim body changes nothing outside it.
    (7, 8, "raw $text$"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 5, 8, 1]
    ),
  )
}

///|
let textile_text : String =
  #|h1. Heading
  #|
  #|bq. A quote
  #|continued
  #|
  #|p. Text
  #|
  #|* list

///|
test "textile re-tokenizes through extended blocks" {
  let counts = check("textile", textile_text, [
    // An extended code block runs to the next signature.
    (2, 3, "bc.. code"),
    // Ending a block early with a blank line.
    (3, 4, " "),
    // A heading continued on the next line.
    (1, 1, "more heading"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 2, 1]
    ),
  )
}

///|
let troff_text : String =
  #|.TH TITLE 1
  #|Some \fBbold
  #|text\fR here
  #|.PP
  #|plain

///|
test "troff re-tokenizes through font changes" {
  let counts = check("troff", troff_text, [
    // A font left on runs until the next font escape.
    (2, 3, "text here"),
    (1, 2, "Some \\fIitalic"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2]
    ),
  )
}

///|
let mbox_text : String =
  #|From a@b.c Mon Jan 1 00:00:00 2017
  #|Subject: Hello
  #|  folded
  #|To: x@y.z
  #|
  #|Body
  #|From: not a header

///|
test "mbox re-tokenizes through folded headers" {
  let counts = check("mbox", mbox_text, [
    // Changing the field a fold continues.
    (1, 2, "Date: today"),
    // Ending the headers early with a blank line.
    (3, 4, " "),
    // Removing the envelope line.
    (0, 1, ""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 1]
    ),
  )
}

///|
let asciiarmor_text : String =
  #|-----BEGIN PGP MESSAGE-----
  #|Version: 1
  #|
  #|abcd
  #|-----END PGP MESSAGE-----
  #|after

///|
test "asciiarmor re-tokenizes through block boundaries" {
  let counts = check("asciiarmor", asciiarmor_text, [
    // A mismatched end leaves the block open.
    (4, 5, "-----END PGP SIGNATURE-----"),
    // Removing the blank line after the headers.
    (2, 3, ""),
    // Removing the opening line.
    (0, 1, ""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 1, 4]
    ),
  )
}

///|
let sass_text : String =
  #|.a
  #|  // comment
  #|  color: red
  #|.b
  #|  width: 1px

///|
test "sass re-tokenizes through indented comments" {
  let counts = check("sass", sass_text, [
    // Indenting the line after a comment makes it part of the comment.
    (2, 3, "    color: red"),
    // A block comment opened at the top level.
    (0, 0, "/* top"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2]
    ),
  )
}

///|
let stylus_text : String =
  #|body
  #|  color red
  #|  margin 0
  #|/* note */
  #|a
  #|  b 1

///|
test "stylus re-tokenizes through the selector lookahead" {
  let counts = check("stylus", stylus_text, [
    // An indented line under a declaration makes it a selector (lookahead).
    (2, 2, "    padding 1px"),
    // An unclosed block comment.
    (3, 4, "/* note"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 4]
    ),
  )
}

///|
let coffeescript_text : String =
  #|x = 1
  #|s = """
  #|  text #{x}
  #|"""
  #|###
  #|block
  #|###
  #|y = /re/g

///|
test "coffeescript re-tokenizes through heredocs and block comments" {
  let counts = check("coffeescript", coffeescript_text, [
    // Opening a string that the next quote closes.
    (0, 1, "x = 'open"),
    // Removing the end of the heredoc.
    (3, 4, ""),
    // Removing the end of the block comment.
    (6, 7, "still comment"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[8, 4, 2]
    ),
  )
}

///|
let livescript_text : String =
  #|/* a
  #|comment */
  #|re = //
  #|  ab # c
  #|//g
  #|x = \word

///|
test "livescript re-tokenizes through comments and heregexes" {
  let counts = check("livescript", livescript_text, [
    (1, 2, "still comment"),
    (4, 5, "  more"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 2]
    ),
  )
}
