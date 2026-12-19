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
