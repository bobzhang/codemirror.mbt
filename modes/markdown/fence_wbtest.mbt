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
