///|
test "column queries at and before the starting offset retain signed distances" {
  let line = "\ttext"
  assert_eq(@mode.count_column(line, end=0, 4), 0)
  assert_eq(@mode.count_column(line, end=2, 4, start_index=2, start_value=9), 9)
  assert_eq(
    @mode.count_column(line, end=-1, 4, start_index=2, start_value=9),
    6,
  )
  assert_eq(@mode.count_column(line, end=2, 4), 5)
}

///|
test "column helpers with tabs, leading whitespace and an empty line" {
  assert_eq(@mode.count_column("\t\tx", 4), 8)
  assert_eq(@mode.count_column(" \u{A0}\u{2028}\u{FEFF}x", 4), 4)
  assert_eq(@mode.count_column("\u{85}x", 4), 0)
  assert_eq(@mode.count_column("    ", 4), 4)
  assert_eq(@mode.count_column("", 4), 0)
  assert_eq(@mode.count_column("a\tb", end=3, 4), 5)
  assert_eq(@mode.find_column("a\tb\tc", 5, 4), 3)
  assert_eq(@mode.find_column("a\tb\tc", 4, 4), 2)
  assert_eq(@mode.find_column("a\tb\tc", 3, 4), 2)
  assert_eq(@mode.find_column("abc", 10, 4), 3)
  assert_eq(@mode.find_column("", 2, 4), 0)
  assert_eq(@mode.space_str(3), "   ")
  assert_eq(@mode.space_str(0), "")
}
