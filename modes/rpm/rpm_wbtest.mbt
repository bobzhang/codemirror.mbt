///|
test "a changed local fragment or boundary invalidates a failed email" {
  let scan = EmailScan::new(immutable_line=false)
  assert_eq(scan.length_at("aaa@ ", 0), 0)
  assert_eq(scan.length_at("aza@d", 1), 4)
  assert_eq(scan.length_at("aaa x", 0), 0)
  assert_eq(scan.length_at("a@b x", 0), 3)
  assert_eq(scan.length_at("bbb", 0), 0)
  assert_eq(scan.length_at("bbb@c", 1), 4)
}
