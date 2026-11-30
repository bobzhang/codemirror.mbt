///|
test "legacy and standalone names share the same scanner input and template" {
  let legacy : @lexer.Input = @shared.Input::new("𠮷K", width=_ => 1, lowercase_word=(
    start,
    end,
  ) => "𠮷K"[start:end].to_owned().to_lower())
  let standalone : @shared.Input = legacy
  assert_eq(standalone.line.length(), 3)
  assert_eq((legacy.width)(legacy.line[0]), 1)
  assert_eq((standalone.lowercase_word)(2, 3), "k")
  let template : @lexer.Template[Int32] = @shared.Template::new(1)
  let same : @shared.Template[Int32] = template
  let spans = same.tokenize_line(
    "𠮷K",
    tab_size=4,
    find_open=(text, _) => text.length(),
    find_close=(text, _) => (text.length(), text.length()),
    new_inner=() => 1,
    read_inner=(step, _, pos) => (pos + step, Some(pos.to_string())),
  )
  assert_eq(spans, [
    { start: 0, end: 2, style: Some("0"), },
    { start: 2, end: 3, style: Some("2"), },
  ])
}

///|
#cfg(target="js")
test "an editor reader uses its host token start and advances one UTF-16 unit" {
  let stream = @mode.StringStream::new("aK𠮷")
  stream.start = 1
  stream.pos = 2
  let style = @lexer.editor_token(stream, (input, pos) => {
    let width = (input.width)(input.line[pos])
    let word = (input.lowercase_word)(pos, input.line.length())
    (pos + width, Some(word))
  })
  assert_eq(style, Some("k𠮷"))
  assert_eq(stream.pos, 3)
}
