///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.spec_token(stream.string, stream.pos, stream.sol(), _ => {
    1
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rpm-changes", (_, _) => {
    let scan = EmailScan::new(immutable_line=false)
    @mode.Mode::stateless("rpm-changes", stream => {
      let (end, style) = scan.changes_token(
        stream.string,
        stream.pos,
        stream.sol(),
        _ => 1,
      )
      stream.pos = end
      if stream.eol() {
        scan.until = 0
        scan.previous = ""
      }
      style
    })
  })
  @mode.define_mime("text/x-rpm-changes", @mode.ModeSpec::new("rpm-changes"))
  @mode.define_mode("rpm-spec", (_, _) => {
    @mode.Mode::new("rpm-spec", _ => State::new())
  })
  @mode.define_mime("text/x-rpm-spec", @mode.ModeSpec::new("rpm-spec"))
}

///|
fn init {
  register()
}
