// Markdown (or another base mode) with an optional YAML front matter (port
// of mode/yaml-frontmatter/yaml-frontmatter.js).

///|
priv enum Section {
  Start
  Frontmatter
  Body
}

///|
priv struct FmState {
  yaml_mode : @mode.Mode
  inner_mode : @mode.Mode
  mut state : Section
  mut yaml : &@mode.ModeState?
  inner : &@mode.ModeState
}

///|
fn FmState::local(self : FmState) -> (@mode.Mode, &@mode.ModeState) {
  match (self.state, self.yaml) {
    (Frontmatter, Some(y)) => (self.yaml_mode, y)
    _ => (self.inner_mode, self.inner)
  }
}

///|
let end_re : @js.RegExp = @js.RegExp::new("(---|\\.\\.\\.)")

///|
impl @mode.ModeState for FmState with fn copy(self) {
  { ..self, yaml: self.yaml.map(y => y.copy()), inner: self.inner.copy(), }
}

///|
impl @mode.ModeState for FmState with fn token(self, stream) {
  let state = self
  match state.state {
    Start =>
      if stream.match_str("---", consume=false) {
        state.state = Frontmatter
        let y = @mode.start_state(state.yaml_mode)
        state.yaml = Some(y)
        y.token(stream)
      } else {
        state.state = Body
        state.inner.token(stream)
      }
    Frontmatter => {
      let end = stream.sol() && stream.matches(end_re, consume=false)
      let style = state.yaml.unwrap().token(stream)
      if end {
        state.state = Body
        state.yaml = None
      }
      style
    }
    Body => state.inner.token(stream)
  }
}

///|
impl @mode.ModeState for FmState with fn inner_mode(self) {
  Some(self.local())
}

///|
impl @mode.ModeState for FmState with fn indent(self, a, b) {
  let (m, s) = self.local()
  if m.has_indent {
    s.indent(a, b)
  } else {
    None
  }
}

///|
impl @mode.ModeState for FmState with fn blank_line(self) {
  let (_, s) = self.local()
  s.blank_line()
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
        state: Start,
        yaml: None,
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
