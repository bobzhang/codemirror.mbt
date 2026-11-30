///|
let indenter_src : String = "(?:[({[=:]|[-~]>|\\b(?:e(?:lse|xport)|d(?:o|efault)|t(?:ry|hen)|finally|import(?:\\s*all)?|const|var|let|new|catch(?:\\s*(?![\\d\\s])[$\\w\\xAA-\\uFFDC](?:(?!\\s)[$\\w\\xAA-\\uFFDC]|-[A-Za-z])*)?))\\s*$"

///|
let indenter : @js.RegExp = @js.RegExp::new(indenter_src)

///|
priv struct Editor {
  lex : State
  mut indent : Int32
  mut content : String
}

///|
// A getTokenAt result retains lexical state. Temporary class lookahead
// instead belongs to the raw stream and expires when that input is collected.
extern "js" fn class_cache_by_stream(
  make : () -> @shared.TokenReader,
) -> (@mode.StringStream) -> @shared.TokenReader =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let value = entries.get(stream)
  #|    if (!value) entries.set(stream, value = make())
  #|    return value
  #|  }
  #|}

///|
let classes_for : (@mode.StringStream) -> @shared.TokenReader = class_cache_by_stream(
  @shared.TokenReader::new,
)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, lex: self.lex.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let classes = classes_for(stream)
  let (end, k) = classes.read_token(
    self.lex,
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  self.indent = stream.indentation()
  self.content = stream.current()
  Some(k)
}

///|
impl @mode.ModeState for Editor with fn indent(self, _, _) {
  Some(self.indent + (if indenter.matches(self.content) { 2 } else { 0 }))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("livescript", (_, _) => {
    @mode.Mode::new(
      "livescript",
      _ => Editor::{ lex: State::new(), indent: 0, content: "", },
      has_indent=true,
    )
  })
  @mode.define_mime("text/x-livescript", @mode.ModeSpec::new("livescript"))
}

///|
fn init {
  register()
}
