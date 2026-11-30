///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "protobuf", hint)
  @mode.define_mode("protobuf", (_, _) => {
    let m = @mode.Mode::stateless("protobuf", stream => {
      let (end, style) = @shared.read_code_unit(stream.string, stream.pos)
      stream.pos = end
      style
    })
    m.props["fold"] = Json::string("brace")
    m
  })
  @mode.define_mime("text/x-protobuf", @mode.ModeSpec::new("protobuf"))
}

///|
fn init {
  register()
}
