///|
test "both module paths use the same handlebars state" {
  let state : @shared.State = @handlebars.State::new()
  let legacy : @handlebars.State = state
  let line = "{{#if ok}}{{name}}{{/if}}"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
