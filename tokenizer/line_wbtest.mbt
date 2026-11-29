///|
test "local delimiter searches leave the physical line unindexed" {
  let line = Line::new("'\\" + "x\\".repeat(1024) + "*/")
  let part = line.segment(0, 2)
  assert_eq(part.closing_delimiter("'", 1, shared=false), (None, true))
  assert_eq(part.find_literal("*/", 0, shared=false), None)
  assert_true(line.columns.searches is None)
  assert_true(line.columns.backslashes is None)
}

///|
test "sparse lookups index only requested delimiter and backslash ranges" {
  let unqueried = "*/a\\b".repeat(1024)
  let text = "*/" + unqueried + "*/" + "\\".repeat(512) + "'"
  let line = Line::new(text)
  let end = 2 + unqueried.length()
  assert_eq(line.find_literal("*/", 0), Some(0))
  assert_eq(line.find_literal("*/", end), Some(end))
  assert_eq(line.columns.searches.unwrap()[("*/", false)].length(), 2)
  assert_eq(line.segment(1, end + 1).find_literal("*/", end - 1), None)
  assert_eq(line.find_literal("*/", 3), Some(7))
  assert_eq(line.columns.searches.unwrap()[("*/", false)].length(), 3)
  let slashes = end + 2
  let close = slashes + 512
  assert_eq(line.closing_delimiter("'", slashes + 2), (Some(close), false))
  assert_eq(line.closing_delimiter("'", slashes + 1), (None, false))
  assert_eq(line.columns.backslashes.unwrap().length(), 1)
}

///|
test "escape parity only examines the visible part of a backslash run" {
  let count = 65536
  let line = Line::new("\\".repeat(count) + "'")
  assert_eq(line.closing_delimiter("'", count), (Some(count), false))
  assert_true(line.columns.backslashes is None)
  assert_eq(line.closing_delimiter("'", count - 2), (Some(count), false))
  assert_eq(line.columns.backslashes.unwrap()[count], count - 2)
  let clipped = line.segment(0, 1024)
  assert_eq(clipped.closing_delimiter("'", 1021), (None, true))
  assert_eq(line.columns.backslashes.unwrap()[1024], 1021)
  assert_eq(line.closing_delimiter("'", 100), (Some(count), false))
  assert_eq(line.columns.backslashes.unwrap().length(), 1)
  assert_eq(line.columns.backslashes.unwrap()[count], 100)
}

///|
test "a clipped lookup records only starts at which the whole delimiter fits" {
  let line = Line::new("!" + "a".repeat(128) + "END")
  let clipped = line.segment(1, 5)
  assert_eq(clipped.find_literal("longer", 0), None)
  assert_true(line.columns.searches is None)
  assert_eq(clipped.find_literal("END", 0), None)
  let ranges = line.columns.searches.unwrap()[("END", false)]
  let miss = ranges[3]
  assert_eq(miss.first, 1)
  assert_false(miss.last_matches)
  assert_eq(line.segment(1, 131).find_literal("END", 0), None)
  assert_eq(line.find_literal("END", 1), Some(129))
  assert_eq(ranges.length(), 1)
  assert_eq(ranges[130].first, 1)
  assert_true(ranges[130].last_matches)
  assert_eq(line.segment(1, 131).find_literal("END", 0), None)
}

///|
test "a short quoted fragment ignores the first quote outside its visible text" {
  let line = Line::new("'" + "\\".repeat(65536) + "'")
  assert_eq(line.segment(0, 4).closing_delimiter("'", 1), (None, true))
  assert_true(line.columns.searches is None)
  assert_eq(line.columns.backslashes.unwrap()[4], 1)
  assert_eq(
    line.segment(4096, 4098).closing_delimiter("long", 0),
    (None, false),
  )
  assert_true(line.columns.searches is None)
  assert_eq(line.columns.backslashes.unwrap()[4098], 4096)
}

///|
test "forward and reverse adjacent misses form a single checked interval" {
  for reverse in [false, true] {
    let line = Line::new("x".repeat(1025))
    for step in 0..<1024 {
      let i = if reverse { 1023 - step } else { step }
      assert_eq(line.segment(i, i + 2).find_literal("*/", 0), None)
    }
    let ranges = line.columns.searches.unwrap()[("*/", false)]
    assert_eq(ranges.length(), 1)
    assert_eq(ranges[1024].first, 0)
  }
}
