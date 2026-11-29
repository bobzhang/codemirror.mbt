///|
fn spans(s : @mscgen.State, line : String) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "dialect words require a right boundary and constants are prefixes" {
  let m = @mscgen.State::new()
  let x = @mscgen.State::new(dialect=Xu)
  let g = @mscgen.State::new(dialect=Msgenny)
  assert_eq(spans(m, "xMSC😀"), [
    (0, 1, Some("base")),
    (1, 4, Some("keyword")),
    (4, 6, Some("base")),
  ])
  assert_eq(spans(m, "MsC_")[0], (0, 1, Some("base")))
  assert_eq(spans(x, "WoRdWrApEnTiTiEs")[0], (0, 16, Some("keyword")))
  assert_eq(spans(m, "wordwrapentities")[0].2, Some("base"))
  assert_eq(spans(m, "trueish")[0], (0, 4, Some("variable")))
  assert_eq(spans(g, "AUTOmode")[0], (0, 4, Some("variable")))
  assert_eq(spans(m, "auto")[0].2, Some("base"))
  assert_eq(spans(x, "XU")[0].2, Some("keyword"))
  assert_eq(spans(g, "XU")[0].2, Some("base"))
}

///|
test "arc alternatives keep upstream precedence" {
  let s = @mscgen.State::new()
  for
    a in [
      "|||", "...", "---", "--", "<->", "==", "<<=>>", "<=>", "..", "<<>>", "::",
      "<:>", "->", "=>>", "=>", ">>", ":>", "<-", "<<=", "<=", "<<", "<:", "X-",
      "-X",
    ] {
    assert_eq(spans(s, a), [(0, a.length(), Some("keyword"))])
  }
  assert_eq(spans(s, "="), [(0, 1, Some("operator"))])
}

///|
test "attribute lists persist across lines and standalone charts start independently" {
  let s = @mscgen.State::new(dialect=Xu)
  assert_eq(spans(s, "["), [(0, 1, Some("bracket"))])
  assert_eq(spans(s, "TITLE]"), [
    (0, 5, Some("attribute")),
    (5, 6, Some("bracket")),
  ])
  assert_eq(spans(s, "TITLE")[0].2, Some("base"))
  let other = @mscgen.State::new(dialect=Xu)
  ignore(s.tokenize_line("["))
  assert_eq(spans(other, "label")[0].2, Some("base"))
  assert_eq(spans(s, "ARCTEXTBGCOLOUR")[0].2, Some("attribute"))
  let g = @mscgen.State::new(dialect=Msgenny)
  assert_eq(spans(g, "[LABEL]")[0].2, Some("base"))
}

///|
test "multi-line comment and string continuations retain their token boundaries" {
  let s = @mscgen.State::new()
  assert_eq(spans(s, "\"a\\\"b\""), [
    (0, 5, Some("string")),
    (5, 6, Some("string")),
  ])
  assert_eq(spans(s, "\"open"), [(0, 5, Some("string"))])
  assert_eq(spans(s, "{/*xx"), [
    (0, 1, Some("bracket")),
    (1, 5, Some("comment")),
  ])
  assert_eq(spans(s, "*/x\""), [(0, 2, Some("comment")), (2, 4, Some("string"))])
  assert_eq(spans(s, "/*x/y*/"), [
    (0, 3, Some("comment")),
    (3, 7, Some("comment")),
  ])
  assert_eq(spans(s, "*/𠮷"), [(0, 2, Some("comment")), (2, 4, Some("base"))])
  assert_eq(@mscgen.tokenize("\r\n\r😀\n").map(row => row.length()), [
    0, 0, 1, 0,
  ])
}
