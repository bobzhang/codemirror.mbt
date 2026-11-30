///|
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
test "positions after replacement agree with flat UTF-16 offsets in either endpoint order" {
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
        let forward = @selection.Replacement::new(from, to, lines)
        let backward = @selection.Replacement::new(to, from, lines)
        for offset in boundaries {
          let expected = if offset < start {
            offset
          } else if offset <= stop {
            start + inserted.length()
          } else {
            offset - (stop - start) + inserted.length()
          }
          let want = pos_at(changed, expected)
          let pos = pos_at(source, offset)
          assert_true(forward.map_pos(pos) == want)
          assert_true(backward.map_pos(pos) == want)
        }
      }
    }
  }
}

///|
test "empty edits retain affinity and covered positions get a new cursor at the inserted end" {
  let caret = @selection.Pos::new(2, 2, sticky=After)
  for empty in [[], [""]] {
    let edit = @selection.Replacement::new(caret, caret, empty)
    assert_true(physical_equal(edit.map_pos(caret), caret))
    assert_true(physical_equal(edit.map_pos(edit.to), caret))
  }
  let to = @selection.Pos::new(4, 1)
  let deletion = @selection.Replacement::new(caret, to, [])
  let before = @selection.Pos::new(1, 2, sticky=Before)
  assert_true(physical_equal(deletion.map_pos(before), before))
  let mapped = deletion.map_pos(to)
  assert_eq((mapped.line, mapped.ch, mapped.sticky), (2, 2, None))
}
