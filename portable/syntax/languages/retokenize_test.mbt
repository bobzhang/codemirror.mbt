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
