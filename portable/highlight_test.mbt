///|
test "unknown name is distinct from a known language on empty input" {
  assert_eq(@highlight.tokenize("unknown-language", ""), None)
  assert_eq(@highlight.tokenize("", "let x = 0"), None)
  assert_eq(@highlight.tokenize("MoonBit", ""), Some([[]]))
}

///|
test "Go projects the original tokens onto UTF-16 spans" {
  let source = "/* 🌍\r\ncontinued */\r变量😀x++\n"
  let expected = @go.tokenize(source).map(tokens => {
    tokens.map(t => @tokenizer.Span::{
      start: t.start,
      end: t.end,
      style: t.style,
    })
  })
  assert_eq(@highlight.tokenize("GO", source), Some(expected))
  assert_eq(expected[2][0].end, 5)
  assert_eq(expected[3], [])
}

///|
test "a language alias selects its dialect and preserves mixed-language state" {
  let source = "type Point = { x: number }"
  let ts = @javascript.tokenize(source, dialect=TypeScript)
  assert_not_eq(ts, @javascript.tokenize(source))
  assert_eq(@highlight.tokenize("TS", source), Some(ts))
  let doc = "---\ntitle: Demo\n---\n# Demo\n"
  assert_eq(
    @highlight.tokenize("yaml-frontmatter", doc),
    Some(@yaml_frontmatter.tokenize(doc)),
  )
}
