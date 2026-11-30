///|
fn range_at(anchor : Int32, head : Int32) -> Range {
  Range::new(Pos::new(0, anchor), Pos::new(0, head))
}

///|
fn endpoints(sel : Selection) -> Array[(Int32, Int32)] {
  sel.ranges.map(r => (r.anchor.ch, r.head.ch))
}

///|
test "compaction keeps the primary and direction across separate groups of overlaps" {
  let untouched = range_at(20, 22)
  let expected_primary = [2, 0, 1, 0, 1]
  for primary, expected in expected_primary {
    let ranges = [
      untouched,
      range_at(5, 2),
      range_at(10, 12),
      range_at(4, 7),
      range_at(11, 14),
    ]
    let sel = normalize_selection(None, ranges, primary)
    assert_eq(endpoints(sel), [(7, 2), (10, 14), (20, 22)])
    assert_eq(sel.prim_index, expected)
    assert_true(physical_equal(sel.ranges, ranges))
    assert_true(physical_equal(sel.ranges[2], untouched))
  }
}

///|
test "touching nonempty ranges and duplicate carets follow the editor option" {
  for
    (may_touch, expected, primary) in [
      (false, [(1, 7)], 0),
      (true, [(1, 4), (7, 4)], 1),
    ] {
    let ranges = [
      range_at(1, 4),
      range_at(7, 4),
      range_at(7, 7),
      range_at(7, 7),
    ]
    let sel = normalize_ranges_in_place(ranges, 3, may_touch)
    assert_eq(endpoints(sel), expected)
    assert_eq(sel.prim_index, primary)
  }
}

///|
test "a repeated primary caret keeps its first occurrence after compaction" {
  let caret = range_at(2, 2)
  let ranges = [caret, range_at(2, 4), caret]
  let sel = normalize_ranges_in_place(ranges, 2, true)
  assert_eq(endpoints(sel), [(2, 2), (2, 4)])
  assert_eq(sel.prim_index, 0)
  assert_true(physical_equal(sel.ranges[0], caret))
}

///|
test "a backwards multiline selection retains its outer endpoints and affinity" {
  let head = Pos::new(0, 1, sticky=Before)
  let anchor = Pos::new(2, 1, sticky=After)
  let ranges = [
    Range::new(Pos::new(1, 0), anchor),
    Range::new(Pos::new(1, 2), head),
  ]
  let sel = normalize_selection(None, ranges, 0)
  assert_eq(sel.ranges.length(), 1)
  assert_true(physical_equal(sel.primary().anchor, anchor))
  assert_true(physical_equal(sel.primary().head, head))
}
