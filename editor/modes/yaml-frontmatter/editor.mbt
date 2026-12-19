///|
priv struct FmState {
  yaml_mode : @mode.Mode
  inner_mode : @mode.Mode
  routing : @shared.Routing[&@mode.ModeState]
  inner : &@mode.ModeState
}

///|
fn FmState::active_child(self : FmState) -> (@mode.Mode, &@mode.ModeState) {
  match self.routing.active_yaml() {
    Some(y) => (self.yaml_mode, y)
    _ => (self.inner_mode, self.inner)
  }
}

///|
impl @mode.ModeState for FmState with fn copy(self) {
  {
    ..self,
    routing: self.routing.copy(y => y.copy()),
    inner: self.inner.copy(),
  }
}

///|
impl @mode.ModeState for FmState with fn token(self, stream) {
  self.routing.read(
    stream.string,
    stream.pos,
    stream.sol(),
    () => @mode.start_state(self.yaml_mode),
    yaml => yaml.token(stream),
    () => self.inner.token(stream),
  )
}

///|
impl @mode.ModeState for FmState with fn inner_mode(self) {
  Some(self.active_child())
}

///|
impl @mode.ModeState for FmState with fn indent(self, a, b) {
  let (m, s) = self.active_child()
  if m.has_indent {
    s.indent(a, b)
  } else {
    None
  }
}

///|
impl @mode.ModeState for FmState with fn blank_line(self) {
  let (_, s) = self.active_child()
  s.blank_line()
}

///|
/// Handled here, so the highlighter does not call the child again.
impl @mode.ModeState for FmState with fn blank_line_in(self, stream) {
  let (_, s) = self.active_child()
  Handled(@mode.blank_line_of(s, stream))
}

///|
pub fn yaml_frontmatter_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let yaml_mode = @mode.get_mode(config, @mode.ModeSpec::new("yaml"))
  let inner_mode = @mode.get_mode(
    config,
    match spec.get("base") {
      Some(Null) | None => @mode.ModeSpec::new("gfm")
      Some(b) => @mode.ModeSpec::from_json(b)
    },
  )
  @mode.Mode::new(
    "yaml-frontmatter",
    _ => {
      let st : FmState = {
        yaml_mode,
        inner_mode,
        routing: @shared.Routing::new(),
        inner: @mode.start_state(inner_mode),
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yaml-frontmatter", yaml_frontmatter_mode)
}

///|
fn init {
  register()
}
