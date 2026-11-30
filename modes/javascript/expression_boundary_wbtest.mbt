///|
test "nested assignment parentheses retain grammar without indentation walks" {
  let b = ExpressionBoundary::new()
  b.push("="[:], Some("operator"))
  for _ in 0..<8192 {
    b.push("("[:], None)
    assert_eq(b.parser.lexical.prev.unwrap().align, Some(false))
    assert_false(b.can_end())
  }
  b.push("x"[:], Some("variable"))
  let checkpoint = b.copy()
  for _ in 0..<8192 {
    b.push(")"[:], None)
  }
  assert_true(b.can_end())
  assert_false(checkpoint.can_end())
}
