///|
priv struct Child {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct Editor {
  model : @shared.SlimState[Child]
  mut filter_text : (String, Int32, String)?
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  fn copy(c : Child) -> Child {
    { ..c, state: @mode.copy_state(c.state), }
  }
  Editor::{ filter_text: None, model: self.model.copy_for_editor(copy), }
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  self.model.filter_state().bind(c => c.state.blank_line())
}

///|
/// Handled here, so the highlighter does not call the filter's mode again.
impl @mode.ModeState for Editor with fn blank_line_in(self, stream) {
  Handled(
    self.model.filter_state().bind(c => @mode.blank_line_of(c.state, stream)),
  )
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  self.model.filter_state().map(c => (c.mode, c.state))
}

///|
impl @mode.ModeState for Editor with fn token(self, s) {
  let (end, style) = self.model.read_raw(
    s.string,
    s.start,
    s.pos,
    s.line_start,
    slice=(a, b) => @js.str_slice(s.string, a, b),
    token_column=start => {
      s.start = start
      s.column()
    },
    column_at=p => {
      let prefix = s.string.clamped_view(end=p).to_owned()
      let hidden = @mode.count_column(prefix, end=s.line_start, s.tab_size)
      @mode.count_column(
        prefix,
        end=p,
        s.tab_size,
        start_index=s.line_start,
        start_value=hidden,
      ) -
      hidden
    },
    find_column=(p, goal) => {
      let prefix = s.string.clamped_view(end=p).to_owned()
      let origin = @mode.count_column(prefix, end=s.line_start, s.tab_size)
      @mode.find_column(prefix, origin + goal, s.tab_size)
    },
    child=(c, start, pos, offset) => {
      match offset {
        None => {
          s.start = start
          s.pos = pos
          let t = c.state.token(s)
          (s.start, s.pos, t)
        }
        Some(i) => {
          let text = match self.filter_text {
            Some((outer, cut, text)) if cut == i &&
              outer.length() == s.string.length() &&
              physical_equal(outer, s.string) => text
            _ => {
              let text = @js.str_slice(s.string, i, s.string.length())
              self.filter_text = Some((s.string, i, text))
              text
            }
          }
          let sub = @mode.StringStream::new(text, tab_size=s.tab_size)
          sub.pos = pos - i
          sub.start = start - i
          let t = c.state.token(sub)
          (start, i + sub.pos, t)
        }
      }
    },
  )
  s.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("slim", (config, _) => {
    let modes : Map[String, @mode.Mode] = {
      "html": @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed")),
      "ruby": @mode.get_mode(config, @mode.ModeSpec::new("ruby")),
    }
    fn fresh(name) {
      let mode = match modes.get(name) {
        Some(m) => m
        None => {
          let query = @shared.filter_mode(name).unwrap_or("undefined")
          let m = match @mode.mime_spec(query) {
            Some(spec) => @mode.get_mode(config, spec)
            None =>
              @mode.get_mode(
                config,
                @mode.ModeSpec::new(
                  if @mode.has_mode(query) {
                    query
                  } else {
                    "null"
                  },
                ),
              )
          }
          modes[name] = m
          m
        }
      }
      { mode, state: @mode.start_state(mode), }
    }
    let start = @shared.host_mode(
      fresh,
      c => {
        match c.state.get("tokenize") {
          Array(a) => a.length() == 1
          _ => false
        }
      },
      c => c.state.get("context.prev") is True,
    )
    @mode.Mode::new(
      "slim",
      _ => {
        let editor : Editor = { model: start(), filter_text: None, }
        editor
      },
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/x-slim", @mode.ModeSpec::new("slim"))
  @mode.define_mime("application/x-slim", @mode.ModeSpec::new("slim"))
}

///|
fn init {
  register()
}
