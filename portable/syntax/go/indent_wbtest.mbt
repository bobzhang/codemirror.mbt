///|
/// The indentation state after each line of `text`.
fn states(text : String) -> Array[@syntax.Frames[Ctx]] {
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = Code
  let mut frames = (indenter().initial)(config)
  let out = []
  for line in @syntax.lines(text) {
    let after = tokenize_line(line, lexical, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens(), tab_size=4)
    frames = (indenter().advance)(frames, lexical, facts, after, config)
    out.push(frames)
    sink.clear()
    lexical = after
  }
  out
}

///|
test "states rebuilt independently are equal and hash alike" {
  let text =
    #|func f() {
    #|	switch x {
    #|	case 1:
    #|		g(a,
  let a = states(text)
  let b = states(text)
  for i, state in a {
    assert_false(physical_equal(state, b[i]))
    assert_eq(state, b[i])
    assert_eq(Hash::hash(state), Hash::hash(b[i]))
  }
  let map = Map::from_array(a.mapi((i, state) => (state, i)))
  for i, state in b {
    assert_eq(map.get(state), Some(i))
  }
  debug_inspect(
    a[2].top(),
    content=(
      #|Some({ kind: Case, base: 4, column: 13, aligned: false })
    ),
  )
}

///|
test "a line that opens and closes nothing keeps its state" {
  let lines = states(
    (
      #|func f() {
      #|	x := y // (
      #|
      #|	/* { */ z
      #|	g(a)[b]
    ),
  )
  for i in 1..<lines.length() {
    assert_true(physical_equal(lines[i], lines[0]), msg="line \{i + 1}")
  }
}

///|
test "openers' columns count tab stops" {
  let lines = states("\tf(a,\t[ x,  \t{ y")
  debug_inspect(
    lines[0].iter().map(frame => (frame.kind, frame.column)).to_array(),
    content=(
      #|[(Brace, 20), (Bracket, 12), (Paren, 5), (Top, 0)]
    ),
  )
}
