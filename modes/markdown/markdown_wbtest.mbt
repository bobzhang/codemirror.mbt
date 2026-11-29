///|
test "detached paragraph horizontal rules share one suffix scan" {
  let n = 512
  for
    (line, expected) in [
      ("a " + "* ".repeat(n) + "z", 0),
      ("a " + "* ".repeat(n), n - 2),
    ] {
    let mut scans = 0
    let info = Lookahead::new(line)
    let ahead = {
      ..info,
      horizontal: @lazy.Lazy(() => {
        scans += 1
        horizontal_starts(line)
      }),
    }
    let cursor : Cursor[Unit] = {
      string: line,
      line_start: 0,
      start: 0,
      pos: 0,
      visual_column: i => i,
      lookahead: () => ahead,
      is_blank: () => false,
      has_link_definition: () => false,
      next_heading: () => None,
      delegate: (_, start, pos) => (start, pos, None),
    }
    let mut hits = 0
    for i in 0..<n {
      cursor.pos = 2 + i * 2
      if cursor.horizontal_rule() {
        hits += 1
      }
    }
    assert_eq(hits, expected)
    assert_eq(scans, 1)
  }
}
