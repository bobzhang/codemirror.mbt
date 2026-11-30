///|
test "invalid TTCN MIME definitions can be rejected without aborting" {
  let classes = [("keywords", "keyword")]
  for text in ["{", "[]", "null"] {
    assert_true(@ttcn.Config::from_mime(classes, text) is None)
  }
  let vocabulary = @ttcn.Config::from_mime(
    classes, "{\"keywords\":{\"testcase\":true}}",
  ).unwrap()
  assert_eq(vocabulary.word_style("testcase", 0, 8), "keyword")
}
