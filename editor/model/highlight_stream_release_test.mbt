///|
test "a finished stream drops its link to the parse context" {
  let (during, stream) = kept_stream_after_query()
  assert_true(during)
  assert_true(stream.line_oracle is None)
}
