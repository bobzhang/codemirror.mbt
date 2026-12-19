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
