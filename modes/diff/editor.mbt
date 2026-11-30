///|
pub fn register() -> Unit {
  @mode.define_mode("diff", (_, _) => {
    @mode.Mode::stateless("diff", stream => {
      let (end, style) = @shared.step_cursor(
        stream.string,
        stream.pos,
        sol=stream.sol(),
      )
      stream.pos = end
      style
    })
  })
  @mode.define_mime("text/x-diff", @mode.ModeSpec::new("diff"))
}

///|
fn init {
  register()
}
