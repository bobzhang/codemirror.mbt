///|
using @selection {type Range, type Pos, normalize_ranges_in_place}

///|
fn range_at(anchor : Int32, head : Int32) -> Range {
  Range::new(Pos::new(0, anchor), Pos::new(0, head))
}

///|
fn endpoints(ranges : Array[Range]) -> Array[(Int32, Int32)] {
  ranges.map(r => (r.anchor.ch, r.head.ch))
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
    let result = normalize_ranges_in_place(ranges, primary_index=primary)
    assert_eq(endpoints(ranges), [(7, 2), (10, 14), (20, 22)])
    assert_eq(result, Some(expected))
    assert_true(physical_equal(ranges[2], untouched))
  }
}

///|
test "touching nonempty ranges and duplicate carets follow the editor option" {
  for
    (allow_touching, expected, primary) in [
      (false, [(1, 7)], 0),
      (true, [(1, 4), (7, 4)], 1),
    ] {
    let ranges = [
      range_at(1, 4),
      range_at(7, 4),
      range_at(7, 7),
      range_at(7, 7),
    ]
    let result = normalize_ranges_in_place(
      ranges,
      primary_index=3,
      allow_touching~,
    )
    assert_eq(endpoints(ranges), expected)
    assert_eq(result, Some(primary))
  }
}

///|
test "a repeated primary caret keeps its first occurrence after compaction" {
  let caret = range_at(2, 2)
  let ranges = [caret, range_at(2, 4), caret]
  assert_eq(
    normalize_ranges_in_place(ranges, primary_index=2, allow_touching=true),
    Some(0),
  )
  assert_eq(endpoints(ranges), [(2, 2), (2, 4)])
  assert_true(physical_equal(ranges[0], caret))
}

///|
test "a backwards multiline selection retains its outer endpoints and affinity" {
  let head = Pos::new(0, 1, sticky=Before)
  let anchor = Pos::new(2, 1, sticky=After)
  let ranges = [
    Range::new(Pos::new(1, 0), anchor),
    Range::new(Pos::new(1, 2), head),
  ]
  assert_eq(normalize_ranges_in_place(ranges, primary_index=0), Some(0))
  assert_eq(ranges.length(), 1)
  assert_true(physical_equal(ranges[0].anchor, anchor))
  assert_true(physical_equal(ranges[0].head, head))
}

///|
test "an invalid primary leaves the input ranges in their original order" {
  assert_eq(normalize_ranges_in_place([], primary_index=0), None)
  let ranges = [range_at(6, 4), range_at(3, 5)]
  for index in [-1, 2] {
    assert_eq(normalize_ranges_in_place(ranges, primary_index=index), None)
    assert_eq(endpoints(ranges), [(6, 4), (3, 5)])
  }
}

///|
test "mapping a backwards range through a multiline edit preserves its direction" {
  let from = Pos::new(1, 1)
  let range = Range::new(Pos::new(2, 5), Pos::new(0, 1))
  range.set_goal_column(9)
  let noop = @selection.Replacement::new(from, from, [])
  assert_true(physical_equal(noop.map_range(range), range))
  let edit = @selection.Replacement::new(from, Pos::new(2, 2), ["", "😀x"])
  let mapped = edit.map_range(range)
  assert_eq(
    (mapped.anchor.line, mapped.anchor.ch, mapped.head.line, mapped.head.ch),
    (2, 6, 0, 1),
  )
  assert_eq(mapped.goal_column, None)
  assert_eq(range.goal_column, Some(9))
}
