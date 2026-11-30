///|
test "logical starts and negative editor cursor fallbacks" {
  assert_eq(changes_token("0---", 1, true, _ => 1), (4, Some("tag")))
  assert_eq(changes_token("0---", 1, false, _ => 1), (4, None))
  assert_eq(changes_token("xabc", -3, false, _ => 1), (-2, None))
  assert_eq(changes_token("xa@b", -3, false, _ => 1), (0, Some("string")))
  assert_eq(changes_token("a@@b+c@d", 0, false, _ => 1), (1, None))
  assert_eq(changes_token("a@@b+c@d", 3, false, _ => 1), (8, Some("string")))
}
