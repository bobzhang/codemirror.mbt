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
