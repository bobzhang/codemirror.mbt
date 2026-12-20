///|
/// The indentation state after each line of `text`.
fn states(dialect : Dialect, text : String) -> Array[Contexts] {
  let mode = mode(dialect)
  let indenter = indenter(dialect)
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
    #|namespace demo {
    #|int f(int a,
    #|      int b) {
    #|  switch (a) {
    #|  case 1:
    #|    return b
  let a = states(Cpp, text)
  let b = states(Cpp, text)
  for i, state in a {
    assert_true(!physical_equal(state, b[i]))
    assert_true(state == b[i])
    assert_eq(Hash::hash(state), Hash::hash(b[i]))
  }
  assert_true(a[2] != a[3])
  let seen : Map[Contexts, Int32] = Map::new()
  for i, state in a {
    seen[state] = i
  }
  for i, state in b {
    // Equal states may repeat: each finds the last of its kind.
    assert_true(seen.get(state) is Some(j) && a[j] == a[i])
  }
}

///|
test "a line that changes nothing returns the same state" {
  let a = states(
    C,
    (
      #|void f() {
      #|  g(1);
      #|  g(2);
      #|  // a comment
      #|
      #|  h(x[0]);
    ),
  )
  // `g(2);` pushes and pops a statement and a call, at the same
  // indentation as the line before it.
  assert_true(physical_equal(a[1], a[2]))
  assert_true(physical_equal(a[2], a[3]))
  assert_true(physical_equal(a[3], a[4]))
  assert_true(physical_equal(a[4], a[5]))
}
