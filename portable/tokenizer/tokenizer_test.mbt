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

///|
test "lookahead and actual readers can alternate among several distant hits" {
  let prefix = "<script>async /*x</script>".repeat(256)
  let source = @tokenizer.Line::new(prefix + "*/ /* a */ /* b */")
  for start in 0..<256 {
    assert_eq(source.find_literal("*/", start), Some(prefix.length()))
    assert_eq(
      source.find_literal("*/", prefix.length() + 2),
      Some(prefix.length() + 8),
    )
    assert_eq(
      source.find_literal("*/", prefix.length() + 10),
      Some(prefix.length() + 16),
    )
  }
  let text = "x" + "\\".repeat(2048)
  let source = @tokenizer.Line::new(text)
  for start in 0..<256 {
    let fragment = source.segment(0, text.length() - start)
    assert_eq(
      fragment.closing_delimiter(")", start),
      (None, (fragment.text.length() - start.max(1)) % 2 == 1),
    )
  }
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
test "block comment lookahead respects every clipped edge and nested start" {
  let text = " /* one */ /* two /* nested */ \t /*missing"
  let source = @tokenizer.Line::new(text)
  for limit in [text.length(), 12, 10, 15, 25, text.length()] {
    for from in [0, 10, 17, 20] {
      let from = from.min(limit)
      let part = source.segment(from, limit)
      assert_eq(
        part.block_trivia_end(0),
        @tokenizer.block_trivia_end(part.text, 0),
      )
    }
  }
}

///|
test "whitespace runs end at the first nonspace UTF-16 offset" {
  for unit in [" ", "\t", "\u00A0", "\uFEFF"] {
    for length in 1..<=12 {
      let prefix = "😀" + unit.repeat(length)
      for suffix in ["", "\t\u2029 "] {
        let text = prefix + suffix
        assert_eq(@tokenizer.whitespace_end(text, 2), text.length())
        for stop in ["x", "😀", "\u0085", "\u200B"] {
          assert_eq(
            @tokenizer.whitespace_end(text + stop + unit, 2),
            text.length(),
          )
        }
      }
    }
  }
}
