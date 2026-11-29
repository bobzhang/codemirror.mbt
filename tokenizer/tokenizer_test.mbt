///|
test "embedded readers share visual columns across jumps and hidden tabs" {
  let line = @tokenizer.Line::new(" \t\t😀x\t", tab_size=4, start=2)
  assert_eq(line.indentation(), 4)
  assert_eq(line.column(3), 4)
  assert_eq(line.column(6), 7)
  assert_eq(line.column(2), 0)
  assert_eq(line.column(1), -3)
  assert_eq(line.column(7), 8)
}
