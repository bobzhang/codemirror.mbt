///|
test "the standalone and editor packages share the clojure tokenizer" {
  let state : @shared.State = @clojure.State::new()
  let legacy : @clojure.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
