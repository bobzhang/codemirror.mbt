///|
test "the editor package uses the standalone http state" {
  let state : @shared.State = @http.State::new()
  let old : @http.State = state
  assert_eq(
    old.tokenize_line("GET / HTTP/1.1"),
    @shared.tokenize("GET / HTTP/1.1")[0],
  )
}
