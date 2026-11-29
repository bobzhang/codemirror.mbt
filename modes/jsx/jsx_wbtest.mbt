///|
test "a nested opener can end at a different comma than its outer group" {
  let routing = State::new().routing
  let closed = "<<T,>+<<U>, >"
  assert_true(routing.generic_arrow(closed, 0))
  assert_false(routing.generic_arrow(closed, 7))
  assert_true(routing.generic_arrow(closed, 1))
  assert_true(routing.generic_arrow(closed, 6))
  let without_outer_comma = "<<T,>+<U>"
  assert_false(routing.generic_arrow(without_outer_comma, 0))
  assert_true(routing.generic_arrow(without_outer_comma, 1))
  assert_false(routing.generic_arrow(without_outer_comma, 6))
}
