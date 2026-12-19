///|
/// Render each line as its number followed by its spans: a styled span
/// prints as `[style text]`, an unstyled span as its bare text.
fn render(source : String, lines : Array[Array[@tokenizer.Span]]) -> String {
  let texts = @tokenizer.lines(source).to_array()
  let out = StringBuilder()
  for i, spans in lines {
    let text = texts[i]
    out.write_string("\{i + 1}|")
    for span in spans {
      let body = text.clamped_view(start=span.start, end=span.end)
      match span.style {
        Some(style) => out.write_string("[\{style} \{body}]")
        None => out.write_view(body)
      }
    }
    out.write_char('\n')
  }
  out.to_string()
}

///|
/// Tokenize `source` as `language` and compare against
/// `__snapshot__/<language>.txt`.
fn check(it : @test.Test, language : String, source : String) -> Unit raise {
  guard @highlight.tokenize(language, source) is Some(lines) else {
    fail("unknown language \{language}")
  }
  it.write(render(source, lines))
  it.snapshot(filename=snapshot_name(language) + ".txt")
}

///|
fn snapshot_name(language : String) -> String {
  language.replace_all(old="+", new="p")
}
