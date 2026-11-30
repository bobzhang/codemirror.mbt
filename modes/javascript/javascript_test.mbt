///|
fn tokens(state : @javascript.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "function scope, comments and template substitutions span lines" {
  let state = @javascript.State::new()
  assert_eq(tokens(state, "function f(x) {")[4], ("x", Some("def")))
  assert_eq(state.indentation("return x"), Some(2))
  assert_eq(tokens(state, "\t/* note")[1], ("/* note", Some("comment")))
  assert_eq(state.indentation("still a comment"), None)
  assert_eq(tokens(state, "more */ return `v${x}😀`;"), [
    ("more */", Some("comment")),
    (" ", None),
    ("return", Some("keyword")),
    (" ", None),
    ("`v${", Some("string-2")),
    ("x", Some("variable-2")),
    ("}", Some("string-2")),
    ("😀`", Some("string-2")),
    (";", None),
  ])
  assert_eq(state.indentation("}"), Some(0))
}

///|
test "numeric literals, regexp flags, and supplementary identifiers" {
  let state = @javascript.State::new()
  assert_eq(tokens(state, "0x1_fn .25e+2 0b1_n; /hi/gim; /hi/gg; 𠮷+😀;"), [
    ("0x1_fn", Some("number")),
    (" ", None),
    (".25e+2", Some("number")),
    (" ", None),
    ("0b1_n", Some("number")),
    (";", None),
    (" ", None),
    ("/hi/gim", Some("string-2")),
    (";", None),
    (" ", None),
    ("/hi/", Some("string-2")),
    ("gg", Some("variable")),
    (";", None),
    (" ", None),
    ("𠮷", Some("variable")),
    ("+", Some("operator")),
    ("😀", Some("variable")),
    (";", None),
  ])
  let spans = @javascript.tokenize("𠮷+😀")[0]
  assert_eq(spans.map(s => (s.start, s.end)), [(0, 2), (2, 3), (3, 5)])
}

///|
test "TypeScript arrow scope and JSON-LD keys use their dialect" {
  let ts = @javascript.State::new(dialect=TypeScript)
  let result = tokens(ts, "const f = (x: number): number => x;")
  assert_eq(result[7], ("x", Some("def")))
  assert_eq(result[10], ("number", Some("type")))
  assert_eq(result[result.length() - 2], ("x", Some("variable-2")))
  let ld = tokens(
    @javascript.State::new(dialect=JsonLd),
    "{\"@context\":\"x\",\"@value\":1}",
  )
  assert_eq(ld[1], ("\"@context\"", Some("meta")))
  assert_eq(ld[5], ("\"@value\"", Some("meta")))
  let json = tokens(@javascript.State::new(dialect=Json), "{\"@context\":1}")
  assert_eq(json[1], ("\"@context\"", Some("string property")))
}

///|
test "a raw start beyond a fragment cannot wrap into arrow lookahead" {
  fn parameter(start : Int32) -> String? {
    let state = @javascript.State::new()
    let source = @tokenizer.Line::new("x (a)=>a", start=1).segment(1, 8)
    let read = state.raw_line_reader(source)
    ignore(read(start, 0))
    ignore(read(1, 1))
    read(2, 2).1
  }
  assert_eq(parameter(0), Some("def"))
  assert_eq(parameter(20), Some("variable"))
  assert_eq(parameter(2147483647), Some("variable"))
}

///|
test "embedded assignment boundaries preserve JavaScript syntax across token callbacks" {
  let end_of = (source : String) => {
    let s = @javascript.State::new()
    let boundary = @javascript.ExpressionBoundary::new()
    let read = s.raw_line_reader(@tokenizer.Line::new(source))
    let mut pos = 0
    while pos < source.length() {
      let (end, style) = read(pos, pos)
      boundary.push(source.unsafe_view(start=pos, end~), style)
      pos = end
    }
    boundary.can_end()
  }
  for
    value in [
      "=class X { static { this.a=1 } }", "=new class { foo() {} }", "=`hi ${name}/tail`",
      "=foo", "!=title", "=() => { return 1 }", "=async x => await x", "=a?.b", "=import('pkg')",
      "=ok ? one : [two]", "='\"'", "=\"escaped\\\"\"", "=/\\p{Letter}+/u", "=`hi ${user}`",
      "=`hi ${fn(`nested ${x}`)} tail`", "=(x => x + 1)", "=({ a: [2] })", "=x,  ",
      "=x /* closed */",
    ] {
    assert_true(end_of(value), msg=value)
  }
  for
    value in [
      "=", "=()", "=(x +)", "=x +", "=a?.", "=import", "=ok ? one", "=ok ? one :",
      "='incomplete", "='\"\\'", "=/[a/", "=`", "=`incomplete", "=`hi ${user}", "=(x",
      "=f(", "=x /* open", "=x,,", "= (x =>",
    ] {
    assert_false(end_of(value), msg=value)
  }
}

///|
test "copied expression boundaries can diverge in a template substitution" {
  let b = @javascript.ExpressionBoundary::new()
  b.push("="[:], Some("operator"))
  b.push("`hello ${"[:], Some("string-2"))
  let other = b.copy()
  b.push("name"[:], Some("variable"))
  b.push("}"[:], Some("string-2"))
  b.push("`"[:], Some("string-2"))
  assert_true(b.can_end())
  assert_false(other.can_end())
}
