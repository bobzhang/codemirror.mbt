///|
priv struct Editor {
  state : State
}

///|
// The editor can retain the lexical state returned by a partial getTokenAt.
// Key transient lookahead by the actual input stream so it expires with that scan.
extern "js" fn memoize_stream(
  make : () -> @shared.TokenReader,
) -> (@mode.StringStream) -> @shared.TokenReader =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let entry = entries.get(stream)
  #|    if (!entry) entries.set(stream, entry = make())
  #|    return entry
  #|  }
  #|}

///|
let symbols_for_stream : (@mode.StringStream) -> @shared.TokenReader = memoize_stream(
  @shared.TokenReader::new,
)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let symbols = symbols_for_stream(stream)
  let space = stream.eat_space()
  let (end, k) = symbols.read_token(
    self.state,
    stream.string,
    stream.pos,
    stream.start,
    whitespace=space,
  )
  stream.pos = end
  k
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dylan", (_, _) => {
    @mode.Mode::new(
      "dylan",
      _ => Editor::{ state: State::new(), },
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-dylan", @mode.ModeSpec::new("dylan"))
}

///|
fn init {
  register()
}
