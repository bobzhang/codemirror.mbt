// LiveScript mode (port of mode/livescript/livescript.js).

///|
priv struct Rule {
  token : String
  regex : @js.RegExp
  next : String?
}

///|
let rules : Map[String, Array[Rule]] = {
  let m = Map([])
  for spec in rule_specs {
    let (name, rs) = spec
    m[name] = rs.map(r => {
      token: r.0,
      regex: @js.RegExp::new(r.1),
      next: r.2,
    })
  }
  m
}

///|
let indenter : @js.RegExp = @js.RegExp::new(indenter_src)

///|
let dot_re : @js.RegExp = @js.RegExp::new("\\.", flags="g")

///|
priv struct LsState {
  mut next : String
  mut last_style : String
  mut last_indent : Int32
  mut last_content : String
}

///|
fn token_base(stream : @mode.StringStream, state : LsState) -> String {
  match rules.get(state.next) {
    Some(nr) => {
      for r in nr {
        if stream.matches(r.regex) {
          state.next = r.next.unwrap_or(state.next)
          return r.token
        }
      }
      ignore(stream.next())
      "error"
    }
    None => {
      ignore(stream.next())
      "error"
    }
  }
}

///|
impl @mode.ModeState for LsState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for LsState with fn token(self, stream) {
  let mut style = ""
  while stream.pos == stream.start {
    style = token_base(stream, self)
  }
  self.last_style = style
  self.last_indent = stream.indentation()
  self.last_content = stream.current()
  Some(dot_re.replace(style, " "))
}

///|
impl @mode.ModeState for LsState with fn indent(self, _text_after, _line) {
  let mut indentation = self.last_indent
  if indenter.matches(self.last_content) {
    indentation += 2
  }
  Some(indentation)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("livescript", (_, _) => {
    @mode.Mode::new(
      "livescript",
      _ => {
        let st : LsState = {
          next: "start",
          last_style: "",
          last_indent: 0,
          last_content: "",
        }
        st
      },
      has_indent=true,
    )
  })
  @mode.define_mime("text/x-livescript", @mode.ModeSpec::new("livescript"))
}

///|
fn init {
  register()
}
