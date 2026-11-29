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
    let mut failed_from = 0
    let mut failed_end = 0
    @mode.Mode::stateless("rpm-changes", stream => {
      let line = stream.string
      let pos = stream.pos
      if !stream.sol() &&
        pos >= 0 &&
        pos >= failed_from &&
        pos < failed_end &&
        failed_end <= line.length() {
        // Revalidate the current text: multiplexing and edits can replace
        // it, even at the same length. No @ before a nonlocal boundary
        // proves a miss regardless of what else changed in the interval.
        let edge = line.get(failed_end)
        if !(edge is Some(c) &&
          (
            email_local(c) ||
            (c == '@' && line.get(failed_end + 1) is Some(d) && email_domain(d))
          )) &&
          line
          .unsafe_view(start=pos, end=failed_end)
          .to_owned()
          .find_code_unit('@')
          is None {
          stream.pos += 1
          return None
        }
      }
      let (end, style) = changes_token(
        stream.string,
        stream.pos,
        stream.sol(),
        _ => 1,
      )
      // A multiplexed parent may recognize an anchored delimiter, or a
      // logical SOL, at any callback. Preserve the changelog's editor boundary.
      failed_from = pos
      failed_end = if style is None { end } else { pos }
      stream.pos = if style is None {
        advance(stream.string, stream.pos, _ => 1)
      } else {
        end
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
