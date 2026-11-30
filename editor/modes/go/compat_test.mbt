///|
test "legacy Go callers share state, tokens and UTF-16 spans with the language module" {
  let state : @shared.State = @go.State::new()
  let legacy : @go.State = state
  let tokens : Array[@go.Token] = legacy.tokenize_line("/*")
  let text : @shared.Token = tokens[0]
  assert_eq(text.style, Some("comment"))
  assert_eq(state.tokenize_line("*/")[0].style, Some("comment"))
  let source = "package main\r\n变量😀x++\r\n"
  let spans : Array[Array[@tokenizer.Span]] = @go.tokenize_spans(source)
  assert_eq(spans, @shared.tokenize_spans(source))
  assert_eq(
    spans,
    @go.tokenize(source).map(line => {
      line.map(t => { start: t.start, end: t.end, style: t.style, })
    }),
  )
}
