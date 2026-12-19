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
