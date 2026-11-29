///|
test "closing fences retain their physical suffix across moving hidden origins" {
  fn expected(line : String, opening : String, origin : Int32, from : Int32) {
    let mut end = from.min(origin)
    let mut width = 0
    while end < line.length() && @tokenizer.is_space(line[end]) {
      if end >= origin {
        width += if line[end] == '\t' { 4 } else { 1 }
      }
      end += 1
    }
    if end < from.max(origin) {
      return None
    }
    let mut close = end
    while close < line.length() && line[close] == opening[0] {
      close += 1
    }
    if close - end < opening.length() {
      return None
    }
    while close < line.length() && line[close] == ' ' {
      close += 1
    }
    if close == line.length() {
      Some((end, width))
    } else {
      None
    }
  }
  for
    prefix in [
      "", "    ", "\t \t\t ", "   x \t ", "~~~", "x    ", "\u00A0\t ", "x\u2003",
    ] {
    for tail in ["", "x", "~~~", "~~~~~  ", "~~~\t", "````   ", "~~ ~~~"] {
      let line = prefix + tail
      let probe = Lookahead::new(line)
      for opening in ["~~~", "~~~~", "```"] {
        for from in 0..<=line.length() {
          for origin = line.length(); origin >= 0; origin = origin - 1 {
            assert_eq(
              probe.fence_indent(opening, origin, from),
              expected(line, opening, origin, from),
            )
          }
        }
      }
    }
  }
}

///|
test "a partial target index only answers when the examined units determine a match" {
  fn reference(line : String, start : Int32) -> Int32 {
    let mut nested = false
    for i = start; i < line.length(); {
      match line[i] {
        '\\' => {
          guard line.get(i + 1) is Some(c) && dot(c) else { break -1 }
          continue i + 2
        }
        '(' => {
          if nested {
            break -1
          }
          nested = true
        }
        ')' => {
          if !nested {
            break i
          }
          nested = false
        }
        _ => ()
      }
      continue i + 1
    } nobreak {
      -1
    }
  }
  for
    line in [
      "abc((q)))tail", "a(b)c(d)e)", "a\\(b)\\)x", "(a\\\nb)c)", "abc\\", "a(bc",
    ] {
    for start in 0..<line.length() {
      for end in (start + 1)..<=line.length() {
        let known = link_closers(line, start, end, '(', ')')
        for i in start..<end {
          if known[i - start] != -2 {
            assert_eq(known[i - start], reference(line, i))
          }
        }
      }
    }
  }
}

///|
test "line terminators respect UTF-16 view bounds and choose the first match" {
  let pad = "😀".repeat(510)
  let line = "\r\n" + pad + "\u2029\u2028\n\r" + pad + "\r"
  let view = line.unsafe_view(start=2, end=line.length() - 1)
  let offset = pad.length()
  for
    start in [0, 1, 127, offset - 1, offset, offset + 1, offset + 2, offset + 3] {
    assert_eq(first_line_terminator(view, start), offset.max(start))
  }
  assert_eq(first_line_terminator(view, offset + 4), view.length())
}
