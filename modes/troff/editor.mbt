///|
pub fn register() -> Unit {
  @mode.define_mode("troff", (_, _) => {
    @mode.Mode::stateless("troff", stream => {
      let (end, style) = read_token(stream.string, stream.pos, stream.sol(), _ => {
        1
      })
      stream.pos = end
      style
    })
  })
  for mime in ["text/troff", "text/x-troff", "application/x-troff"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("troff"))
  }
}

///|
fn init {
  register()
}
