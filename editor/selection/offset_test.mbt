///|
fn check_pos(pos : @selection.Pos, expected : @selection.Pos) -> Unit raise {
  assert_eq((pos.line, pos.ch), (expected.line, expected.ch))
}

///|
test "offsets in surrogate pairs and CRLF use UTF-16 code units" {
  let lines = ["a😀", "", "中", ""]
  let expected = [
    (7, 0),
    (7, 1),
    (7, 2),
    (7, 3),
    (7, 3),
    (8, 0),
    (8, 0),
    (9, 0),
    (9, 1),
    (9, 1),
    (10, 0),
  ]
  let canonical = [0, 1, 2, 3, 3, 5, 5, 7, 8, 8, 10]
  for offset, coords in expected {
    let pos = @selection.pos_from_index(
      lines,
      offset,
      first_line=7,
      line_separator="\r\n",
    )
    assert_eq((pos.line, pos.ch), coords)
    assert_eq(
      @selection.index_from_pos(lines, pos, first_line=7, line_separator="\r\n"),
      canonical[offset],
    )
  }
}

///|
test "clip to document and line boundaries, including an empty source" {
  for lines in [[], [""]] {
    for offset in [-1, 0, 1] {
      check_pos(
        @selection.pos_from_index(lines, offset),
        @selection.Pos::new(0, 0),
      )
    }
    assert_eq(@selection.index_from_pos(lines, @selection.Pos::new(4, 5)), 0)
  }
  let lines = ["", "xy", "尾😀"]
  for
    (line, ch, offset) in [
      (-5, 100, 0),
      (-4, 1, 0),
      (-3, -1, 1),
      (-3, 500, 3),
      (-2, 2, 6),
      (0, -1, 7),
    ] {
    assert_eq(
      @selection.index_from_pos(
        lines,
        @selection.Pos::new(line, ch),
        first_line=-4,
      ),
      offset,
    )
  }
  check_pos(
    @selection.pos_from_index(lines, -8, first_line=-4),
    @selection.Pos::new(-4, 0),
  )
  check_pos(
    @selection.pos_from_index(lines, 55, first_line=-4),
    @selection.Pos::new(-2, 3),
  )
}

///|
test "each line start matches the length of the preceding serialized text" {
  let lines = ["😀", "", "a中", "", "last", ""]
  for separator in ["", "\n", "\r\n", "😀!", "----"] {
    let sep = if separator == "" { "\n" } else { separator }
    for i, line in lines {
      let start = if i == 0 {
        0
      } else {
        lines[:i].to_owned().join(sep).length() + sep.length()
      }
      for ch in 0..<=line.length() {
        let pos = @selection.Pos::new(20 + i, ch)
        assert_eq(
          @selection.index_from_pos(
            lines,
            pos,
            first_line=20,
            line_separator=separator,
          ),
          start + ch,
        )
        check_pos(
          @selection.pos_from_index(
            lines,
            start + ch,
            first_line=20,
            line_separator=separator,
          ),
          pos,
        )
      }
      if i + 1 < lines.length() {
        for j in 1..<sep.length() {
          check_pos(
            @selection.pos_from_index(
              lines,
              start + line.length() + j,
              first_line=20,
              line_separator=separator,
            ),
            @selection.Pos::new(20 + i, line.length()),
          )
        }
      }
    }
  }
}
