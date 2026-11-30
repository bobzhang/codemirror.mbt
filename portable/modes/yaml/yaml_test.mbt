///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @yaml.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "plain keys, keywords and Unicode fallback keep scalar boundaries" {
  assert_eq(spans("😀𠮷:\u{00a0}TrUe"), [
    (0, 4, Some("atom")),
    (4, 6, Some("meta")),
    (6, 10, Some("keyword")),
  ])
  assert_eq(spans("😀#𠮷"), [(0, 2, None), (2, 3, None), (3, 5, None)])
  assert_eq(spans("  #😀"), [
    (0, 1, None),
    (1, 2, None),
    (2, 5, Some("comment")),
  ])
  assert_eq(spans("@#: 1"), [
    (0, 2, Some("atom")),
    (2, 4, Some("meta")),
    (4, 5, Some("number")),
  ])
  assert_eq(spans("::: yes"), [
    (0, 1, None),
    (1, 2, Some("atom")),
    (2, 4, Some("meta")),
    (4, 7, Some("keyword")),
  ])
}

///|
test "inline mapping and list separators have distinct state transitions" {
  assert_eq(spans("{n: 1,2, x: 1 }"), [
    (0, 1, Some("meta")),
    (1, 2, Some("atom")),
    (2, 4, Some("meta")),
    (4, 7, Some("number")),
    (7, 8, Some("meta")),
    (8, 10, Some("atom")),
    (10, 12, Some("meta")),
    (12, 14, Some("number")),
    (14, 15, Some("meta")),
  ])
  assert_eq(spans("[k: 2]"), [
    (0, 1, Some("meta")),
    (1, 2, Some("atom")),
    (2, 4, Some("meta")),
    (4, 5, None),
    (5, 6, Some("meta")),
  ])
  let tokens = @yaml.tokenize("[a\\,b\nc,d]")
  assert_eq(tokens[0][3].style, None)
  assert_eq(tokens[1][1].style, Some("meta"))
}

///|
test "quoted values, anchor word boundaries and trailing spaces" {
  assert_eq(spans("k: 'a\\'b'"), [
    (0, 1, Some("atom")),
    (1, 3, Some("meta")),
    (3, 7, Some("string")),
    (7, 8, None),
    (8, 9, Some("string")),
  ])
  assert_eq(spans("k: &ref-."), [
    (0, 1, Some("atom")),
    (1, 3, Some("meta")),
    (3, 7, Some("variable-2")),
    (7, 9, Some("number")),
  ])
  assert_eq(spans("k: 1 "), [
    (0, 1, Some("atom")),
    (1, 3, Some("meta")),
    (3, 5, Some("number")),
  ])
  assert_eq(spans("k: 1  ")[2], (3, 4, None))
}

///|
test "literal blocks compare visual columns and preserve state across empty lines" {
  let source = "\tkey: |\r\n\r      😀\nnext: 7\n"
  let four = @yaml.tokenize(source, tab_size=4)
  assert_eq(four[1], [])
  assert_eq(four[2], [{ start: 0, end: 8, style: Some("string"), }])
  assert_eq(four[3][2].style, Some("number"))
  assert_eq(four[4], [])
  let eight = @yaml.tokenize(source)
  assert_eq(eight[2].last(), Some({ start: 6, end: 8, style: None, }))
  assert_eq(@yaml.tokenize(source, tab_size=0), eight)
}

///|
test "markers and list prefixes retain CodeMirror styles" {
  assert_eq(spans("--- #note"), [
    (0, 3, Some("def")),
    (3, 4, None),
    (4, 9, Some("comment")),
  ])
  assert_eq(spans(" \t-  x: *id"), [
    (0, 5, Some("meta")),
    (5, 6, Some("atom")),
    (6, 8, Some("meta")),
    (8, 11, Some("variable-2")),
  ])
}

///|
test "a long plain sequence item keeps its per-scalar token boundaries" {
  let line = "- " + " ".repeat(512) + "a".repeat(32768)
  let tokens = @yaml.State::new().tokenize_line(line)
  assert_eq(tokens.length(), 32769)
  assert_eq(tokens[0], { start: 0, end: 514, style: Some("meta"), })
  assert_eq(
    tokens.last(),
    Some({ start: line.length() - 1, end: line.length(), style: None, }),
  )
}

///|
test "a clipped YAML reader classifies hashes from the visible physical line" {
  fn token(line : String, from : Int32, end : Int32) -> (Int32, String?) {
    let source = @tokenizer.Line::new(line).segment(from, end)
    @yaml.State::new().raw_line_reader(source)(0, 0)
  }
  assert_eq(token("a#tag", 1, 5), (1, None))
  assert_eq(token("😀#tag", 2, 6), (1, None))
  assert_eq(token("😀 #tag hidden", 3, 7), (4, Some("comment")))
  for
    (line, from, end, origin) in [
      ("a#tag", 1, 5, 0),
      ("x --- hidden", 2, 5, 2),
      ("\t𠮷: one #ignored", 1, 8, -1),
      (" a#𠮷x", 3, 6, 1),
    ] {
    let full = @yaml.State::new().raw_line_reader(
      @tokenizer.Line::new(line[:end].to_owned(), start=origin),
    )
    let clipped = @yaml.State::new().raw_line_reader(
      @tokenizer.Line::new(line, start=origin).segment(from, end),
    )
    for (start, pos) in [(0, 0), (0, 1), (-1, -1), (1, 1), (0, 2)] {
      let (next, style) = full(from + start, from + pos)
      assert_eq(clipped(start, pos), (next - from, style))
    }
  }
}

///|
test "key lookahead distinguishes equal-sized views of the same string" {
  let state = @yaml.State::new()
  let text = "wxyz\na: b"
  ignore(state.read_code_unit(text[:4], 0, true, () => 0))
  assert_eq(state.read_code_unit(text[5:], 0, true, () => 0), (1, Some("atom")))
}
