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
  make : () -> Classes,
) -> (@mode.StringStream) -> Classes =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let value = entries.get(stream)
  #|    if (!value) entries.set(stream, value = make())
  #|    return value
  #|  }
  #|}

///|
let classes_for : (@mode.StringStream) -> Classes = class_cache_by_stream(
  Classes::new,
)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, lex: { ..self.lex, }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let classes = classes_for(stream)
  if classes.range is Some(r) && !physical_equal(r.line, stream.string) {
    classes.range = None
  }
  let k = if stream.pos != stream.start {
    ""
  } else {
    let raw = stream.pos
    let line = stream.string
    let i = if raw < 0 {
      (line.length() + raw).max(0)
    } else {
      raw.min(line.length())
    }
    let (end, k) = self.lex.read(line, i, None, classes)
    stream.pos = if end > i {
      raw + (end - i)
    } else if raw < line.length() {
      raw + 1
    } else {
      raw
    }
    k
  }
  if classes.range is Some(r) && stream.pos >= r.end {
    classes.range = None
  }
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
