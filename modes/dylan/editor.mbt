///|
// The editor can retain the lexical state returned by a partial getTokenAt.
// Key transient lookahead by the actual input stream so it expires with that scan.
extern "js" fn memoize_stream(
  make : () -> SymbolCache,
) -> (@mode.StringStream) -> SymbolCache =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let entry = entries.get(stream)
  #|    if (!entry) entries.set(stream, entry = make())
  #|    return entry
  #|  }
  #|}

///|
let symbols_for_stream : (@mode.StringStream) -> SymbolCache = memoize_stream(
  SymbolCache::new,
)

///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let symbols = symbols_for_stream(stream)
  if stream.eat_space() {
    symbols.run = None
    return None
  }
  let (end, k) = self.read(
    stream.string,
    stream.pos,
    stream.start,
    symbols,
    false,
  )
  // Early keywords can span a whole sequence before the next lookahead
  // request. Only that next consumer needs to validate the cached suffix.
  if symbols.run is Some(run) &&
    (
      end >= run.end ||
      end < run.start ||
      stream.string.length() != run.line.length()
    ) {
    symbols.run = None
  }
  stream.pos = end
  k
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dylan", (_, _) => {
    @mode.Mode::new(
      "dylan",
      _ => State::new(),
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
