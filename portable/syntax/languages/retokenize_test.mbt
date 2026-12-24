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

///|
test "mathematica re-tokenizes through nested comments and strings" {
  let text =
    #|f[x_] := x^2
    #|(* outer (* inner *)
    #|   still outer *)
    #|s = "a
    #|  b"
    #|g[y_] := y
  let counts = check("mathematica", text, [
    // Opening a comment runs to the end of the document.
    (0, 1, "(* f[x_] := x^2"),
    // Closing the inner comment early leaves the outer one open.
    (1, 2, "(* outer *)"),
    // Removing the string's closing quote.
    (4, 5, "  b"),
    (5, 6, "g[y_] := \"y"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 2, 2, 1]
    ),
  )
}

///|
test "octave re-tokenizes through nested block comments" {
  let text =
    #|x = 1;
    #|%{
    #|  %{
    #|  inner
    #|  %}
    #|still comment
    #|%}
    #|y = 'a''b';
  let counts = check("octave", text, [
    (0, 1, "%{"),
    (2, 3, "  inner text"),
    (6, 7, "z = 2;"),
    (4, 5, " "),
  ])
  debug_inspect(
    counts,
    content=(
      #|[8, 5, 2, 4]
    ),
  )
}

///|
test "science modes re-tokenize through block comments and strings" {
  let cases : Array[(String, String, Array[(Int32, Int32, String)])] = [
    (
      "modelica",
      (
        #|model M "doc
        #|  more doc"
        #|  Real x; /* a
        #|  b */
        #|end M;
      ),
      [(0, 1, "model M \"doc\""), (2, 3, "  Real x;"), (3, 4, "  b")],
    ),
    (
      "yacas",
      (
        #|f(x) := x;
        #|/* a
        #|   b */
        #|"s
        #|t"
      ),
      [(1, 2, "/* a */"), (0, 1, "\"f(x)"), (4, 5, "t")],
    ),
    (
      "oz",
      (
        #|local X in
        #|  /* a
        #|  b */ X = 'at
        #|  om'
        #|end
      ),
      [(1, 2, "  a"), (2, 3, "  b */ X = 'atom'"), (0, 1, "/* local X in")],
    ),
    (
      "smalltalk",
      (
        #|at: i put: v
        #|  "a
        #|  b"
        #|  | t |
        #|  t := 'x
        #|  y'.
        #|  ^t
      ),
      [(0, 1, "  x foo"), (1, 2, "  \"a\""), (4, 5, "  t := 3.")],
    ),
    (
      "ecl",
      (
        #|x := 1;
        #|/* a
        #|   b */
        #|s := 'a \
        #|  b';
      ),
      [(1, 2, "// a"), (3, 4, "s := 'a';"), (0, 1, "/* x := 1;")],
    ),
    (
      "fcl",
      (
        #|FUNCTION_BLOCK f
        #|(* a
        #|   b *)
        #|END_FUNCTION_BLOCK
      ),
      [(1, 2, "(* a *)"), (0, 1, "/* FUNCTION_BLOCK f")],
    ),
    (
      "mirc",
      (
        #|alias a {
        #|  /* x
        #|     y */
        #|  echo -a hi
        #|}
      ),
      [(1, 2, "  ; x"), (0, 1, "/* alias a {")],
    ),
    (
      "nsis",
      (
        #|Section "s"
        #|  /* a
        #|     b */
        #|  File x
        #|SectionEnd
      ),
      [(1, 2, "  ; a"), (2, 3, "     b"), (0, 1, "/* Section")],
    ),
  ]
  let counts = cases.map(c => check(c.0, c.1, c.2))
  debug_inspect(
    counts,
    content=(
      #|[
      #|  [5, 2, 2],
      #|  [2, 5, 1],
      #|  [2, 3, 2],
      #|  [4, 6, 3],
      #|  [2, 2, 2],
      #|  [2, 2],
      #|  [2, 2],
      #|  [2, 3, 2],
      #|]
    ),
  )
}

///|
test "xquery re-tokenizes through XML constructors and comments" {
  let text =
    #|(: a (: b :)
    #|   c :)
    #|for $x in //item
    #|return <li class="{ $x/@k }">
    #|  { $x/name }
    #|  text
    #|</li>
    #|, "s
    #|t"
  let counts = check("xquery", text, [
    // Closing the outer comment early.
    (0, 1, "(: a :)"),
    // A start tag that stays open across lines.
    (3, 4, "return <li class=\"{ $x/@k }\""),
    // Removing the end tag leaves the element open.
    (6, 7, " "),
    // A block opened in content and not closed.
    (4, 5, "  { $x/name"),
    (7, 8, ", \"s\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 6, 3, 5, 2]
    ),
  )
}

///|
test "asn1 re-tokenizes strings and block comments" {
  let text =
    #|M DEFINITIONS ::= BEGIN
    #|  T ::= SEQUENCE {
    #|    a INTEGER,
    #|    b UTF8String DEFAULT "x"
    #|  }
    #|  /* note */
    #|END
  let counts = check("asn1", text, [
    // An unclosed string runs to the end.
    (3, 4, "    b UTF8String DEFAULT \"x"),
    // Opening a block comment.
    (5, 6, "  /* note"),
    // A `--` comment ends at the line end.
    (2, 3, "    a INTEGER -- x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 2, 1]
    ),
  )
}

///|
test "dtd re-tokenizes declarations, comments and literals" {
  let text =
    #|<!ELEMENT note (to,body)>
    #|<!ATTLIST note
    #|  id ID #REQUIRED
    #|  kind CDATA "memo">
    #|<!-- c -->
    #|<!ENTITY e "v">
  let counts = check("dtd", text, [
    // Ending the attribute list early changes the next lines' roles.
    (1, 2, "<!ATTLIST note>"),
    // An open comment.
    (4, 5, "<!-- c"),
    // An open literal.
    (3, 4, "  kind CDATA \"memo"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 3]
    ),
  )
}

///|
test "ebnf re-tokenizes comments and classes" {
  let text =
    #|(* c *)
    #|a = "x" | b ;
    #|b = [a-z] ;
    #|c = a , b ;
  let counts = check("ebnf", text, [
    (0, 1, "(* c"),
    (2, 3, "b = [a-z"),
    (1, 2, "a = 'x' ;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 2, 1]
    ),
  )
}

///|
test "pegjs re-tokenizes actions and comments" {
  let text =
    #|start = a:word { return {
    #|  w: a
    #|}; }
    #|word = [a-z]+
    #|/* end */
  let counts = check("pegjs", text, [
    // Closing the action on its first line.
    (0, 1, "start = a:word { return a; }"),
    // A brace inside a JavaScript string does not count.
    (1, 2, "  w: \"}\" + a"),
    // An open grammar comment.
    (4, 5, "/* end"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 1, 1]
    ),
  )
}

///|
test "webidl re-tokenizes comments and extended attributes" {
  let text =
    #|[Exposed=Window,
    #| SecureContext]
    #|interface Foo {
    #|  /* c */
    #|  attribute long x;
    #|};
  let counts = check("webidl", text, [
    (0, 1, "[Exposed=Window]"),
    (3, 4, "  /* c"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3]
    ),
  )
}

///|
test "ttcn re-tokenizes comments and strings" {
  let text =
    #|module M {
    #|  /* c */
    #|  const charstring s := "x";
    #|  const integer i := 1;
    #|}
  let counts = check("ttcn", text, [
    (1, 2, "  /* c"),
    (2, 3, "  const charstring s := \"x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 3]
    ),
  )
}

///|
test "ttcn-cfg re-tokenizes strings" {
  let text =
    #|[LOGGING]
    #|LogFile := "a"
    #|FileMask := LOG_ALL
  let counts = check("ttcn-cfg", text, [
    (1, 2, "LogFile := \"a"),
    (0, 1, "/* x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3]
    ),
  )
}

///|
test "mscgen re-tokenizes attribute lists and strings" {
  let text =
    #|msc {
    #|  a [label="x",
    #|     textcolor="red"];
    #|  a => b [label="y"];
    #|}
  let counts = check("mscgen", text, [
    (1, 2, "  a [label=\"x\"];"),
    (3, 4, "  a => b [label=\"y"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2]
    ),
  )
}

///|
test "tiddlywiki re-tokenizes code, comments and formatting" {
  let text =
    #|! Title
    #|Some ''bold'' text
    #|{{{
    #|code
    #|}}}
    #|/% c %/ <<tag x>>
  let counts = check("tiddlywiki", text, [
    (1, 2, "Some ''bold text"),
    (4, 5, "not the end"),
    (5, 6, "/% c <<tag"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 2, 1]
    ),
  )
}

///|
test "tiki re-tokenizes tables, plugins and raw sections" {
  let text =
    #|!! Title
    #|||a|b||
    #|{DIV(class="x")}body{DIV}
    #|~np~raw~/np~
    #|text
  let counts = check("tiki", text, [
    (1, 2, "||a|b"),
    (2, 3, "{DIV(class=\"x"),
    (3, 4, "~np~raw"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 3, 2]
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
      #|[6, 6, 8, 2]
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

///|
let d_text : String =
  #|/+ outer
  #|   /+ inner +/
  #|+/
  #|string s = "one
  #|two";
  #|auto t = q"EOS
  #|body
  #|EOS";
  #|int x = 1;

///|
test "d re-tokenizes nested comments, strings and heredocs" {
  let counts = check("d", d_text, [
    // Closing the inner comment early changes the depth below it.
    (1, 2, "   +/"),
    // Opening a nested comment inside the outer one.
    (1, 2, "   /+ /+ deeper +/"),
    // Closing the multi-line string on its first line.
    (3, 4, "string s = \"one\";"),
    // Renaming the heredoc's identifier: its old terminator no longer ends it.
    (5, 6, "auto t = q\"END"),
    // An edit outside every construct stops right after itself.
    (8, 9, "long y = 2;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 8, 6, 4, 1]
    ),
  )
}

///|
let pascal_text : String =
  #|program P;
  #|var
  #|  x: Integer;
  #|{ a brace
  #|  comment }
  #|const
  #|  Max = 3;
  #|begin
  #|  x := Max;
  #|end.

///|
test "pascal re-tokenizes comments and declaration sections" {
  let counts = check("pascal", pascal_text, [
    // Unclosing the brace comment.
    (4, 5, "  comment"),
    // `type` instead of `var` changes how the declarations are read.
    (1, 2, "type"),
    // A `(* *)` comment opened before the section.
    (0, 1, "program P; (* open"),
    (2, 3, "  x: Integer;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 5, 10, 1]
    ),
  )
}

///|
let fortran_text : String =
  #|program p
  #|  integer :: a, &
  #|    b
  #|  print *, 'split &
  #|    &string'
  #|end program p

///|
test "fortran re-tokenizes continued declarations and strings" {
  let counts = check("fortran", fortran_text, [
    // Without the `&` the next line is no longer declared.
    (1, 2, "  integer :: a"),
    // Closing the string on its first line.
    (3, 4, "  print *, 'whole'"),
    (2, 3, "    c"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 1]
    ),
  )
}

///|
let protobuf_text : String =
  #|syntax = "proto3";
  #|/* a block
  #|   comment */
  #|message M {
  #|  int32 id = 1;
  #|}

///|
test "protobuf re-tokenizes block comments" {
  let counts = check("protobuf", protobuf_text, [
    // Unclosing the comment comments out the rest.
    (2, 3, "   comment"),
    (1, 2, "// a line"),
    (4, 5, "  string name = 1;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 2, 1]
    ),
  )
}

///|
let vb_text : String =
  #|Module M
  #|  Dim s = "first
  #|second"
  #|  Dim t = $"a {x}
  #|b"
  #|End Module

///|
test "vb re-tokenizes multi-line strings" {
  let counts = check("vb", vb_text, [
    // Closing the string on its first line.
    (1, 2, "  Dim s = \"first\""),
    // Opening a string that runs to the end.
    (5, 6, "End \"Module"),
    (3, 4, "  Dim t = $\"a {x}\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 1, 3]
    ),
  )
}

///|
test "vbscript re-tokenizes only the edited line" {
  let counts = check("vbscript", "Dim x\nx = \"a\nMsgBox x", [
    (1, 2, "x = \"a\""),
  ])
  // VBScript's state never changes.
  debug_inspect(counts, content="[1]")
}

///|
let verilog_text : String =
  #|module m;
  #|/* a
  #| b */ wire x;
  #|(* keep =
  #| "true" *) reg r;
  #|initial $display("one \
  #|two", x);
  #|endmodule

///|
test "verilog re-tokenizes comments, attributes and continued strings" {
  let counts = check("verilog", verilog_text, [
    // Closing the comment on its first line.
    (1, 2, "/* a */"),
    // Unclosing it: the comment runs to the end.
    (2, 3, " b wire x;"),
    // No longer an attribute.
    (3, 4, "(keep ="),
    // Without the backslash the string ends at the line end.
    (5, 6, "initial $display(\"one"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 6, 2, 2]
    ),
  )
}

///|
test "systemverilog re-tokenizes triple-quoted strings" {
  let text = "module m;\nstring s = \"\"\"multi\nline\"\"\";\nint x;\nendmodule"
  let counts = check("systemverilog", text, [
    (2, 3, "line"),
    (1, 2, "string s = \"\"\"multi\"\"\";"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 4]
    ),
  )
}

///|
let vhdl_text : String =
  #|entity e is
  #|  port (
  #|    a : in bit;
  #|    b : out bit);
  #|end e;
  #|architecture rtl of e is
  #|begin
  #|  b <= a; /* c
  #|  d */ b <= '1';
  #|end rtl;

///|
test "vhdl re-tokenizes port lists and block comments" {
  let counts = check("vhdl", vhdl_text, [
    // Without `port (` the next lines declare nothing.
    (1, 2, "  signal s : bit;"),
    // A parenthesis left open inside the list.
    (2, 3, "    a : in bit_vector(0 to 3;"),
    // Unclosing the block comment.
    (8, 9, "  d b <= '1';"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 3, 2]
    ),
  )
}

///|
let crystal_text : String =
  #|s = <<-EOS
  #|  body #{x}
  #|  EOS
  #|t = "one #{
  #|  y } two"
  #|w = %w(a (b)
  #|c)
  #|puts s

///|
test "crystal re-tokenizes heredocs, interpolation and percent literals" {
  let counts = check("crystal", crystal_text, [
    // A raw heredoc has no interpolation.
    (0, 1, "s = <<-'EOS'"),
    // A different terminator: the heredoc runs on.
    (2, 3, "  EOX"),
    // Closing the interpolation's brace early.
    (4, 5, "  y two\""),
    // One more `(` keeps the percent literal open.
    (5, 6, "w = %w(a ((b)"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 6, 4, 3]
    ),
  )
}

///|
let groovy_text : String =
  #|/**
  #| * Doc.
  #| */
  #|def t = '''triple
  #|  quoted'''
  #|def g = """a ${ items.collect {
  #|  it } } b"""
  #|def x = 1

///|
test "groovy re-tokenizes comments, triple strings and interpolation" {
  let counts = check("groovy", groovy_text, [
    // Unclosing the doc comment.
    (2, 3, " *"),
    // Unclosing the triple-quoted string.
    (4, 5, "  quoted''"),
    // An interpolation left open across lines.
    (6, 7, "  it } b\"\"\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 4, 2]
    ),
  )
}

///|
let haxe_text : String =
  #|var s = 'a ${ {
  #|  x: 1
  #|} } b';
  #|/* a
  #| b */ var t = 2;
  #|var u = 3;

///|
test "haxe re-tokenizes interpolation and block comments" {
  let counts = check("haxe", haxe_text, [
    // One brace fewer: the interpolation closes earlier.
    (2, 3, "} b';"),
    // A double-quoted string does not interpolate.
    (0, 1, "var s = \"a ${ {"),
    // Unclosing the comment.
    (4, 5, " b var t = 2;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 6, 2]
    ),
  )
}

///|
let powershell_text : String =
  #|$h = @"
  #|Here $x $(
  #|  Get-Date)
  #|"@
  #|<#
  #| a
  #|#> Copy-Item a `
  #|  b -Force
  #|$y = 1

///|
test "powershell re-tokenizes here-strings, subexpressions and comments" {
  let counts = check("powershell", powershell_text, [
    // A literal here-string: no variables or subexpressions.
    (0, 1, "$h = @'"),
    // A subexpression left open past its line.
    (2, 3, "  (Get-Date)"),
    // Unclosing the block comment.
    (6, 7, " Copy-Item a `"),
    // Without the backtick the next line is a command again.
    (6, 7, "#> Copy-Item a"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[9, 7, 3, 2]
    ),
  )
}

///|
test "nginx re-tokenizes through multi-line strings and arguments" {
  let text =
    #|http {
    #|  log_format main '$remote_addr
    #|    "$request"';
    #|  server {
    #|    listen 80;
    #|  }
    #|}
  let counts = check("nginx", text, [
    // Closing the string early leaves the next line among arguments.
    (1, 2, "  log_format main '$remote_addr'"),
    // An unclosed quote runs to the end of the document.
    (4, 5, "    listen \"80;"),
    // A statement split over two lines.
    (4, 5, "    listen\n      80;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 3, 2]
    ),
  )
}

///|
test "asterisk re-tokenizes through block comments" {
  let text =
    #|[internal]
    #|exten => 100,1,Answer()
    #| same => n,Dial(SIP/${EXTEN},30)
    #|;-- disabled
    #|exten => 200,1,Hangup()
    #|--;
    #|exten => 300,1,Playback(hello)
  let counts = check("asterisk", text, [
    // Opening a block comment comments out the rest of the document.
    (1, 2, "exten => 100,1,Answer() ;--"),
    // Closing it early.
    (4, 5, "--; exten => 200,1,Hangup()"),
    // Removing the closer.
    (5, 6, ""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 1]
    ),
  )
}

///|
test "gherkin re-tokenizes through doc strings and tables" {
  let text =
    #|Feature: F
    #|  Scenario Outline: S <a>
    #|    Given a doc
    #|      """
    #|      text <a>
    #|      """
    #|    Examples:
    #|      | a |
    #|      | 1 |
  let counts = check("gherkin", text, [
    // Removing the opening delimiter turns the closer into an opener.
    (3, 4, ""),
    // A plain scenario has no placeholders.
    (1, 2, "  Scenario: S <a>"),
    // A row inserted before the header becomes the header.
    (7, 7, "      | b |"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 8, 2]
    ),
  )
}

///|
test "solr re-tokenizes through quoted phrases" {
  let text =
    #|title:"a b"
    #|AND body:c
    #|OR d
  let counts = check("solr", text, [
    (0, 1, "title:\"a b"),
    (1, 2, "AND body:\"c\""),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 1]
    ),
  )
}

///|
let cmake_text : String =
  #|cmake_minimum_required(VERSION 3.10)
  #|project(Foo)
  #|set(SOURCES
  #|  a.c
  #|  b.c)
  #|message("hello
  #|world")
  #|#[[ disabled
  #|add_library(foo ${SOURCES})
  #|]]
  #|if(WIN32)
  #|  add_definitions(-DWIN)
  #|endif()

///|
test "cmake re-tokenizes through arguments, strings and brackets" {
  let counts = check("cmake", cmake_text, [
    // Closing the argument list early leaves `a.c` as a command name.
    (2, 3, "set(SOURCES)"),
    // An unclosed quote runs on until the next quote.
    (5, 6, "message(\"hello"),
    // Removing the end of the bracket comment comments out the rest.
    (9, 10, ""),
    // An edit inside the bracket comment changes nothing below it.
    (8, 9, "anything"),
    // An edit that keeps the state stops at once.
    (11, 12, "  add_definitions(-DUNIX)"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 1, 3, 1, 1]
    ),
  )
}

///|
let http_text : String =
  #|POST /submit HTTP/1.1
  #|Host: example.com
  #|Content-Type: text/plain
  #|
  #|Body: not a header
  #|more body

///|
test "http re-tokenizes from the headers into the body" {
  let counts = check("http", http_text, [
    // Removing the blank line makes the body headers.
    (3, 4, ""),
    // A new header keeps the state.
    (1, 1, "Accept: */*"),
    // A blank line before the request line is skipped.
    (0, 0, ""),
    // Blanking the request line makes the next line the request line.
    (0, 1, " "),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 1, 0, 2]
    ),
  )
}

///|
let rpm_text : String =
  #|Name: foo
  #|Version: 1.0
  #|
  #|%description
  #|Some text: here.
  #|
  #|%build
  #|make %{?_smp_mflags}
  #|
  #|%files
  #|%doc README

///|
test "rpm re-tokenizes from a section to the next" {
  let counts = check("rpm", rpm_text, [
    // Removing a section header leaves its lines in the section above.
    (3, 4, ""),
    // Renaming a section changes the lines up to the next section.
    (6, 7, "%install"),
    // An edit inside a section keeps the state.
    (4, 5, "Other: text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 1, 1]
    ),
  )
}

///|
let sieve_text : String =
  #|require "vacation";
  #|vacation text:
  #|Away until Monday.
  #|..
  #|.
  #|;
  #|/* note */
  #|keep;

///|
test "sieve re-tokenizes through text strings and comments" {
  let counts = check("sieve", sieve_text, [
    // Removing the terminator runs the text to the end.
    (4, 5, ""),
    // Opening a comment comments out the rest.
    (6, 7, "/* note"),
    // An edit inside the text keeps the state.
    (2, 3, "Back soon."),
    // An unclosed quote runs to the next quote.
    (0, 1, "require \"vacation;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 1, 8]
    ),
  )
}

///|
let turtle_text : String =
  #|@prefix ex: <http://example.org/> .
  #|ex:s ex:p """long
  #|string""" ;
  #|  ex:q ( 1 2
  #|    3 ) ;
  #|  ex:r [ ex:p "x" ] .
  #|ex:t ex:u ex:v .

///|
test "turtle re-tokenizes through long strings and statements" {
  let counts = check("turtle", turtle_text, [
    // Opening a long string turns the rest of the document into a string.
    (6, 7, "ex:t ex:u \"\"\"open"),
    // Closing the long string early.
    (1, 2, "ex:s ex:p \"\"\"long\"\"\" ;"),
    // Ending the statement early changes the position of the next line.
    (3, 4, "  ex:q ( 1 2 ) ."),
    // An edit that keeps the state stops right after the edited line.
    (5, 6, "  ex:r [ ex:p \"y\" ] ."),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 6, 2, 1]
    ),
  )
}

///|
let sparql_text : String =
  #|PREFIX ex: <http://example.org/>
  #|SELECT ?x WHERE {
  #|  ?x ex:p ?y ;
  #|     ex:q """a
  #|b""" .
  #|  FILTER(?y >
  #|    1)
  #|}
  #|ORDER BY ?x

///|
test "sparql re-tokenizes through groups, expressions and long strings" {
  let counts = check("sparql", sparql_text, [
    // Opening a long string turns the rest of the document into a string.
    (4, 5, "b\" ."),
    // Closing the filter's parenthesis on its own line.
    (5, 6, "  FILTER(?y > 1)"),
    // Removing the closing brace leaves the group open to the end.
    (7, 8, ""),
    // An edit that keeps the state stops right after the edited line.
    (2, 3, "  ?x ex:p ?z ;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 3, 1, 1]
    ),
  )
}

///|
let cypher_text : String =
  #|/* header
  #|   comment */
  #|MATCH (p:Person {name: 'Alice'})
  #|WHERE p.bio = "multi
  #|line"
  #|RETURN p.name;

///|
test "cypher re-tokenizes through block comments and strings" {
  let counts = check("cypher", cypher_text, [
    // Unclosing the comment comments out the rest of the document.
    (1, 2, "   comment"),
    // Opening a comment on a code line.
    (2, 3, "MATCH (p:Person) /* open"),
    // Closing the string on its first line.
    (3, 4, "WHERE p.bio = \"single\""),
    // An edit that keeps the state stops right after the edited line.
    (5, 6, "RETURN p.age;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 4, 3, 1]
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

///|
let cpp_text : String =
  #|#include <cstdio>
  #|/* a block
  #|   comment */
  #|auto raw = R"x(first
  #|second)x";
  #|const char *s = "one \
  #|two";
  #|int main() { return 0; }

///|
test "cpp re-tokenizes through comments, raw strings and continued strings" {
  let counts = check("cpp", cpp_text, [
    // Opening a comment changes every line until it closes.
    (0, 1, "/* open"),
    // Closing the raw string early ends it on its first line.
    (3, 4, "auto raw = R\"x(first)x\";"),
    // Dropping the continuation ends the string on its line.
    (5, 6, "const char *s = \"one\";"),
    // An edit inside the comment keeps its state.
    (2, 3, "   still comment */"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 1]
    ),
  )
}

///|
let jvm_text : String =
  #|String text = """
  #|    block "quoted"
  #|    """;
  #|int x = 1;

///|
let kotlin_text : String =
  #|/* outer /* inner */
  #|still outer */
  #|val raw = """raw ${x}
  #|  $y"""
  #|val n = 1

///|
test "clike dialects re-tokenize through text blocks, nesting and verbatim strings" {
  debug_inspect(
    check("java", jvm_text, [(0, 1, "String text = \"\";"), (2, 3, "")]),
    content=(
      #|[4, 1]
    ),
  )
  debug_inspect(
    check("kotlin", kotlin_text, [
      // Closing the inner comment twice closes the outer one too.
      (0, 1, "/* outer /* inner */ */"),
      (3, 4, "  $y"),
    ]),
    content=(
      #|[2, 2]
    ),
  )
  debug_inspect(
    check("csharp", "var v = @\"one\n\"\"two\"\" \";\nint x;", [
      (0, 1, "var v = @\"one\";"),
    ]),
    content=(
      #|[2]
    ),
  )
  debug_inspect(
    check("dart", "var t = '''a\n$b''';\nvar u = 1;", [(1, 2, "b';")]),
    content=(
      #|[2]
    ),
  )
  debug_inspect(
    check("ceylon", "value s = \"one\n``two``\";\nvalue t = 1;", [
      (0, 1, "value s = \"one\";"),
    ]),
    content=(
      #|[3]
    ),
  )
}

///|
let rust_text : String =
  #|/* a /* nested */
  #|   comment */
  #|let s = "multi
  #|line";
  #|let r = r##"raw "#
  #|still"##;
  #|fn main() {}

///|
test "rust re-tokenizes through nested comments and strings" {
  let counts = check("rust", rust_text, [
    (1, 2, "   comment"),
    (2, 3, "let s = \"one\";"),
    (5, 6, "still\"#;"),
    (6, 7, "/* open"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 4, 2, 1]
    ),
  )
}

///|
test "go and swift re-tokenize through comments and multi-line strings" {
  debug_inspect(
    check("go", "x := `raw\nstring`\n/* c\n*/\nfunc main() {}", [
      (0, 1, "x := `raw`"),
      (3, 4, "still"),
    ]),
    content=(
      #|[5, 2]
    ),
  )
  debug_inspect(
    check(
      "swift",
      "let s = \"\"\"\n  a \\(b)\n  \"\"\"\n/* a /* b */\n*/\nlet x = 1",
      [(0, 1, "let s = \"\""), (4, 5, "")],
    ),
    content=(
      #|[6, 1]
    ),
  )
}

///|
let python_text : String =
  #|def f(x):
  #|    """Doc
  #|    more."""
  #|    s = f"{x!r:>{width}}" + 'a\
  #|b'
  #|    return s
  #|
  #|t = f'''
  #|{x
  #| + 1}
  #|'''

///|
test "python re-tokenizes through triple-quoted strings" {
  let counts = check("python", python_text, [
    // Closing the docstring early turns the rest of it into code.
    (1, 2, "    \"\"\"Doc\"\"\""),
    // Unclosing it runs the string to the end of the document.
    (2, 3, "    more."),
    // A backslash continues a one-quote string onto the next line.
    (4, 5, "b' + 'c"),
    // A replacement field spans lines inside a triple-quoted f-string.
    (8, 9, "{x["),
    // Edits inside plain code stop at once.
    (5, 6, "    return s + 1"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[10, 9, 1, 3, 1]
    ),
  )
}

///|
let shell_text : String =
  #|cat <<-EOF | grep x
  #|	body $USER
  #|	EOF
  #|echo "multi
  #|line $(date
  #|  +%s)" \
  #|  --flag
  #|case "$1" in
  #|  start) run ;;
  #|esac

///|
test "shell re-tokenizes through heredocs and quotes" {
  let counts = check("shell", shell_text, [
    // Renaming the terminator leaves the heredoc open to the end.
    (0, 1, "cat <<-END | grep x"),
    // Quoting the terminator stops expansion in the body.
    (0, 1, "cat <<-'EOF' | grep x"),
    // Closing the quote early.
    (3, 4, "echo \"multi\""),
    // Removing the backslash makes `--flag` a command.
    (5, 6, "  +%s)\""),
    // A pattern line inside `case`.
    (8, 9, "  stop) halt ;;"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[10, 3, 7, 2, 1]
    ),
  )
}

///|
let ruby_text : String =
  #|text = <<~EOS + %q(a (b)
  #|  body #{x}
  #|EOS
  #|  c)
  #|s = "#{
  #|  y }"
  #|=begin
  #|doc
  #|=end
  #|puts 1

///|
test "ruby re-tokenizes through heredocs, literals and =begin" {
  let counts = check("ruby", ruby_text, [
    // A different terminator leaves the heredoc open.
    (2, 3, "EOT"),
    // Unbalancing the nested parentheses of `%q(...)`.
    (3, 4, "  c"),
    // Closing the interpolation on its first line.
    (4, 5, "s = \"#{ 1 }\""),
    // Breaking `=begin` makes the block code.
    (6, 7, "=beginx"),
    // Removing `=end` comments out the rest.
    (8, 9, "end"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[8, 7, 6, 3, 2]
    ),
  )
}

///|
let lua_text : String =
  #|--[==[ long
  #|comment ]] ]==]
  #|local s = [[raw
  #|string]] .. "a\z
  #|  b"
  #|print(s)

///|
test "lua re-tokenizes through long brackets" {
  let counts = check("lua", lua_text, [
    // A level that no longer matches keeps the comment open.
    (0, 1, "--[=[ long"),
    // A line comment instead of a long one.
    (0, 1, "-- long"),
    // Closing the long string early.
    (2, 3, "local s = [[raw]]"),
    // Without `\z` the quoted string ends with its line.
    (3, 4, "string]] .. \"a"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[6, 2, 2, 2]
    ),
  )
}

///|
let perl_text : String =
  #|my $t = <<EOT . q{a {b}
  #|body $x
  #|EOT
  #|c};
  #|$s =~ s{a}
  #|  {b}g;
  #|
  #|=pod
  #|
  #|=cut
  #|print 1;
  #|__END__
  #|data

///|
test "perl re-tokenizes through heredocs, quotes and POD" {
  let counts = check("perl", perl_text, [
    // A different terminator leaves the heredoc open.
    (2, 3, "EOS"),
    // Unbalancing the nested braces of `q{...}`.
    (3, 4, "c;"),
    // The replacement part of `s{}{}` on its own line.
    (5, 6, "  {b"),
    // Removing `=cut` keeps the rest in POD.
    (9, 10, "cut"),
    // Removing `__END__` makes the data code.
    (11, 12, "END"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[11, 10, 8, 4, 2]
    ),
  )
}

///|
let php_text : String =
  #|<p>
  #|<?php
  #|/** Doc
  #| */
  #|$h = <<<EOT
  #|  Body {$s}
  #|  EOT;
  #|$t = "multi
  #|line";
  #|?>
  #|<p>html</p>

///|
test "php re-tokenizes through tags, comments and heredocs" {
  let counts = check("php", php_text, [
    // Without the opening tag everything stays HTML.
    (1, 2, "<p>"),
    // An unclosed comment runs to the end.
    (3, 4, " *"),
    // A nowdoc instead of a heredoc.
    (4, 5, "$h = <<<'EOT'"),
    // A different terminator leaves the heredoc open.
    (6, 7, "  EOS;"),
    // Closing the string early.
    (7, 8, "$t = \"multi\";"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[9, 8, 3, 5, 4]
    ),
  )
}

///|
/// `check` for a tokenizer the registry does not name.
fn check_tokenizer(
  tokenizer : @syntax.Tokenizer,
  text : String,
  edits : Array[(Int32, Int32, String)],
) -> Array[Int32] raise {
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
let yaml_text : String =
  #|key: value
  #|text: |
  #|  line one
  #|
  #|  line two
  #|list: [a,
  #|  b]
  #|quoted: "one
  #|  two"
  #|last: 1

///|
test "yaml re-tokenizes block scalars, flows and quoted scalars" {
  let counts = check("yaml", yaml_text, [
    // A block scalar after `key:`: `text:`, at the key's column, ends it.
    (0, 1, "key: >"),
    // Dedenting a content line ends the block scalar there.
    (4, 5, "line two"),
    // Closing the flow early.
    (5, 6, "list: [a]"),
    // Opening a quote that the rest of the document does not close.
    (9, 10, "last: 'open"),
    // Removing the opening quote.
    (7, 8, "quoted: one"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 1, 2]
    ),
  )
}

///|
let toml_text : String =
  #|title = "x"
  #|text = """
  #|one
  #|two"""
  #|ports = [
  #|  1,
  #|  { a = 2 },
  #|]
  #|[table]
  #|key = 'v'

///|
test "toml re-tokenizes multi-line strings and arrays" {
  let counts = check("toml", toml_text, [
    // Opening a multi-line string.
    (0, 1, "title = '''x"),
    // Closing the multi-line string earlier.
    (2, 3, "one\"\"\""),
    // Closing the array on its first line.
    (4, 5, "ports = []"),
    // An inline table left open.
    (6, 7, "  { a = 2"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[10, 2, 4, 4]
    ),
  )
}

///|
let xml_text : String =
  #|<root>
  #|  <!-- a
  #|  comment -->
  #|  <data><![CDATA[x
  #|  y]]></data>
  #|  <item a="1"
  #|        b="2"/>
  #|  <script>if (a < b) {}</script>
  #|</root>

///|
test "xml re-tokenizes comments, CDATA and tags" {
  let counts = check("xml", xml_text, [
    // Opening a comment that never closes.
    (0, 1, "<root><!--"),
    // Closing the comment on its first line.
    (1, 2, "  <!-- a -->"),
    // Ending the CDATA section on its first line.
    (3, 4, "  <data><![CDATA[x]]>"),
    // Leaving an attribute value open.
    (5, 6, "  <item a=\"1"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 4]
    ),
  )
  // HTML: script content is raw text until its end tag.
  let counts = check("html", xml_text, [
    (7, 8, "  <script>if (a < b) {}"),
    (7, 8, "  <SCRIPT>x</SCRIPT>"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 1]
    ),
  )
}

///|
test "xml with matched tags re-tokenizes to the end" {
  // The open-element stack is part of the state, so opening an element
  // changes the state of every line after it: the pass cannot stop early.
  let edits = [(1, 1, "  <extra>"), (5, 7, "  <item/>")]
  let plain = check_tokenizer(@xml.mode().tokenizer(), xml_text, edits)
  let matched = check_tokenizer(
    @xml.mode(match_tags=true).tokenizer(),
    xml_text,
    edits,
  )
  debug_inspect(
    (plain, matched),
    content=(
      #|([1, 1], [9, 1])
    ),
  )
}

///|
let sql_text : String =
  #|SELECT 1;
  #|/* a
  #|   comment */
  #|SELECT 'multi
  #|line';
  #|SELECT 2;

///|
test "sql re-tokenizes block comments and strings" {
  let counts = check("sql", sql_text, [
    // Nesting a comment inside the block comment.
    (1, 2, "/* a /* b */"),
    // Opening a block comment on the first line.
    (0, 1, "SELECT 1; /*"),
    // Closing the string on its first line.
    (3, 4, "SELECT 'one';"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[1, 6, 3]
    ),
  )
  // MySQL: a `#` comment does not span lines, a backslash escape does not
  // end a string.
  let counts = check("mysql", sql_text, [(3, 4, "SELECT 'it\\'s")])
  debug_inspect(
    counts,
    content=(
      #|[1]
    ),
  )
}

///|
test "line-state modes re-tokenize continued lines" {
  let docker = check(
    "dockerfile",
    (
      #|FROM a AS b
      #|ENV A=1 \
      #|    B=2
      #|RUN x
    ),
    [(1, 2, "ENV A=1"), (3, 4, "RUN x \\")],
  )
  let properties = check(
    "properties",
    (
      #|a = 1 \
      #|  2
      #|b = 3
    ),
    [(0, 1, "a = 1"), (2, 3, "b = 3 \\")],
  )
  let diff = check(
    "diff",
    (
      #|--- a/x
      #|+++ b/x
      #|@@ -1 +1 @@
      #|--- removed
      #|+added
    ),
    [(2, 3, "not a hunk")],
  )
  debug_inspect(
    (docker, properties, diff),
    content=(
      #|([2, 1], [2, 1], [3])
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

///|
let handlebars_text : String =
  #|<div class="{{cls}}
  #|  more">
  #|{{!-- a
  #|  comment --}}
  #|{{#each items as |i|}}
  #|  <b>{{i}}</b>
  #|{{/each}}
  #|{{{{raw}}}}
  #|  {{not parsed}}
  #|{{{{/raw}}}}
  #|<p>{{x}}</p>

///|
test "handlebars re-tokenizes through comments, raw blocks and attributes" {
  let counts = check("handlebars", handlebars_text, [
    // Closing the attribute string on its first line.
    (0, 1, "<div class=\"{{cls}}\">"),
    // Closing the comment early.
    (2, 3, "{{!-- a --}}"),
    // Ending the raw block early.
    (8, 9, "{{{{/raw}}}}"),
    // A mustache left open.
    (5, 6, "  <b>{{i"),
    // Text in the block.
    (5, 6, "  text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 2, 1]
    ),
  )
}

///|
let curly_text : String =
  #|<ul>{% for item in items %}
  #|  <li title="{{ item.name
  #|  }}">{# a
  #|  comment #}</li>
  #|{% endfor %}</ul>
  #|{% comment %}
  #|  <b>hidden</b>
  #|{% endcomment %}
  #|<p>{{ "a
  #|b" }}</p>

///|
test "django re-tokenizes through tags, comments and blocks" {
  let counts = check("django", curly_text, [
    // Closing the tag on its first line.
    (1, 2, "  <li title=\"{{ item.name }}\">"),
    // Ending the comment block early.
    (5, 6, "{% comment %}{% endcomment %}"),
    // Closing the string early.
    (8, 9, "<p>{{ \"a\" }}"),
    // Text in the loop.
    (4, 5, "text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3, 2, 1]
    ),
  )
}

///|
test "jinja2 re-tokenizes through line statements and raw blocks" {
  let text =
    #|# for a in (1,
    #|    2):
    #|{% raw %}
    #|  {{ not parsed }}
    #|{% endraw %}
    #|## comment
    #|{#- multi
    #|line -#}<i>
  let counts = check("jinja2", text, [
    // Closing the bracket on its first line.
    (0, 1, "# for a in (1, 2):"),
    // Ending the raw block early.
    (2, 3, "{% raw %}{% endraw %}"),
    // Closing the comment early.
    (6, 7, "{# one #}"),
    // A line statement where text was.
    (5, 6, "# if x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3, 2, 1]
    ),
  )
}

///|
test "twig and tornado re-tokenize through verbatim blocks and comments" {
  let twig =
    #|{% verbatim %}
    #|  {{ raw }}
    #|{% endverbatim %}
    #|{{~ x ~}}<b>
  let twig_counts = check("twig", twig, [(0, 1, "{% if %}"), (3, 4, "{{~ x")])
  let tornado =
    #|{# a
    #|comment #}
    #|{% comment x %}{{! raw }}
    #|<p>{{ f(
    #|  1) }}</p>
  let tornado_counts = check("tornado", tornado, [
    (0, 1, "{# a #}"),
    (3, 4, "<p>{{ f(1) }}</p>"),
  ])
  debug_inspect(
    (twig_counts, tornado_counts),
    content=(
      #|([3, 1], [2, 2])
    ),
  )
}

///|
test "smarty re-tokenizes through literal blocks, comments and tags" {
  let text =
    #|{* a
    #|comment *}
    #|{literal}
    #|<script>if (a) {b()}</script>
    #|{/literal}
    #|<p title="{$a|escape:
    #|'html'}">{if $x}y{/if}</p>
  let counts = check("smarty", text, [
    (0, 1, "{* a *}"),
    (2, 3, "{literal}{/literal}"),
    (5, 6, "<p title=\"{$a}\">"),
    (6, 7, "text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 3, 2, 1]
    ),
  )
}

///|
test "soy re-tokenizes through kinds, literal blocks and comments" {
  let text =
    #|{template .a kind="text"}
    #|  <b>{$x}</b>
    #|{/template}
    #|/** doc
    #| */
    #|{template .b}
    #|  {literal}{x}
    #|  {/literal}<i>{call .c}{param p: 1 /}{/call}</i>
    #|{/template}
  let counts = check("soy", text, [
    // Changing the kind.
    (0, 1, "{template .a}"),
    // Closing the comment early.
    (3, 4, "/** doc */"),
    // Ending the literal block early.
    (6, 7, "  {literal}{/literal}"),
    // An end tag removed.
    (2, 3, "text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 2, 2, 7]
    ),
  )
}

///|
test "velocity re-tokenizes through parameters, comments and unparsed blocks" {
  let text =
    #|#set($map = {"a": $b.c($d,
    #|  "e $f"), "g": true})
    #|#* a
    #|comment *#
    #|#[[ unparsed
    #|$x ]]#
    #|<a href="$link.url?id=${item.id}
    #|">$!{user.name}</a>
  let counts = check("velocity", text, [
    (0, 1, "#set($map = {})"),
    (2, 3, "#* a *#"),
    (4, 5, "#[[ ]]#"),
    (6, 7, "<a href=\"$link\">"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 2, 2]
    ),
  )
}

///|
let htmlmixed_text : String =
  #|<p class="a">text</p>
  #|<script
  #|  type="text/javascript">
  #|  var x = `one
  #|  two`
  #|</script>
  #|<style>
  #|  p { color: red }
  #|</style>
  #|<p>end</p>

///|
test "htmlmixed re-tokenizes embedded scripts and styles" {
  let counts = check("htmlmixed", htmlmixed_text, [
    // A type that makes the script plain text.
    (2, 3, "  type=\"text/plain\">"),
    // Closing the script early, inside the template string.
    (3, 4, "  var x = `one</script>"),
    // Removing the end tag: the rest is CSS.
    (8, 9, " "),
    // Opening a comment before the script.
    (0, 1, "<!-- <p>"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[5, 4, 3, 10]
    ),
  )
}

///|
let htmlembedded_text : String =
  #|<ul>
  #|  <% for (const x of xs) { %>
  #|    <li><%= x %></li>
  #|  <% } %>
  #|  <%-- note --%>
  #|</ul>

///|
test "ejs re-tokenizes blocks and comments" {
  let counts = check("ejs", htmlembedded_text, [
    // A block left open.
    (1, 2, "  <% for (const x of xs) {"),
    // A comment left open.
    (4, 5, "  <%-- note"),
    // A block inside an attribute.
    (2, 3, "    <li class=\"<%= c %>\">"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 1]
    ),
  )
}

///|
let vue_text : String =
  #|<template>
  #|  <p>{{ msg }}</p>
  #|</template>
  #|<script>
  #|export default { data() { return {} } }
  #|</script>
  #|<style lang="scss">
  #|$c: #fff;
  #|</style>

///|
test "vue re-tokenizes when a block's language changes" {
  let counts = check("vue", vue_text, [
    (6, 7, "<style lang=\"stylus\">"),
    (3, 4, "<script lang=\"coffee\">"),
    (2, 3, " "),
    (1, 2, "  <p>{{ msg </p>"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 4, 8, 2]
    ),
  )
}

///|
let haml_text : String =
  #|%p{a: "x",
  #|   b: 1} text
  #|- foo(1,
  #|  2)
  #|/ comment
  #|  nested
  #|%p= @x
  #|%a(href="/") link

///|
test "haml re-tokenizes attributes, Ruby lines and comments" {
  let counts = check("haml", haml_text, [
    // Closing the attributes on the first line.
    (0, 1, "%p{a: \"x\"}"),
    // A Ruby line that no longer continues.
    (2, 3, "- foo(1)"),
    // A comment that no longer nests the line under it.
    (4, 5, "%p comment"),
    // An attribute string left open.
    (7, 8, "%a(href=\"/) link"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[2, 2, 3, 1]
    ),
  )
}

///|
let pug_text : String =
  #|div
  #|  a(href='/x'
  #|    title=t) link
  #|  script.
  #|    var x = 1
  #|    var y = 2
  #|  // comment
  #|    nested
  #|  +m(a,
  #|    b)
  #|  p #{x}
  #|  p end

///|
test "pug re-tokenizes attributes, blocks and arguments" {
  let counts = check("pug", pug_text, [
    // Closing the attributes on their first line.
    (1, 2, "  a(href='/x') link"),
    // A block opener that no longer opens a block.
    (3, 4, "  script"),
    // A block line that leaves the block.
    (4, 5, "  var x = 1"),
    // Arguments closed early.
    (8, 9, "  +m(a)"),
    // An interpolation left open.
    (10, 11, "  p #{x"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 9, 8, 4, 2]
    ),
  )
}

///|
let pug_js_text : String =
  #|+m(`a ${
  #|  b / 2
  #|} c`, /x\//)
  #|#{a
  #|  / 2}
  #|case x
  #|  when a ? b : c: p ok
  #|p end

///|
test "pug re-tokenizes JavaScript arguments, interpolations and when" {
  let counts = check("pug", pug_js_text, [
    // A template hole closed on its first line.
    (0, 1, "+m(`a ${b} c`)"),
    // A hole's body that opens an object across the line end.
    (1, 2, "  {b: 1}.b / {"),
    // Arguments that close before the template ends.
    (2, 3, "} c`)"),
    // An interpolation left open, in an object.
    (3, 4, "#{a ? {"),
    // A when whose expression gains a colon of its own.
    (6, 7, "  when a ? b : c ? d : e: p ok"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[3, 8, 2, 6, 2]
    ),
  )
}

///|
let slim_text : String =
  #|p
  #|  | text
  #|    more text
  #|  javascript:
  #|    var x = 1;
  #|  a[href=url
  #|    title="t"] link
  #|  - foo(1,
  #|    2)
  #|  p end

///|
test "slim re-tokenizes text, filters, brackets and Ruby lines" {
  let counts = check("slim", slim_text, [
    // Text that no longer opens a block.
    (1, 2, "  span text"),
    // A filter that is no longer one.
    (3, 4, "  javascripts"),
    // Closing the brackets on their first line.
    (5, 6, "  a[href=url] link"),
    // A Ruby line that no longer continues.
    (7, 8, "  - foo(1)"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 4, 4, 4]
    ),
  )
}

///|
let frontmatter_text : String =
  #|---
  #|title: x
  #|---
  #|Heading
  #|=======
  #|text

///|
test "yaml-frontmatter re-tokenizes when the header opens or closes" {
  let counts = check("yaml-frontmatter", frontmatter_text, [
    (0, 1, "# no header"),
    (2, 3, "more: y"),
    (4, 5, "text"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 5, 3]
    ),
  )
}

///|
let typst_text : String =
  #|= Title
  #|Some *text*
  #|and more.
  #|
  #|#let f(
  #|  a: 1,
  #|) = [
  #|  $x$ - item
  #|]
  #|```md
  #|Title
  #|===
  #|```
  #|/* a
  #|b */ end

///|
test "typst re-tokenizes nested code, raw text and comments" {
  let counts = check("typst", typst_text, [
    // Strong text left open runs to the end of its paragraph.
    (1, 2, "Some *text"),
    // Content that is closed early, and a call left open.
    (7, 8, "  $x$ ]"),
    (5, 6, "  a: g(1,"),
    // The heading above depends on its underline.
    (11, 12, "text"),
    // Raw text that no longer closes.
    (12, 13, ""),
    (13, 14, "/* /* a"),
    (0, 1, "= Title"),
  ])
  debug_inspect(
    counts,
    content=(
      #|[4, 3, 11, 3, 3, 3, 1]
    ),
  )
}
