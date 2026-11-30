///|
test "a host can resume inside a token and preserve its UTF-16 start" {
  let source = "😀case"
  let state = @go.State::new()
  let read = start => {
    state.read_token(source, start, 2, sol=false, indentation=() => 0, column=() => {
      0
    })
  }
  assert_eq(read(1), (6, Some("variable")))
  assert_eq(read(2), (6, Some("keyword")))
  assert_eq(read(-4), (6, Some("keyword")))
}

///|
test "Go requests only the layout values used by the current transition" {
  let state = @go.State::new()
  let mut indent_queries = 0
  let mut column_queries = 0
  let read = (pos : Int32) => {
    state.read_token(
      "    f(arg",
      pos,
      pos,
      sol=pos == 4,
      indentation=() => {
        indent_queries += 1
        2
      },
      column=() => {
        column_queries += 1
        9
      },
    )
  }
  assert_eq(read(4), (5, Some("variable")))
  assert_eq((indent_queries, column_queries), (1, 0))
  assert_eq(read(5), (6, None))
  assert_eq(read(6), (9, Some("variable")))
  assert_eq((indent_queries, column_queries), (1, 1))
  assert_eq(state.indent("next"), Some(10))
}
