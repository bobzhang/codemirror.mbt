///|
test "a one-unit child can resume anywhere in a hidden whitespace run" {
  let line = Lookahead::new("   x    ~~~")
  assert_eq(line.fence_indent("~~~", 8, 0), (3, None))
  assert_true(line.fence is Some(run) && run.from == 0 && run.end == 3)
  assert_eq(line.fence_indent("~~~", 8, 1), (3, None))
  assert_true(line.fence is Some(run) && run.from == 0)
  assert_eq(line.fence_indent("~~~", 8, 4), (8, Some(0)))
  assert_eq(line.fence_indent("~~~", 8, 7), (8, Some(0)))
}
