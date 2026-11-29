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
  let split : (@tokenizer.Line, Int32, Int32) -> @tokenizer.Line = @tokenizer.Line::segment
  let code = split(line, 4, 7)
  assert_eq(code.text, "\t😀")
  assert_eq(code.start, -4)
  assert_eq(code.column(1), 8)
  assert_eq(code.indentation(), 4)
  assert_eq(code.segment(1, 3).column(2), line.column(7))
}

///|
test "segment bounds use the same scalar alignment as their text" {
  let line = @tokenizer.Line::new("a😀x")
  let segment = line.segment(2, 4)
  assert_eq(segment.text, "x")
  assert_eq(segment.column(0), 3)
  assert_eq(segment.whitespace_end(), -3)
  assert_eq(line.segment(100, 200).column(0), 4)
}

///|
test "signed virtual origins retain visual columns outside the physical line" {
  let negative = @tokenizer.Line::new("\tx", tab_size=4, start=-2)
  assert_eq(negative.start, -2)
  assert_eq(negative.column(1), 6)
  assert_eq(negative.indentation(), 6)
  let after = @tokenizer.Line::new("\tx", tab_size=4, start=5)
  assert_eq(after.start, 5)
  assert_eq(after.column(0), -8)
  assert_eq(after.indentation(), -4)
}

///|
test "fragments share tab stops across changing visible virtual starts" {
  let ln = @tokenizer.Line::new("x\t<b>\tq", tab_size=4)
  assert_eq(ln.column(7), 9)
  assert_eq(ln.column(1), 1)
  assert_eq(ln.column(2), 4)
  assert_eq(ln.column(3), 5)
  assert_eq(ln.column(6), 8)
  let prefix = ln.segment_with_start(0, 1, 3)
  assert_eq(prefix.column(0), -3)
  let later = ln.segment_with_start(2, 5, 2)
  assert_eq(later.column(2), 2)
}

///|
test "a far negative virtual start still has a representable column at zero" {
  let line = @tokenizer.Line::new("ab")
  assert_eq(line.segment_with_start(0, 2, -2147483647).column(0), 2147483647)
}
