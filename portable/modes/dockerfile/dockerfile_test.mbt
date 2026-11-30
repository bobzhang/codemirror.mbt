///|
fn styled(state : @dockerfile.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "directives, multi-stage aliases, array arguments and exposed ports" {
  let s = @dockerfile.State::new()
  assert_eq(styled(s, "  fRoM base aS x")[0:4].to_owned(), [
    ("  ", None),
    ("fRoM", Some("keyword")),
    (" base ", None),
    ("aS", Some("keyword")),
  ])
  assert_eq(styled(s, "RUN #missing"), [
    ("RUN", Some("keyword")),
    (" ", None),
    ("#missing", Some("error")),
  ])
  assert_eq(styled(s, "EXPOSE 80/udp 8080"), [
    ("EXPOSE", Some("keyword")),
    (" ", None),
    ("80", Some("number")),
    ("/udp ", None),
    ("8080", Some("number")),
  ])
  assert_eq(styled(s, "CMD [\"echo\",\"😀\"]"), [
    ("CMD", Some("keyword")),
    (" [", None),
    ("\"echo\"", Some("string")),
    (",", None),
    ("\"😀\"", Some("string")),
    ("]", None),
  ])
}

///|
test "continued quotes keep their phase across comments and empty lines" {
  let state = @dockerfile.State::new()
  ignore(styled(state, "RUN echo 'start \\"))
  assert_eq(styled(state, ""), [])
  assert_eq(styled(state, "😀' end"), [
    ("😀", Some("string")),
    ("'", Some("string")),
    (" end", None),
  ])
  ignore(styled(state, "RUN echo first \\"))
  assert_eq(styled(state, "# comment"), [("# comment", Some("comment"))])
  assert_eq(styled(state, "next"), [("next", None)])
  assert_eq(@dockerfile.tokenize("FROM x\r\n\rRUN y\n").length(), 4)
}

///|
test "JavaScript line separators block the standalone comment rule and preserve valid scalar bounds" {
  let line = "# [\u{2028}]😀"
  let state = @dockerfile.State::new()
  let tokens = styled(state, line)
  assert_eq(tokens.last().unwrap(), ("😀", None))
  assert_eq(tokens[0], ("#", None))
}
