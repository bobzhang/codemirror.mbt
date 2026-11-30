///|
test "linked-history rebasing shares plain unaffected ranges and clears saved display metadata" {
  let fixed = Pos::new(0, 1)
  let unaffected = Range::new(fixed, fixed)
  let measured = Pos::measured(1, 2, Some(Before), -1, 0.5).with_hit_side()
  let selected = Range::new(measured, Pos::new(3, 7))
  selected.set_goal_column(25)
  let later = Range::new(Pos::new(4, 6), Pos::new(4, 5))
  let original = Selection::new([unaffected, selected, later], 1)
  let result = rebase_saved_selection(original, 1, 3, -1)
  assert_true(physical_equal(result.ranges[0], unaffected))
  assert_eq(result.prim_index, 1)
  let range = result.primary()
  assert_eq(
    (range.anchor.line, range.anchor.ch, range.head.line, range.head.ch),
    (1, 2, 1, 0),
  )
  assert_eq(
    (
      range.anchor.sticky,
      range.anchor.outside,
      range.anchor.x_rel,
      range.anchor.hit_side,
    ),
    (None, 0, 0.0, false),
  )
  assert_eq(range.goal_column, None)
  assert_eq((result.ranges[2].anchor.line, result.ranges[2].anchor.ch), (3, 6))
  assert_eq(original.primary().anchor.sticky, Some(Before))
  assert_true(physical_equal(result, rebase_saved_selection(result, 8, 8, 0)))
}
