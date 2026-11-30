///|
fn r(line : Int32, anchor : Int32, head : Int32) -> @selection.Range {
  @selection.Range::new(
    @selection.Pos::new(line, anchor),
    @selection.Pos::new(line, head),
  )
}

///|
fn columns(sel : @selection.Selection) -> Array[(Int32, Int32)] {
  sel.ranges.map(range => (range.anchor.ch, range.head.ch))
}

///|
test "sorting and merging retains the primary range and the direction of the first nonempty range" {
  for (primary, expected) in [(0, 1), (1, 0), (2, 0), (3, 0)] {
    let ranges = [r(0, 12, 11), r(0, 6, 9), r(0, 5, 2), r(0, 4, 7)]
    let sel = @selection.normalize_ranges_in_place(
      ranges,
      primary_index=primary,
    )
    assert_eq(columns(sel), [(9, 2), (12, 11)])
    assert_eq(sel.prim_index, expected)
    assert_true(physical_equal(ranges, sel.ranges))
  }
}

///|
test "touching selections and empty cursors at their boundary" {
  for
    (allow_touching, expected, primary) in [
      (false, [(1, 7)], 0),
      (true, [(1, 4), (7, 4)], 1),
    ] {
    let ranges = [r(0, 1, 4), r(0, 7, 4), r(0, 7, 7), r(0, 7, 7)]
    let sel = @selection.normalize_ranges_in_place(
      ranges,
      primary_index=3,
      allow_touching~,
    )
    assert_eq(columns(sel), expected)
    assert_eq(sel.prim_index, primary)
  }
  // A caret sorted before a backward range leaves that range's direction intact.
  let sel = @selection.normalize_ranges_in_place(
    [r(0, 2, 2), r(0, 5, 2)],
    primary_index=0,
  )
  assert_eq(columns(sel), [(5, 2)])
}

///|
test "mapping an edit re-normalizes newly adjacent ranges using the selected touching policy" {
  let initial = @selection.Selection::new([r(0, 1, 3), r(0, 8, 6)], 1)
  let from = @selection.Pos::new(0, 3)
  let to = @selection.Pos::new(0, 6)
  let merged = initial.after_replace(from, to, [""])
  assert_true(merged.equals(initial.after_replace(from, to, [])))
  assert_eq(columns(merged), [(1, 5)])
  assert_eq(merged.prim_index, 0)
  let separate = initial.after_replace(from, to, [""], allow_touching=true)
  assert_eq(columns(separate), [(1, 3), (5, 3)])
  assert_eq(separate.prim_index, 1)
  assert_eq(columns(initial), [(1, 3), (8, 6)])
}

///|
test "positions before an edit keep cursor affinity, positions covered by it land at the inserted end" {
  let before = @selection.Pos::new(4, 0, sticky=Before)
  let end = @selection.Pos::new(4, 4, sticky=After)
  let sel = @selection.Selection::new([@selection.Range::new(end, before)], 0)
  let range = sel
    .after_replace(@selection.Pos::new(4, 1), end, ["x", "😀"])
    .primary()
  assert_eq(
    (range.anchor.line, range.anchor.ch, range.anchor.sticky),
    (5, 2, None),
  )
  assert_true(physical_equal(range.head, before))
}

///|
test "no-op edits preserve affinity and touching ranges for both empty-text representations" {
  let p = @selection.Pos::new(0, 2, sticky=Before)
  let other = @selection.Pos::new(0, 2, sticky=After)
  let initial = @selection.Selection::new(
    [
      @selection.Range::new(@selection.Pos::new(0, 0), p),
      @selection.Range::new(other, @selection.Pos::new(0, 4)),
    ],
    1,
  )
  for text in [[], [""]] {
    let unchanged = initial.after_replace(p, other, text)
    assert_true(physical_equal(unchanged, initial))
    assert_eq(unchanged.ranges[0].head.sticky, Some(Before))
    assert_eq(unchanged.primary().anchor.sticky, Some(After))
  }
}

///|
test "separate groups retain their primary and untouched ranges when earlier groups collapse" {
  let untouched = r(0, 20, 22)
  for (primary, expected_primary) in [(0, 2), (1, 0), (2, 1), (3, 0), (4, 1)] {
    let ranges = [untouched, r(0, 5, 2), r(0, 10, 12), r(0, 4, 7), r(0, 11, 14)]
    let sel = @selection.normalize_ranges_in_place(
      ranges,
      primary_index=primary,
    )
    assert_eq(columns(sel), [(7, 2), (10, 14), (20, 22)])
    assert_eq(sel.prim_index, expected_primary)
    assert_true(physical_equal(ranges[2], untouched))
  }
}

///|
test "repeated references to the same primary caret follow its first occurrence" {
  let caret = r(0, 2, 2)
  let ranges = [caret, r(0, 2, 4), caret]
  let sel = @selection.normalize_ranges_in_place(
    ranges,
    primary_index=2,
    allow_touching=true,
  )
  assert_eq(columns(sel), [(2, 2), (2, 4)])
  assert_eq(sel.prim_index, 0)
}

///|
test "range snapshots own their endpoints and preserve cursor metadata" {
  let anchor = @selection.Pos::measured(2, 3, Some(Before), -1, 0.5).with_hit_side()
  let range = @selection.Range::new(anchor, anchor)
  range.set_goal_column(17)
  let copy = range.copy()
  assert_true(!physical_equal(copy.anchor, anchor))
  assert_true(physical_equal(copy.anchor, copy.head))
  assert_eq(
    (copy.anchor.line, copy.anchor.ch, copy.anchor.sticky),
    (2, 3, Some(Before)),
  )
  assert_eq(
    (copy.anchor.outside, copy.anchor.x_rel, copy.anchor.hit_side),
    (-1, 0.5, true),
  )
  range.set_goal_column(20)
  assert_eq(copy.goal_column, Some(17))
  let head = @selection.Pos::new(2, 3, sticky=After)
  let separate = @selection.Range::new(anchor, head).copy()
  assert_true(!physical_equal(separate.head, head))
  assert_true(!physical_equal(separate.head, separate.anchor))
  assert_eq(separate.head.sticky, Some(After))
}
