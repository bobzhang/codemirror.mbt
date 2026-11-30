///|
fn styled(s : @powershell.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "finite vocabulary, operator boundaries and ordered numeric alternatives" {
  let s = @powershell.State::new()
  let row = styled(
    s, "Get-ChildItem get-childitemY IF if-x -iNotMatch- $ErrorActionPreference $$ C:\\X @(",
  )
  for
    tok in [
      ("Get-ChildItem", Some("builtin")),
      ("get-childitemY", Some("identifier")),
      ("IF", Some("keyword")),
      ("if-x", Some("identifier")),
      ("-iNotMatch", Some("operator")),
      ("$ErrorActionPreference", Some("builtin")),
      ("$$", Some("builtin")),
      ("C:", Some("builtin")),
      ("@(", Some("punctuation")),
    ] {
    assert_true(row.contains(tok))
  }
  for n in ["0xabc", "0xeld", "12.", "1.e2", ".2dKB", "12.5e-2TB"] {
    let tokens = styled(s, n)
    let expected = match n {
      "12." => "12"
      "0xeld" => "0xel"
      _ => n
    }
    assert_eq(tokens[0], (expected, Some("number")))
  }
}

///|
test "interpolation returns to the enclosing here-string after nested quotes and parentheses" {
  let s = @powershell.State::new()
  assert_eq(styled(s, "@\""), [("@\"", Some("string"))])
  let row = styled(s, "A$(\"B$(1+2)C\")D😀")
  assert_eq(row[0], ("A", Some("string")))
  assert_eq(row.last().unwrap(), ("D😀", Some("string")))
  assert_true(row.contains(("1", Some("number"))))
  assert_eq(styled(s, "\"@;42").last().unwrap(), ("42", Some("number")))
}

///|
test "multiline comments and braced variables preserve scalar-aligned state" {
  let rows = @powershell.tokenize("<# xx\r\n😀#> ${a\nb😀} ?")
  assert_eq(rows[1][0], { start: 0, end: 4, style: Some("comment"), })
  assert_eq(rows[2][0], { start: 0, end: 4, style: Some("variable-2"), })
  let plain = @powershell.State::new().tokenize_line("😀")
  assert_eq(plain, [{ start: 0, end: 2, style: Some("error"), }])
}
