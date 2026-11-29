///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [builtin_array, keyword_array] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "idl", hint)
  @mode.define_mode("idl", (_, _) => {
    @mode.Mode::stateless("idl", stream => {
      let (end, style) = read_token(stream.string, stream.pos)
      stream.pos = end
      style
    })
  })
  @mode.define_mime("text/x-idl", @mode.ModeSpec::new("idl"))
}

///|
fn init {
  register()
}
