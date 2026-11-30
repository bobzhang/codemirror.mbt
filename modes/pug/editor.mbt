///|
priv struct Editor {
  model : PugState[&@mode.ModeState]
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  let state = self.model
  let copy : Editor = {
    model: {
      ..state,
      js_state: @mode.copy_state(state.js_state),
      inner_state: if state.inner_mode is Some(_) {
        state.inner_state.map(@mode.copy_state)
      } else {
        None
      },
      attrs_nest: state.attrs_nest.copy(),
      boundary: state.boundary.copy(),
      mixin_call_after: false,
    },
  }
  copy
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let s : Stream[&@mode.ModeState] = {
    text: () => stream.string,
    start: stream.start,
    pos: stream.pos,
    origin: () => stream.line_start,
    indentation: () => stream.indentation(),
    hidden: columns => {
      let start = stream.line_start
      let prefix = stream.string.clamped_view(end=start + columns).to_owned()
      let base = @mode.count_column(prefix, end=start, stream.tab_size)
      @mode.find_column(prefix, base + columns, stream.tab_size)
    },
    child: (child, cursor, origin) => {
      stream.start = cursor.start
      stream.pos = cursor.pos
      let token = match origin {
        None => child.token(stream)
        Some(at) =>
          stream.hide_first_chars(at - stream.line_start, () => {
            child.token(stream)
          })
      }
      cursor.start = stream.start
      cursor.pos = stream.pos
      token
    },
  }
  let token = self.model.token(s)
  stream.pos = s.pos
  stream.start = s.start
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
        model: PugState::new(() => @mode.start_state(js_mode), resolve),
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
