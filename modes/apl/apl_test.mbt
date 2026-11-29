///|
fn tokens(s : @apl.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "the two APL operand flags survive lines and reset separately" {
  let s = @apl.State::new()
  assert_eq(tokens(s, "+¯1.2E3+"), [
    ("+", Some("function apl-conjugate")),
    ("¯1.2E3", Some("number")),
    ("+", Some("function apl-conjugate")),
  ])
  assert_eq(tokens(s, "x"), [("x", Some("keyword"))])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "⊢1⊥"), [
    ("⊢", Some("function apl-right")),
    ("1", Some("number")),
    ("⊥", Some("function apl-decode")),
  ])
}

///|
test "primitive styles preserve niladic, quoted, jot-dot and comment boundaries" {
  let s = @apl.State::new()
  assert_eq(tokens(s, "⍬<=∘.⌿←'😀'⍝ note"), [
    ("⍬", Some("niladic")),
    ("<", Some("function apl-null")),
    ("=", Some("function apl-null")),
    ("∘.", Some("function jot-dot")),
    ("⌿", Some("operator apl-reduce1Axis")),
    ("←", Some("apl-arrow")),
    ("'😀'", Some("string")),
    ("⍝ note", Some("comment")),
  ])
  assert_eq(tokens(s, "😀a\\B"), [
    ("😀a", Some("keyword")),
    ("\\B", Some("keyword")),
  ])
}
