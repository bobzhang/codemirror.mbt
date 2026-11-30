///|
test "document order uses lines and UTF-16 columns, with affinity for cursor equality" {
  let before = @selection.Pos::new(3, "x😀".length(), sticky=Before)
  let after = @selection.Pos::new(3, 3, sticky=After)
  let next_line = @selection.Pos::new(4, 0)
  assert_true(before == after)
  assert_eq(@selection.cmp(before, after), 0)
  assert_false(@selection.equal_cursor_pos(before, after))
  assert_true(@selection.cmp(after, next_line) < 0)
  assert_true(physical_equal(@selection.min_pos(before, after), after))
  assert_true(physical_equal(@selection.max_pos(before, after), before))
}

///|
test "copying document coordinates discards measurements and adding a hit flag keeps the source" {
  let measured = @selection.Pos::measured(2, 5, Some(After), -1, 0.5)
  let hit = measured.with_hit_side()
  assert_false(measured.hit_side())
  assert_true(hit.hit_side())
  assert_eq((hit.sticky(), hit.outside(), hit.x_rel()), (Some(After), -1, 0.5))
  let copy = @selection.copy_pos(hit)
  assert_eq((copy.line(), copy.ch()), (2, 5))
  assert_eq(
    (copy.sticky(), copy.outside(), copy.x_rel(), copy.hit_side()),
    (None, 0, 0.0, false),
  )
}
