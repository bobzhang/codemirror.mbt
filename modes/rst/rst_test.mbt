///|
test "inline markup combines with base styles at raw token boundaries" {
  let st = @rst.State::new()
  let strong = st.tokenize_line("**😀**")
  assert_true(strong.iter().all(t => t.style == Some("null strong")))
  assert_eq((strong[2].start, strong[2].end), (2, 4))
  let lit = st.tokenize_line("` ` ``😀``")
  assert_eq(lit.last().unwrap().style, Some("null string-2"))
  let foot = st.tokenize_line("[4]_")
  assert_eq(foot[0].style, Some("quote"))
  assert_eq(foot[1].style, Some("quote number"))
  assert_eq(st.tokenize_line("head_")[0].style, Some("link"))
}

///|
test "Python examples, TeX directives, verbatim and substitution stages" {
  let st = @rst.State::new()
  let py = st.tokenize_line("   >>> return 12")
  assert_true(py.iter().any(t => t.style == Some("keyword")))
  assert_true(py.iter().any(t => t.style == Some("number number")))
  ignore(st.tokenize_line("plain"))
  let math = st.tokenize_line(".. math::")
  assert_eq(math.map(t => t.style), [
    Some("meta"),
    Some("keyword"),
    Some("meta"),
  ])
  assert_true(
    st.tokenize_line("  \\alpha").iter().any(t => t.style == Some("tag")),
  )
  ignore(st.tokenize_line("example::"))
  assert_eq(st.tokenize_line("\tverbatim")[0].style, Some("meta"))
  let sub = st.tokenize_line(".. |x| replace:: 😁")
  assert_true(sub.iter().any(t => t.style == Some("variable-2")))
  assert_true(sub.iter().any(t => t.style == Some("keyword")))
}

///|
test "scanning prose before later linked targets" {
  let st = @rst.State::new()
  let text = "a".repeat(8192) + "  target_"
  let tokens = st.tokenize_line(text)
  assert_eq(tokens.last().unwrap().style, Some("link"))
  assert_eq(tokens.last().unwrap().end, text.length())
}

///|
test "blank lines reset the editor's active embedded TeX state" {
  let lines = @rst.tokenize(".. math::\n  $x\n\n  y")
  assert_false(lines[1].iter().all(t => t.style is None))
  assert_true(lines[3].iter().all(t => t.style is None))
}

///|
test "failed references and roles share only the current unquoted name" {
  let text = ":arg,".repeat(2048) + " separate_"
  let s = @rst.State::new().tokenize_line(text)
  assert_eq(s[0].style, None)
  assert_eq(s[s.length() - 1].style, Some("link"))
  let refs = @rst.State::new().tokenize_line("alpha_ omega_:")
  assert_eq(refs[0].style, Some("link"))
  let roles = @rst.State::new().tokenize_line(":arg:\u{60}body\u{60}")
  assert_eq(roles[0].style, Some("meta"))
}
