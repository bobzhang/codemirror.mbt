///|
test "failed changelog ranges end before a later valid address" {
  let run = "x".repeat(2048)
  let edited = run + " other@d"
  for i in [0, 17, 1024] {
    guard email_at(edited, i) is NoAddressBefore(end) else {
      abort("unexpected email")
    }
    assert_eq(end, 2049)
  }
  guard email_at(edited, 2049) is AddressTo(end) else {
    abort("expected email")
  }
  assert_eq(end, 2056)
}
