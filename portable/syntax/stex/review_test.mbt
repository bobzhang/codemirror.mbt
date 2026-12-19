// Regression tests for review findings on the stex mode.

///|
fn render_with(
  source : String,
  resolve : (String) -> @syntax.Tokenizer?,
) -> String {
  let tokenizer = @stex.mode(resolve~).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "an embedded language may read the line after it" {
  // Stylus reads one line ahead; stex must declare that much lookahead.
  let resolve = name => {
    if name == "stylus" {
      Some(@stylus.mode().tokenizer())
    } else {
      None
    }
  }
  let out = render_with(
    (
      #|\begin{minted}{stylus}
      #|body
      #|  color red
      #|\end{minted}
    ),
    resolve,
  )
  assert_true(out.contains("2|[tag body]"))
  assert_true(out.contains("3|  [property color]"))
}

///|
test "verbatim takes no options" {
  let out = render_with(
    (
      #|\begin{verbatim}[language=stylus]
      #|body
      #|\end{verbatim}
    ),
    name => {
      if name == "stylus" {
        Some(@stylus.mode().tokenizer())
      } else {
        None
      }
    },
  )
  assert_true(out.contains("[string [language=stylus]]"))
  assert_true(out.contains("2|[string body]"))
}
