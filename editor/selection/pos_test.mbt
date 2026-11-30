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

///|
test "clipping preserves in-range positions, including UTF-16 interiors" {
  let lines = ["", "a😀", "尾"]
  for i, text in lines {
    for ch in 0..<=text.length() {
      let pos = @selection.Pos::measured(i - 2, ch, Some(After), 1, 0.5).with_hit_side()
      let result = pos.clip(lines, first_line=-2)
      assert_true(physical_equal(result, pos))
    }
  }
}

///|
test "clipping to document or line boundaries resets metadata on a move" {
  let lines = ["a😀", "", "尾"]
  for
    (line, ch, want_line, want_ch) in [
      (6, 100, 7, 0),
      (7, 4, 7, 3),
      (8, 1, 8, 0),
      (9, -1, 9, 0),
      (10, -5, 9, 1),
    ] {
    let pos = @selection.Pos::measured(line, ch, Some(Before), -1, 2.0).with_hit_side()
    let clipped = pos.clip(lines, first_line=7)
    assert_eq((clipped.line, clipped.ch), (want_line, want_ch))
    assert_eq(
      (clipped.sticky, clipped.outside, clipped.x_rel, clipped.hit_side),
      (None, 0, 0.0, false),
    )
  }
}

///|
test "an empty source clips to its origin without looking up a line" {
  let empty : Array[String] = []
  for (line, ch) in [(0, 4), (5, 0), (5, -1), (5, 1), (6, 0)] {
    let pos = @selection.Pos::new(line, ch, sticky=After)
    let clipped = pos.clip(empty, first_line=5)
    assert_eq((clipped.line, clipped.ch), (5, 0))
    assert_eq(physical_equal(clipped, pos), line == 5 && ch == 0)
  }
}

///|
test "clipping absolute line numbers across the full signed range" {
  let lines = ["a", "尾😀"]
  let end = @selection.Pos::new(2147483647, 0).clip(
    lines,
    first_line=-2147483648,
  )
  assert_eq((end.line, end.ch), (-2147483647, 3))
  let at_max = @selection.Pos::new(2147483647, 2)
  assert_true(physical_equal(at_max.clip(lines, first_line=2147483646), at_max))
}
