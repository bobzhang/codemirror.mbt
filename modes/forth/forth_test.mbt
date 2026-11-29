///|
fn tokens(state : @forth.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "definitions keep their Unicode names across lines and shadow builtins" {
  let state = @forth.State::new()
  assert_eq(tokens(state, ": Straße   dup"), [
    (": Straße   ", Some("def compilation")),
    ("dup", Some("builtin compilation")),
  ])
  assert_eq(tokens(state, "STRASSE ;  variable dUp"), [
    ("STRASSE ", Some("variable compilation")),
    (";", Some("builtin compilation")),
    ("  ", None),
    ("variable dUp", Some("def")),
  ])
  assert_eq(tokens(state, "DUP  ſwap STRAẞE"), [
    ("DUP  ", Some("variable")),
    ("ſwap ", Some("builtin")),
    ("STRAẞE", Some("atom")),
  ])
  assert_eq(tokens(state, "CREATE σςﬀ ΣΣFF"), [
    ("CREATE σςﬀ ", Some("def")),
    ("ΣΣFF", Some("variable")),
  ])
  // The portable dictionary uses Unicode 18 on JS, Native, and Wasm GC.
  assert_eq(state.tokenize_line("variable ɷ ꟝")[1].style, Some("variable"))
  let spans = state.tokenize_line("VALUE 𐐨😀 𐐀😀")
  assert_eq(spans.map(t => (t.start, t.end, t.style)), [
    (0, 11, Some("def")),
    (11, 15, Some("variable")),
  ])
  assert_eq(tokens(state, "varıable nope"), [
    ("varıable ", Some("atom")),
    ("nope", Some("atom")),
  ])
}

///|
test "compiler delimiters, named words, and their whitespace" {
  let state = @forth.State::new()
  assert_eq(tokens(state, ":noname\u{00a0}   POSTPONE if  postpone name"), [
    (":noname\u{00a0}", Some("builtin compilation")),
    ("   ", None),
    ("POSTPONE if  ", Some("builtin")),
    ("postpone ", Some("atom compilation")),
    ("name", Some("atom compilation")),
  ])
  assert_eq(tokens(state, "[  ' dup  ['] if  ]"), [
    ("[", Some("builtin compilation")),
    ("  ", None),
    ("' dup  ", Some("builtin")),
    ("['] if  ", Some("builtin")),
    ("]", Some("builtin compilation")),
  ])
  assert_eq(tokens(state, ";"), [(";", Some("builtin compilation"))])
  assert_eq(tokens(state, ":  "), [(":  ", Some("atom"))])
  assert_eq(tokens(state, "'"), [("'", Some("atom"))])
}

///|
test "strings and comments start at whole words and stop on the physical line" {
  let state = @forth.State::new()
  assert_eq(tokens(state, "( no) .( hi😀) S\" str\" \\ rest"), [
    ("( no)", Some("comment")),
    (" ", None),
    (".( hi😀)", Some("string")),
    (" ", None),
    ("S\" str\"", Some("string")),
    (" ", None),
    ("\\ rest", Some("comment")),
  ])
  assert_eq(tokens(state, "s\" .(x ( unterminated"), [
    ("s\" ", Some("atom")),
    (".(x ", Some("atom")),
    ("( unterminated", Some("comment")),
  ])
  assert_eq(tokens(state, "C\" open"), [("C\" open", Some("string"))])
  assert_eq(@forth.tokenize(": add\r\n\nadd ;\r").map(line => line.length()), [
    1, 0, 2, 0,
  ])
}

///|
test "numeric coercion accepts decimal and radix forms and excludes the upstream sentinel" {
  let state = @forth.State::new()
  for
    word in [
      "0", "+.5", "-1.", "1.e-2", "Infinity", "-Infinity", "+Infinity", "1e99999999",
      "0x10", "0B0101", "0O70", "0xffffffffffffffffffffffff", "68719476735.001",
    ] {
    assert_eq(tokens(state, word), [(word, Some("number"))])
  }
  for
    word in [
      "NaN", "INF", "infinity", "0x", "-0x10", "0b2", "0o8", "1e", "1_0", "--1",
      "68719476735", "+6.8719476735e10", "68719476735.00000001", "0x0FFFFffffF",
      "0o777777777777", "0b111111111111111111111111111111111111",
    ] {
    assert_eq(tokens(state, word), [(word, Some("atom"))])
  }
}

///|
test "long decimal significand and exponent can cancel exactly" {
  let state = @forth.State::new()
  let mantissa = "." + "0".repeat(65525) + "68719476735"
  assert_eq(state.tokenize_line(mantissa + "e65536")[0].style, Some("atom"))
  assert_eq(state.tokenize_line(mantissa + "e655360")[0].style, Some("number"))
  let zeros = "0".repeat(65525)
  assert_eq(
    state.tokenize_line("68719476735" + zeros + "e-65525")[0].style,
    Some("atom"),
  )
  assert_eq(
    state.tokenize_line("687194767350e-" + zeros + "1")[0].style,
    Some("atom"),
  )
}
