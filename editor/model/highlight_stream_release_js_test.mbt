///|
test "on JavaScript a finished stream keeps its lookahead" {
  let (during, stream) = kept_stream_after_query()
  assert_true(during)
  assert_eq(stream.look_ahead(1), Some("def"))
}
