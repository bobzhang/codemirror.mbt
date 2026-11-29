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
test "embedded delimiter lookups respect fragment limits, rewinds and overlapping matches" {
  let line = @tokenizer.Line::new("/**/xx/**/aaa")
  assert_eq(line.segment(0, 3).find_literal("*/", 0), None)
  assert_eq(line.find_literal("*/", 0), Some(2))
  assert_eq(line.segment(5, 10).find_literal("*/", 0), Some(3))
  assert_eq(line.find_literal("*/", 0), Some(2))
  assert_eq(line.find_literal("aa", 10), Some(10))
  assert_eq(line.find_literal("aa", 11), Some(11))
  assert_eq(line.find_literal("aa", 12), None)
}

///|
test "a visible fragment can end inside the physical leading indentation" {
  let line = @tokenizer.Line::new(" \t\ttext", tab_size=4, start=1)
  assert_eq(line.segment(0, 2).indentation(), 3)
  assert_eq(line.segment(0, 2).whitespace_end(), 2)
  assert_eq(line.segment(1, 2).indentation(), 3)
  assert_eq(line.segment(2, 5).indentation(), 7)
}

///|
test "closing searches reuse escaped failures but count slashes from each requested origin" {
  for
    text in [
      "x\\)y\\)z", "\\\\)tail", "\\\\\\)q", "x\\\\)x", "a\\)", "\\\\", "ab\\",
    ] {
    let source = @tokenizer.Line::new(text)
    for i in 0..<=text.length() {
      for end in i..<=text.length() {
        let fragment = source.segment(i, end)
        for pos in 0..<=fragment.text.length() {
          assert_eq(
            fragment.closing_delimiter(")", pos),
            @tokenizer.closing_delimiter(fragment.text, ")", pos),
          )
        }
      }
    }
  }
}
