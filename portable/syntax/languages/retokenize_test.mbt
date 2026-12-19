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
  let (tokens, states) = tokenizer.tokenize_lines(lines[:], Abort)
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
  let sink = @syntax.TokenSink::new(Abort, next_line=n => lines.get(current + n))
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
test "moonbit re-tokenizes the edited lines and the line above" {
  let counts = check("moonbit", moonbit_text, [
    (4, 5, "  match \"unterminated"),
    (8, 8, "fn extra() -> Unit {}\nlet y = 'c'"),
    (0, 3, ""),
    (16, 17, "}\n// trailing"),
  ])
  // Without a `// language` comment the state never changes, so each pass
  // stops right after the edit; it starts one line above it, because the
  // registry's MoonBit reads one line ahead for embedded languages.
  debug_inspect(
    counts,
    content=(
      #|[2, 3, 0, 3]
    ),
  )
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
let injected_text : String =
  #|let data =
  #|  // language = markdown
  #|  #|# Title
  #|  #|
  #|  #|Some *text* with `code`.
  #|  #|Heading
  #|  #|---
  #|  #|```moonbit
  #|  #|let x = 1
  #|  #|```
  #|let y = 2

///|
test "a `// language` block re-tokenizes like a fresh run" {
  let counts = check("moonbit", injected_text, [
    // Underlining inside the block changes the line above it (lookahead).
    (4, 4, "  #|==="),
    // Removing the directive turns the block back into plain strings.
    (1, 2, ""),
    // Breaking the block ends the injection early.
    (5, 6, "let z = 3"),
    // Closing the embedded fence early.
    (8, 9, "  #|```"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 10, 7, 4]
    ),
  )
}

///|
test "a `// language` comment injects into the next `#|` block" {
  let tokenizer = @languages.tokenizer("moonbit").unwrap()
  let source =
    #|let data =
    #|  // language = markdown
    #|  #|# Title
    #|  #|Heading
    #|  #|===
    #|  #|```moonbit
    #|  #|let x = "a"
    #|  #|```
    #|let after = 1
    #|// language: unknown
    #|  #|# not markdown
    #|// language = MarkDown
    #|
    #|  #|# blank line cancelled it
    #|// language = markdown
    #|let doc =
    #|  #|*kept across the let*
    #|// language = md
    #|let inline = #|Heading
    #|  #|===
    #|let other = #|*the block ended above*
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|[keyword let] [variable+declaration data] [operator =]
      #|2|  [comment // language = markdown]
      #|3|  [string #|][heading # Title]
      #|4|  [string #|][heading Heading]
      #|5|  [string #|][heading ===]
      #|6|  [string #|][meta ```moonbit]
      #|7|  [string #|][keyword let] [variable+declaration x] [operator =] [string "a"]
      #|8|  [string #|][meta ```]
      #|9|[keyword let] [variable+declaration after] [operator =] [number 1]
      #|10|[comment // language: unknown]
      #|11|  [string #|# not markdown]
      #|12|[comment // language = MarkDown]
      #|13|
      #|14|  [string #|# blank line cancelled it]
      #|15|[comment // language = markdown]
      #|16|[keyword let] [variable+declaration doc] [operator =]
      #|17|  [string #|][emphasis *kept across the let*]
      #|18|[comment // language = md]
      #|19|[keyword let] [variable+declaration inline] [operator =] [string #|][heading Heading]
      #|20|  [string #|][heading ===]
      #|21|[keyword let] [variable+declaration other] [operator =] [string #|*the block ended above*]
      #|
    ),
  )
  // Without a resolver the directive is only a comment.
  inspect(
    @syntax.render(source, @moonbit.mode().tokenizer().tokenize(source)[:])
    .split("\n")
    .take(4)
    .collect()
    .join("\n"),
    content=(
      #|1|[keyword let] [variable+declaration data] [operator =]
      #|2|  [comment // language = markdown]
      #|3|  [string #|# Title]
      #|4|  [string #|Heading]
    ),
  )
}

///|
test "an indented Markdown fence reads ahead without its indentation" {
  let tokenizer = @languages.tokenizer("markdown").unwrap()
  let source =
    #|   ```markdown
    #|   Heading
    #|   ===
    #|   ```
    #|Heading
    #|   ```
  inspect(
    @syntax.render(source, tokenizer.tokenize(source)[:]),
    content=(
      #|1|   [meta ```markdown]
      #|2|   [heading Heading]
      #|3|   [heading ===]
      #|4|   [meta ```]
      #|5|Heading
      #|6|   [meta ```]
      #|
    ),
  )
}

// Functional and Lisp-family languages: nested block comments, whose depth
// lives in the state, and strings that span lines.

///|
let haskell_text : String =
  #|module Main where
  #|{- a {- nested -} comment -}
  #|main :: IO ()
  #|main = do
  #|  putStrLn "a gap \
  #|    \continues"
  #|  print 1
  #|-- end

///|
test "haskell re-tokenizes nested comments and string gaps" {
  let counts = check("haskell", haskell_text, [
    // Unbalancing the nesting comments out the rest of the document.
    (1, 2, "{- a {- nested comment -}"),
    // Closing the outer level again restores it.
    (1, 2, "{- a {- nested -} -} -}"),
    // Breaking the gap ends the string on its line.
    (4, 5, "  putStrLn \"a gap\""),
    // A pragma that never closes.
    (0, 0, "{-# LANGUAGE GADTs"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[7, 1, 2, 9]
    ),
  )
}

///|
let haskell_literate_text : String =
  #|Prose.
  #|> main = print 42
  #|More prose.
  #|\begin{code}
  #|f x = x {- open
  #|-}
  #|\end{code}
  #|> g = 1

///|
test "haskell-literate re-tokenizes code blocks and comments across prose" {
  let counts = check("haskell-literate", haskell_literate_text, [
    // Removing `\end{code}` turns the rest into code.
    (6, 7, ""),
    // A comment opened on a bird-track line runs through the prose.
    (1, 2, "> main = {- open"),
    // Removing `\begin{code}` turns the block into prose.
    (3, 4, "Prose again."),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 7, 4]
    ),
  )
}

///|
let elm_text : String =
  #|module Main exposing (..)
  #|{- outer {- inner -} -}
  #|main =
  #|  text """multi
  #|line"""
  #|shader = [glsl| void main() {
  #|} |]
  #|f x = x

///|
test "elm re-tokenizes nested comments, triple strings and shaders" {
  let counts = check("elm", elm_text, [
    (1, 2, "{- outer {- inner -}"),
    (3, 4, "  text \"\"\"multi \"\"\""),
    (6, 7, "}"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[7, 5, 2]
    ),
  )
}

///|
let ocaml_text : String =
  #|(* a (* nested *) comment *)
  #|let s = "two
  #|lines"
  #|let q = {id|quoted
  #||} is not the end
  #||id}
  #|let x = 1

///|
test "ocaml re-tokenizes nested comments and quoted strings" {
  let counts = check("ocaml", ocaml_text, [
    (0, 1, "(* a (* nested *) comment"),
    (1, 2, "let s = \"one\""),
    (5, 6, "|other}"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[7, 6, 2]
    ),
  )
}

///|
let fsharp_text : String =
  #|let s = """triple
  #|"quoted" """
  #|let v = @"C:\
  #|path"
  #|(* block *)
  #|let x = 1

///|
test "fsharp re-tokenizes triple-quoted and verbatim strings" {
  let counts = check("fsharp", fsharp_text, [
    (1, 2, "\"quoted\""),
    (3, 4, "path\"\" still"),
    (4, 5, "(* open"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 3, 2]
    ),
  )
}

///|
let erlang_text : String =
  #|-module(foo).
  #|f() ->
  #|    {error, "multi
  #| line"},
  #|    'multi
  #| atom'.
  #|g() -> ok.

///|
test "erlang re-tokenizes strings and quoted atoms" {
  let counts = check("erlang", erlang_text, [
    (3, 4, " line still open"),
    (4, 5, "    'closed',"),
    (2, 3, "    {error, \"one\"},"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 3, 5]
    ),
  )
}

///|
let clojure_text : String =
  #|(defn f
  #|  "doc
  #|  string"
  #|  [x]
  #|  #_(ignored
  #|     (form))
  #|  (inc x))

///|
test "clojure re-tokenizes strings and discarded forms" {
  let counts = check("clojure", clojure_text, [
    (2, 3, "  string still open"),
    (5, 6, "     (form)"),
    (4, 5, "  #_"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 2, 2]
    ),
  )
}

///|
let scheme_text : String =
  #|#| outer #| inner |#
  #|   still outer |#
  #|(define (f x)
  #|  #;(commented
  #|     out)
  #|  (display "two
  #|lines"))

///|
test "scheme re-tokenizes nested comments and datum comments" {
  let counts = check("scheme", scheme_text, [
    (1, 2, "   still inner |#"),
    (4, 5, "     (still out)"),
    (6, 7, "lines))"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 3, 1]
    ),
  )
}

///|
let commonlisp_text : String =
  #|#| outer #| inner |#
  #|   still outer |#
  #|(defun f (x)
  #|  "doc
  #|string"
  #|  (* x x))

///|
test "commonlisp re-tokenizes nested comments and strings" {
  let counts = check("commonlisp", commonlisp_text, [
    (1, 2, "   still inner |#"),
    (3, 4, "  \"doc\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 3]
    ),
  )
}

///|
let julia_text : String =
  #|#= outer #= inner =#
  #|   still outer =#
  #|function f(x)
  #|  s = """triple $(x)
  #|  more"""
  #|  return s
  #|end

///|
test "julia re-tokenizes nested comments and triple-quoted strings" {
  let counts = check("julia", julia_text, [
    (1, 2, "   still inner =#"),
    (4, 5, "  more"),
    (3, 4, "  s = \"one line\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 3, 4]
    ),
  )
}

///|
let r_text : String =
  #|x <- "two
  #|lines"
  #|r <- r"(raw
  #|)" text "
  #|)"
  #|f <- function(a) a

///|
test "r re-tokenizes strings and raw strings" {
  let counts = check("r", r_text, [
    (1, 2, "lines still open"),
    (3, 4, "still raw"),
    (2, 3, "r <- 'one'"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 2, 4]
    ),
  )
}
