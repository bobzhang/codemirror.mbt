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
      #|[10, 2, 6, 4]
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
