///|
test "local delimiter searches leave the physical line unindexed" {
  let line = Line::new("'\\" + "x\\".repeat(1024) + "*/")
  let part = line.segment(0, 2)
  assert_eq(part.closing_delimiter("'", 1, shared=false), (None, true))
  assert_eq(part.find_literal("*/", 0, shared=false), None)
  assert_true(line.columns.searches is None)
  assert_true(line.columns.backslashes is None)
}
