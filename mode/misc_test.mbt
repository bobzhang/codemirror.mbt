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
