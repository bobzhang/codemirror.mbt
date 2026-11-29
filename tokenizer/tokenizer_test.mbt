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

///|
test "embedded segments share physical tab stops, indentation and virtual origins" {
  let line = @tokenizer.Line::new("\t<h>\t😀</h>", tab_size=4)
  let code = line.segment(4, 7)
  assert_eq(code.text, "\t😀")
  assert_eq(code.start, -4)
  assert_eq(code.column(1), 8)
  assert_eq(code.indentation(), 4)
  assert_eq(code.segment(1, 3).column(2), line.column(7))
}
