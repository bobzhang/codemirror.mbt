///|
fn word_at_option(spec : @mode.ModeSpec) -> ((String, Int32) -> Bool)? {
  spec
  .get_string("wordCharacters")
  .map(src => {
    let regex = @js.RegExp::new(src)
    (line, pos) => regex.matches(@js.str_char_at(line, pos))
  })
}

///|
fn register_js_helpers() -> Unit {
  @mode.register_helper(
    "wordChars",
    "javascript",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
}
