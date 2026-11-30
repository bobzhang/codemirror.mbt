///|
priv struct EditorLocal {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct Editor {
  core : Base[EditorLocal]
}

///|
// Lookahead expires with the input stream. Copied lexer states never retain
// a line from a partial getTokenAt() request.
extern "js" fn stream_names(
  make : () -> Names,
) -> (@mode.StringStream) -> Names =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let names = entries.get(stream)
  #|    if (!names) entries.set(stream, names = make())
  #|    return names
  #|  }
  #|}

///|
let names_for : (@mode.StringStream) -> Names = stream_names(() => {
  Names::new(false)
})

///|
fn editor_cursor(stream : @mode.StringStream) -> Cursor {
  {
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
    origin: stream.line_start,
    names: names_for(stream),
  }
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  let copy_inner = (inner : EditorLocal) => {
    ..inner,
    state: inner.state.copy(),
  }
  let core = self.core
  // CodeMirror copies context and active modes, then clears its pending flags.
  {
    core: {
      ..core,
      ctx: { ..core.ctx, inner: core.ctx.inner.map(copy_inner), },
      tmp: core.tmp.map(copy_inner),
      tmp_stex: false,
      tmp_py: false,
    },
  }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let cursor = editor_cursor(stream)
  let style = self.core.read(cursor, (inner, input) => {
    stream.pos = input.pos
    let style = inner.state.token(stream)
    input.pos = stream.pos
    style
  })
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  match (self.core.tmp, self.core.ctx.inner) {
    (Some(t), _) => Some((t.mode, t.state))
    (None, Some(i)) => Some((i.mode, i.state))
    _ => None
  }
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
        let cursor = editor_cursor(stream)
        let style = overlay_token(cursor)
        stream.pos = cursor.pos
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
        core: Base::new(lang => {
          let mode = if lang is Python { python } else { stex }
          { mode, state: @mode.start_state(mode), }
        }),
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
