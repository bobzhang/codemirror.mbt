///|
fn tokens(text : String) -> String {
  let state = @moonbit.State::new()
  text
  .split("\n")
  .map(line => {
    let source = line.to_owned()
    state
    .tokenize_line(source, tab_size=4)
    .map(span => {
      let body = source[span.start:span.end].to_owned()
      match span.style {
        Some(style) => "[\{style} \{body}]"
        None => body
      }
    })
    .join("")
  })
  .join("\n")
}

///|
fn indent_after(text : String) -> Int32 {
  let state = @moonbit.State::new()
  for line in text.split("\n") {
    ignore(state.tokenize_line(line.to_owned(), tab_size=4))
  }
  state.indent("").unwrap_or(-1)
}

///|
test "definitions and keywords" {
  inspect(
    tokens(
      (
        #|///|
        #|pub fn[T : Show] Box::show(self : Box[T], x~ : Int, y? : String) -> Unit raise {
        #|  let mut n = 0x1F_FFL + 1.5e3 + 3
        #|  guard x is Some(v) else { return }
        #|}
      ),
    ),
    content=(
      #|[comment ///|]
      #|[keyword pub] [keyword fn][T : Show] [variable-3 Box::][def show]([builtin self] : [variable-3 Box][[variable-3 T]], [attribute x~] : [atom Int], [attribute y?] : [atom String]) [operator ->] [atom Unit] [keyword raise] {
      #|  [keyword let] [keyword mut ][def n] [operator =] [number 0x1F_FFL] [operator +] [number 1.5e3] [operator +] [number 3]
      #|  [keyword guard] [variable x] [keyword is] [builtin Some]([variable v]) [keyword else] { [keyword return] }
      #|}
    ),
  )
}

///|
test "types, attributes, packages, ranges" {
  inspect(
    tokens(
      (
        #|#deprecated
        #|struct Point { x : Double } derive(Eq)
        #|enum Shape { Circle(Double) }
        #|for i in 0..<10 { println(@json.stringify(xs[i])) }
        #|let f = x => x |> g
      ),
    ),
    content=(
      #|[meta #deprecated]
      #|[keyword struct] [def Point] { [variable x] : [atom Double] } [keyword derive]([variable-3 Eq])
      #|[keyword enum] [def Shape] { [variable-3 Circle]([atom Double]) }
      #|[keyword for] [variable i] [keyword in] [number 0][operator ..<][number 10] { [variable println]([meta @json].[variable stringify]([variable xs][[variable i]])) }
      #|[keyword let] [def f] [operator =] [variable x] [operator =>] [variable x] [operator |>] [variable g]
    ),
  )
}

///|
test "strings, chars and interpolation" {
  inspect(
    tokens(
      (
        #|let s = "a\n\{x + f("b\{1}")} c" + 'x' + '\n' + b"raw"
        #|let m =
        #|  #|raw "line" \{not}
        #|  $|hi \{ {a: 1}.a } there
        #|let t = "unterminated
        #|let u = 1
      ),
    ),
    content=(
      #|[keyword let] [def s] [operator =] [string "][string a][string-2 \n][string-2 \{][variable x] [operator +] [variable f]([string "][string b][string-2 \{][number 1][string-2 }][string "])[string-2 }][string  c][string "] [operator +] [string-2 'x'] [operator +] [string-2 '\n'] [operator +] [string b"][string raw][string "]
      #|[keyword let] [def m] [operator =]
      #|  [string #|raw "line" \{not}]
      #|  [string $|][string hi ][string-2 \{] {[variable a]: [number 1]}.[variable a] [string-2 }][string  there]
      #|[keyword let] [def t] [operator =] [string "][string unterminated]
      #|[keyword let] [def u] [operator =] [number 1]
    ),
  )
}

///|
test "indentation follows brackets" {
  inspect(indent_after("fn f() {\n  let x = [\n    1,"), content="4")
  inspect(indent_after("fn f() {\n  g(\n  )\n"), content="2")
  // Inside a string the mode passes (-1): keep the existing indentation.
  inspect(indent_after("let s = \"a {"), content="-1")
}

///|
test "UTF-16 callback splits at an escaped supplementary scalar expand to a whole span" {
  let text = "\"\\😀\""
  let spans = @moonbit.State::new().tokenize_line(text)
  assert_eq(spans.map(s => (s.start, s.end, s.style)), [
    (0, 1, Some("string")),
    (1, 4, Some("string-2")),
    (4, 5, Some("string")),
  ])
}

///|
test "character escapes, number bases and labelled argument boundaries" {
  let text = "'\\u{1F600}' b'\\o123' 0o7U 0b1L 0x_FFUL 42..=7 5.F x?= y~~"
  let tokens = @moonbit.State::new()
    .tokenize_line(text)
    .map(s => (text[s.start:s.end].to_owned(), s.style))
  for
    expected in [
      ("'\\u{1F600}'", Some("string-2")),
      ("b'\\o123'", Some("string-2")),
      ("0x_FFUL", Some("number")),
      ("..=", Some("operator")),
      ("5.F", Some("number")),
      ("y~", Some("attribute")),
    ] {
    assert_true(tokens.contains(expected))
  }
}

///|
test "unfinished generic openers share the next closing bracket" {
  let state = @moonbit.State::new()
  let unfinished = "fn[".repeat(4000)
  assert_false(
    state.tokenize_line(unfinished).iter().any(t => t.style == Some("def")),
  )
  assert_false(
    state
    .tokenize_line(unfinished + "]" + " ".repeat(4000) + "!")
    .iter()
    .any(t => t.style == Some("def")),
  )
  assert_true(
    state
    .tokenize_line("fn[T] Good::method")
    .iter()
    .any(t => t.style == Some("def")),
  )
}
