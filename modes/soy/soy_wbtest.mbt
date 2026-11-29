///|
test "closing-tag name lookups borrow their original text" {
  let tag = "/" + "z".repeat(4096)
  let name = tag_name(tag)
  assert_true(physical_equal(name.data(), tag))
  assert_eq(name.length(), tag.length() - 1)
}
