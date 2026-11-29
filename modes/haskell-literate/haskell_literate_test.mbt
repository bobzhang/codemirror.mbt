///|
test "only a physical leading bird track introduces Haskell" {
  let s = @lhs.State::new()
  assert_eq(s.tokenize_line(""), [])
  assert_eq(s.tokenize_line(">"), [{ start: 0, end: 1, style: Some("meta"), }])
  for prose in [" >data", "\t>x", "𠮷>", "\\begin{code}"] {
    assert_eq(s.tokenize_line(prose), [
      { start: 0, end: prose.length(), style: Some("comment"), },
    ])
  }
  let tokens = s.tokenize_line(">data Δ = '𠮷'")
  assert_eq(tokens[1], { start: 1, end: 5, style: Some("keyword"), })
  assert_eq(tokens[tokens.length() - 1], {
    start: 10,
    end: 14,
    style: Some("string"),
  })
}

///|
test "Haskell comments survive prose and empty lines" {
  let rows = @lhs.tokenize(">{- outer\r\n-} prose\r\n\r>{- inner -} -} where\n")
  assert_eq(rows[1][0].style, Some("comment"))
  assert_eq(rows[2], [])
  assert_eq(rows[3][1].style, Some("comment"))
  assert_eq(rows[3][3].style, Some("keyword"))
  assert_eq(rows[4], [])
}

///|
test "each literate document has its own Haskell state" {
  let first = @lhs.State::new()
  ignore(first.tokenize_line(">{-"))
  let other = @lhs.State::new()
  assert_eq(other.tokenize_line(">name")[1].style, Some("variable"))
  assert_eq(first.tokenize_line(">name")[1].style, Some("comment"))
}
