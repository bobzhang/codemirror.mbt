///|
test "raw reader releases and rebinds source on whitespace, early tokens, and replaced input" {
  let s = State::new()
  let r = TokenReader::new()
  let other = TokenReader::new()
  let long = "?end".repeat(4096)
  for i in 0..<4096 {
    let pos = i * 4
    assert_eq(
      r.read_token(s, long, pos, pos, whitespace=false),
      (pos + 1, Some("variable-2")),
    )
    assert_eq(
      r.read_token(s, long, pos + 1, pos + 1, whitespace=false),
      (pos + 4, Some("keyword")),
    )
    assert_eq(r.run is Some(_), i < 4095)
  }
  ignore(r.read_token(s, "??? " + "a".repeat(1000000), 0, 0, whitespace=false))
  assert_true(r.run is Some(_))
  assert_true(other.run is None)
  ignore(r.read_token(s, "???", 1, 1, whitespace=false))
  assert_eq(r.run.unwrap().line.length(), 3)
  ignore(r.read_token(s, "1", 0, 0, whitespace=false))
  assert_true(r.run is None)
  ignore(r.read_token(s, "????", 0, 0, whitespace=false))
  ignore(r.read_token(s, " ", 1, 0, whitespace=true))
  assert_true(r.run is None)
}
