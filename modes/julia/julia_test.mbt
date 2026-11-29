///|
fn tokens(state : @julia.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "scoped definitions, nested annotations, indexing and Julia numerics" {
  let state = @julia.State::new(indent_unit=4)
  assert_eq(tokens(state, "function M.f(x::Vector{T})"), [
    ("function", Some("keyword")),
    (" ", None),
    ("M", Some("variable")),
    (".", Some("operator")),
    ("f", Some("def")),
    ("(", None),
    ("x", Some("variable")),
    ("::Vector{T", Some("builtin")),
    ("}", Some("builtin")),
    (")", None),
  ])
  assert_eq(state.indentation("x"), 4)
  assert_eq(state.indentation("end"), 0)
  assert_eq(tokens(state, "[end:1.25e-2im,0xABC]"), [
    ("[", None),
    ("end", Some("number")),
    (":", Some("operator")),
    ("1.25e-2im", Some("number")),
    (",", None),
    ("0xABC", Some("number")),
    ("]", None),
  ])
  assert_eq(tokens(state, "end"), [("end", Some("keyword"))])
  assert_eq(state.indentation(""), 0)
}

///|
test "character escapes retain the full unsigned code point value" {
  let state = @julia.State::new()
  assert_eq(tokens(state, "'😀' '\\u03BB' '\\U0001F600'"), [
    ("'😀'", Some("string")),
    (" ", None),
    ("'\\u03BB'", Some("string")),
    (" ", None),
    ("'\\U0001F600'", Some("string")),
  ])
  assert_eq(tokens(state, "'\\UFFFFFFFF'"), [("'\\UFFFFFFFF'", Some("error"))])
  assert_eq(@julia.tokenize("𠮷∘😀\r\n")[0].map(t => (t.start, t.end)), [
    (0, 2),
    (2, 3),
    (3, 5),
  ])
}

///|
test "nested block comments and escaped supplementary characters" {
  let s = @julia.State::new()
  assert_eq(tokens(s, "#= a #= b"), [
    ("#= a ", Some("comment")),
    ("#= b", Some("comment")),
  ])
  assert_eq(tokens(s, "c =# 😀 =# x"), [
    ("c =#", Some("comment")),
    (" 😀 =#", Some("comment")),
    (" ", None),
    ("x", Some("variable")),
  ])
  assert_eq(tokens(s, "\"a\\😀z\""), [
    ("\"a", Some("string")),
    ("\\😀z", Some("string")),
    ("\"", Some("string")),
  ])
}

///|
test "consecutive Julia tokens can reuse a scan to a brace or quote" {
  let s = @julia.State::new()
  let word = "x∘".repeat(2000) + "x"
  assert_eq(s.tokenize_line(word).length(), 4001)
  let line = "::T{" + ",".repeat(2000)
  assert_eq(s.tokenize_line(line).length(), 2000)
  assert_eq(tokens(s, "} 3"), [
    ("}", Some("builtin")),
    (" ", None),
    ("3", Some("number")),
  ])
  assert_eq(tokens(s, "x∘a\"ok\""), [
    ("x∘a\"ok", Some("string")),
    ("\"", Some("string")),
  ])
}
