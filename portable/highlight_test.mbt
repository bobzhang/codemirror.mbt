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

///|
test "language packages with multiple formats select their individual tokenizers" {
  let hxml = "-main Main\n-js app.js"
  assert_eq(@highlight.tokenize("HXML", hxml), Some(@haxe.tokenize_hxml(hxml)))
  let rpm = "-------\nMon Jan  1 12:00:00 UTC 2024 - person@example.org"
  assert_eq(
    @highlight.tokenize("rpm-spec", rpm),
    Some(@rpm.tokenize(rpm, format=Spec)),
  )
  assert_eq(
    @highlight.tokenize("rpm-changes", rpm),
    Some(@rpm.tokenize(rpm, format=Changes)),
  )
  assert_not_eq(
    @highlight.tokenize("rpm-spec", rpm),
    @highlight.tokenize("rpm-changes", rpm),
  )
  let chart = "a => b;"
  assert_eq(
    @highlight.tokenize("xu", chart),
    Some(@mscgen.tokenize(chart, dialect=Xu)),
  )
  assert_eq(
    @highlight.tokenize("msgenny", chart),
    Some(@mscgen.tokenize(chart, dialect=Msgenny)),
  )
  assert_eq(
    @highlight.tokenize("ez80", "lea"),
    Some(@z80.tokenize("lea", ez80=true)),
  )
}
