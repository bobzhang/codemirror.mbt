// Regression tests for review findings on the rst mode.

///|
fn render_resolved(source : String) -> String {
  let tokenizer = @rst.mode(resolve=name => {
    match name {
      "stylus" => Some(@stylus.mode().tokenizer())
      "rst" => Some(@rst.mode().tokenizer())
      _ => None
    }
  }).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "embedded code reads the next line without the block's indentation" {
  let out = render_resolved(
    (
      #|.. code-block:: stylus
      #|
      #|   body
      #|     color red
      #|     margin 0
      #|
      #|.. code-block:: rst
      #|
      #|   Title
      #|   =====
    ),
  )
  assert_true(out.contains("3|   [tag body]"))
  assert_true(out.contains("4|     [property color]"))
  assert_true(out.contains("5|     [property margin]"))
  assert_true(out.contains("9|   [heading Title]"))
}

///|
test "a math role after the text embeds TeX" {
  let out = render_resolved("See `x^2 + y`:math: here.")
  assert_true(out.contains("[variable x][operator ^][number 2]"))
}
