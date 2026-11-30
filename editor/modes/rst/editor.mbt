///|
priv struct EditorLocal {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct Editor {
  core : @shared.Base[EditorLocal]
}

///|
// Lookahead expires with the input stream. Copied lexer states never retain
// a line from a partial getTokenAt() request.
extern "js" fn stream_names(
  make : () -> @shared.Names,
) -> (@mode.StringStream) -> @shared.Names =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let names = entries.get(stream)
  #|    if (!names) entries.set(stream, names = make())
  #|    return names
  #|  }
  #|}

///|
let names_for : (@mode.StringStream) -> @shared.Names = stream_names(() => {
  @shared.Names::new()
})

///|
impl @mode.ModeState for Editor with fn copy(self) {
  {
    core: self.core.copy_for_editor(inner => {
      ..inner,
      state: inner.state.copy(),
    }),
  }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.core.read_token(
    stream.string,
    stream.start,
    stream.pos,
    stream.line_start,
    names_for(stream),
    (inner, pos) => {
      stream.pos = pos
      let style = inner.state.token(stream)
      (stream.pos, style)
    },
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  self.core.active_inner().map(inner => (inner.mode, inner.state))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rst", (config, spec) => {
    let backdrop = match spec.get("backdrop") {
      Some(String(b)) if b != "" => @mode.ModeSpec::new(b)
      Some(Object(_) as j) => @mode.ModeSpec::from_json(j)
      _ => @mode.ModeSpec::new("rst-base")
    }
    @mode.overlay_mode(
      @mode.get_mode(config, backdrop),
      @mode.Mode::stateless("rst-overlay", stream => {
        let (end, style) = names_for(stream).read_overlay(
          stream.string,
          stream.start,
          stream.pos,
          stream.line_start,
        )
        stream.pos = end
        style
      }),
      combine=true,
    )
  })
  @mode.define_mode("rst-base", (config, _) => {
    let python = @mode.get_mode(config, @mode.ModeSpec::new("python"))
    let stex = @mode.get_mode(config, @mode.ModeSpec::new("stex"))
    @mode.Mode::new(
      "rst-base",
      _ => Editor::{
        core: @shared.Base::with_modes(
          () => { mode: python, state: @mode.start_state(python), },
          () => { mode: stex, state: @mode.start_state(stex), },
        ),
      },
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/x-rst", @mode.ModeSpec::new("rst"))
}

///|
fn init {
  register()
}
