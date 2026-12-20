///|
/// The indentation state after each line of `text`.
fn layouts(text : String) -> Array[Layout] {
  let mode = mode()
  let indenter = indenter()
  let config = @syntax.IndentConfig::new(unit=2, tab_size=4)
  let sink = @syntax.TokenSink::new(Abort)
  let mut lexical = mode.initial
  let mut state = (indenter.initial)(config)
  let out = []
  for line in @syntax.lines(text) {
    let after = (mode.tokenize_line)(line, lexical, sink)
    let facts = @syntax.LineFacts::new(line, sink.tokens(), tab_size=4)
    state = (indenter.advance)(state, lexical, facts, after, config)
    sink.clear()
    lexical = after
    out.push(state)
  }
  out
}

///|
test "states rebuilt independently are equal and hash equally" {
  let text =
    #|fn f() {
    #|  let s =
    #|    #|a
    #|  if a &&
    #|    b {
    #|    match x {
    #|      _ => g(1)
  let a = layouts(text)
  let b = layouts(text)
  for i, state in a {
    assert_true(!physical_equal(state, b[i]))
    assert_true(state == b[i])
    assert_eq(Hash::hash(state), Hash::hash(b[i]))
  }
  // Every line but the last changes the state.
  for i in 1..<(a.length() - 1) {
    assert_true(a[i - 1] != a[i], msg="line \{i + 1}")
  }
  assert_true(physical_equal(a[a.length() - 2], a[a.length() - 1]))
}

///|
test "a line that changes nothing returns the same state" {
  let a = layouts(
    (
      #|fn f() {
      #|  g(1, [2], "(\{h(3)}")
      #|  let x = '{'
      #|  // a comment (
      #|
      #|  x.0
    ),
  )
  for i in 1..<a.length() {
    assert_true(physical_equal(a[i], a[0]), msg="line \{i + 1}")
  }
}
