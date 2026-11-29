///|
fn tokens(
  line : String,
  ez80~ : Bool = false,
) -> Array[(Int32, Int32, String?)] {
  @z80.tokenize_line(line, ez80~).map(s => (s.start, s.end, s.style))
}

///|
test "indentation, opcodes, conditions and numeric operands" {
  assert_eq(tokens("ld a,4"), [
    (0, 2, None),
    (2, 3, None),
    (3, 4, None),
    (4, 5, None),
    (5, 6, None),
  ])
  assert_eq(tokens("\tJP nc,88D"), [
    (0, 1, None),
    (1, 3, Some("keyword")),
    (3, 4, None),
    (4, 6, Some("var3")),
    (6, 7, None),
    (7, 10, Some("number")),
  ])
  let args = tokens(" ld ix,0fH 77O 01b 2x")
  assert_eq(args[3].2, Some("var2"))
  for i in [5, 7, 9] {
    assert_eq(args[i].2, Some("number"))
  }
  assert_eq(args[11].2, None)
}

///|
test "eZ80 suffixes and extended opcodes share the instruction context" {
  for op in ["ld.sil", "ld.no_such_suffix", "otirx", "tstio", "stmix"] {
    assert_eq(tokens("  " + op, ez80=true)[1].2, Some("keyword"))
  }
  assert_eq(tokens("  otirx")[1].2, None)
  assert_eq(tokens("  in")[1].2, Some("keyword"))
  assert_eq(tokens("  in", ez80=true)[1].2, None)
  assert_eq(tokens("  b_jump z")[1].2, Some("keyword"))
  assert_eq(tokens("  b_jump z", ez80=true)[1].2, None)
  assert_eq(tokens("  ldnn")[1].2, None)
  assert_eq(tokens("  xxhalt")[1].2, None)
  assert_eq(tokens("  hx")[1].2, Some("error"))
}

///|
test "directives, character literals and scalar-aligned fallback" {
  assert_eq(tokens("#def"), [(0, 4, Some("def"))])
  assert_eq(tokens(" #def"), [(0, 1, None), (1, 2, None), (2, 5, None)])
  assert_eq(tokens("'.' '𠮷'"), [
    (0, 3, Some("number")),
    (3, 4, None),
    (4, 5, None),
    (5, 7, None),
    (7, 8, None),
  ])
  assert_eq(tokens("'\\n'"), [(0, 4, Some("number"))])
  assert_eq(tokens("'\\'"), [(0, 3, Some("number"))])
  assert_eq(tokens("'\u{2028}'")[0], (0, 1, None))
  assert_eq(tokens("$fa%11;😀"), [
    (0, 3, Some("number")),
    (3, 6, Some("number")),
    (6, 9, Some("comment")),
  ])
  assert_eq(@z80.tokenize(" hl\r\n\r.ld\n").length(), 4)
}
