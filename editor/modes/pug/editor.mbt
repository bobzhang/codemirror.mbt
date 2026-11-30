///|
priv struct Editor {
  model : @shared.PugState[&@mode.ModeState]
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { model: self.model.copy_for_editor(@mode.copy_state), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (start, end, token) = self.model.read_raw(
    () => stream.string,
    stream.start,
    stream.pos,
    () => stream.line_start,
    () => stream.indentation(),
    columns => {
      let start = stream.line_start
      let prefix = stream.string.clamped_view(end=start + columns).to_owned()
      let base = @mode.count_column(prefix, end=start, stream.tab_size)
      @mode.find_column(prefix, base + columns, stream.tab_size)
    },
    (child, start, pos, origin) => {
      stream.start = start
      stream.pos = pos
      let token = match origin {
        None => child.token(stream)
        Some(at) =>
          stream.hide_first_chars(at - stream.line_start, () => {
            child.token(stream)
          })
      }
      (stream.start, stream.pos, token)
    },
  )
  stream.pos = end
  stream.start = start
  token
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pug", (config, _) => {
    let js_mode = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
    fn resolve(name : String) -> ((Int32) -> &@mode.ModeState)? {
      let mode = @mode.get_mode(config, @mode.ModeSpec::new(name))
      if mode.name == "null" {
        None
      } else {
        Some(base => @mode.start_state(mode, base~))
      }
    }
    @mode.Mode::new("pug", _ => {
      let editor : Editor = {
        model: @shared.PugState::new(() => @mode.start_state(js_mode), resolve),
      }
      editor
    })
  })
  @mode.define_mime("text/x-pug", @mode.ModeSpec::new("pug"))
  @mode.define_mime("text/x-jade", @mode.ModeSpec::new("pug"))
}

///|
fn init {
  register()
}
