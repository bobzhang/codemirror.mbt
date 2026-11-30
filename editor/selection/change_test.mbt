///|
// Independent reference coordinates for a flat UTF-16 string with LF separators.
fn pos_at(text : String, offset : Int32) -> @selection.Pos {
  let mut line = 0
  let mut start = 0
  for i in 0..<offset {
    if text[i] == '\n' {
      line += 1
      start = i + 1
    }
  }
  @selection.Pos::new(line, offset - start)
}

///|
test "insert, delete and replace at every scalar boundary agree with flat UTF-16 offsets" {
  let source = "a😀b\n\n尾z"
  let boundaries = [0, 1, 3, 4, 5, 6, 7, 8]
  for start in boundaries {
    for stop in boundaries {
      guard start <= stop else { continue }
      let from = pos_at(source, start)
      let to = pos_at(source, stop)
      for inserted in ["", "Q", "甲\n😀", "\n尾\n"] {
        let lines = inserted.split("\n").map(s => s.to_owned()).collect()
        let changed = source[:start].to_owned() +
          inserted +
          source[stop:].to_owned()
        for offset in boundaries {
          let mapped = @selection.simple_selection(pos_at(source, offset)).after_replace(
            from, to, lines,
          )
          let expected = if offset < start {
            offset
          } else if offset <= stop {
            start + inserted.length()
          } else {
            offset - (stop - start) + inserted.length()
          }
          let head = mapped.primary().head
          let want = pos_at(changed, expected)
          assert_eq((head.line, head.ch), (want.line, want.ch))
          let backward = @selection.simple_selection(pos_at(source, offset)).after_replace(
            to, from, lines,
          )
          assert_true(backward.equals(mapped))
          assert_true(mapped.primary().empty())
        }
      }
    }
  }
}
