///|
test "detached paragraph horizontal rules share one suffix scan" {
  let n = 512
  for
    (line, expected) in [
      ("a " + "* ".repeat(n) + "z", 0),
      ("a " + "* ".repeat(n), n - 2),
    ] {
    let ahead = Lookahead::new(line[:])
    let mut first_limit = 0
    let cursor : Cursor[Unit] = {
      string: line,
      host_line: None,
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
      if i == 0 {
        first_limit = ahead.horizontal.next
      } else {
        assert_eq(ahead.horizontal.next, first_limit)
      }
    }
    assert_eq(hits, expected)
  }
}

///|
test "an early horizontal-rule mismatch never examines the distant suffix" {
  for suffix in [" ", "*"] {
    let line = "*x" + suffix.repeat(1 << 20)
    let ahead = Lookahead::new(line[:])
    assert_false(ahead.horizontal_rule(0))
    assert_eq(ahead.horizontal.next, line.length())
  }
}

///|
test "clipped horizontal rules examine only the exposed suffix" {
  let n = 256
  let text = "** * ** ".repeat(n)
  let mut visited = 0
  for i in 0..<n {
    let end = i * 8 + 5
    let line = text[:end].to_owned()
    let ahead = Lookahead::new(line[:])
    assert_false(ahead.horizontal_rule(end - 2))
    visited += end - ahead.horizontal.next
    assert_eq(ahead.horizontal.next, end - 2)
  }
  assert_eq(visited, 2 * n)
}

///|
test "reused link-definition bounds include the colon and exclude a following line break" {
  let s = State::new()
  let physical = " [x]: a\u2028z"
  for right in [2, 5, 8, 6, 4, 7, 9] {
    let prefix = physical.unsafe_view(start=0, end=right)
    assert_eq(s.has_definition(prefix, 1), right >= 5 && right <= 7)
  }
}

///|
test "SETEXT lookahead changes between sibling Markdown windows" {
  let s = State::new()
  for
    (next, expected) in [
      ("===", Some(1)),
      ("===!", None),
      ("---", Some(2)),
      ("===!", None),
    ] {
    assert_eq(s.heading_after(Some(next)), expected)
  }
  assert_eq(s.heading_after(None), None)
}
