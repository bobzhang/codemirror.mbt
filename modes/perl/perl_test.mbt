///|
fn styled(s : @perl.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "prioritized numbers, words, sigils and operator boundaries" {
  let row = styled(
    @perl.State::new(),
    "my $x = -2.3e+4 + 0xF_ + 0b10_ + 1_2.5; print $1;",
  )
  for
    t in [
      ("-2.3e+4", Some("number")),
      ("0xF_", Some("number")),
      ("0b10_", Some("number")),
      ("1_2.5", Some("number")),
      ("$x", Some("variable")),
      ("$1", Some("variable-2")),
      ("=", Some("operator")),
    ] {
    assert_true(row.contains(t))
  }
  let long = @perl.State::new().tokenize_line(":".repeat(8000))
  assert_eq(long.last().unwrap().end, 8000)
}

///|
test "here documents and POD resume on the exact marker line" {
  let s = @perl.State::new()
  assert_true(styled(s, "print <<EOF;").contains(("<<EOF;", Some("string"))))
  assert_eq(styled(s, "😀 EOF"), [("😀 EOF", Some("string"))])
  assert_eq(styled(s, "EOF"), [("EOF", Some("string"))])
  assert_eq(styled(s, "=item book"), [("=item book", Some("string"))])
  assert_eq(styled(s, "=cut"), [("=cut", Some("string"))])
  assert_true(styled(s, "42;").contains(("42", Some("number"))))
}

///|
test "quote-like operators continue state between lines and scalar spans" {
  let s = @perl.State::new()
  ignore(styled(s, "my $s = qq{a"))
  let end = styled(s, "😀}; $s =~ /x/gi")
  assert_eq(end[0], ("😀}", Some("string")))
  assert_true(end.contains(("/x/gi", Some("string-2"))))
  let sub = styled(s, "s/foo/bar/ge")
  assert_true(sub.contains(("s/foo/", Some("string-2"))))
  assert_true(sub.contains(("bar/ge", Some("string-2"))))
  assert_eq(@perl.tokenize("😀")[0], [{ start: 0, end: 2, style: None, }])
}
