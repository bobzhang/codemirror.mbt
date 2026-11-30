// Literate Haskell mode (port of mode/haskell-literate/haskell-literate.js).

///|
priv struct LhsState {
  base_mode : @mode.Mode
  mut in_code : Bool
  /// Shared between copies, as the original copies states shallowly.
  base_state : &@mode.ModeState
}

///|
impl @mode.ModeState for LhsState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for LhsState with fn token(self, stream) {
  if stream.sol() {
    self.in_code = @shared.begins_code(stream.string, stream.pos)
    if self.in_code {
      stream.pos += 1
      return Some("meta")
    }
  }
  if self.in_code {
    self.base_state.token(stream)
  } else {
    stream.skip_to_end()
    Some("comment")
  }
}

///|
impl @mode.ModeState for LhsState with fn inner_mode(self) {
  if self.in_code {
    Some((self.base_mode, self.base_state))
  } else {
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("haskell-literate", (config, spec) => {
    let base_mode = @mode.get_mode(
      config,
      match spec.get("base") {
        Some(Null) | None => @mode.ModeSpec::new("haskell")
        Some(b) => @mode.ModeSpec::from_json(b)
      },
    )
    @mode.Mode::new(
      "haskell-literate",
      _ => {
        let st : LhsState = {
          base_mode,
          in_code: false,
          base_state: @mode.start_state(base_mode),
        }
        st
      },
      has_inner_mode=true,
    )
  })
  @mode.define_mime(
    "text/x-literate-haskell",
    @mode.ModeSpec::new("haskell-literate"),
  )
}

///|
fn init {
  register()
}
