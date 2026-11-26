// Tornado templates mode (port of mode/tornado/tornado.js).

///|
using @js {type RegExp}

///|
let keywords : RegExp = RegExp::new(
  "^((" +
  [
    "and", "as", "assert", "autoescape", "block", "break", "class", "comment", "context",
    "continue", "datetime", "def", "del", "elif", "else", "end", "escape", "except",
    "exec", "extends", "false", "finally", "for", "from", "global", "if", "import",
    "in", "include", "is", "json_encode", "lambda", "length", "linkify", "load",
    "module", "none", "not", "or", "pass", "print", "put", "raise", "raw", "return",
    "self", "set", "squeeze", "super", "true", "try", "url_escape", "while", "with",
    "without", "xhtml_escape", "yield",
  ].join(")|(") +
  "))\\b",
)

///|
let not_brace_re : RegExp = RegExp::new("[^\\{]")

///|
let tag_open_re : RegExp = RegExp::new("\\{|%|#")

///|
priv struct InnerState {
  /// The closing character of the current tag, if inside one.
  mut in_tag : String?
}

///|
impl @mode.ModeState for InnerState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for InnerState with fn token(self, stream) {
  match self.in_tag {
    None => {
      ignore(stream.eat_while_re(not_brace_re))
      if stream.next() == Some("{") {
        match stream.eat_re(tag_open_re) {
          Some(ch) => {
            self.in_tag = Some(if ch == "{" { "}" } else { ch })
            return Some("tag")
          }
          None => ()
        }
      }
      None
    }
    Some(close) => {
      let ch = stream.next()
      if ch == Some(close) && stream.eat("}") is Some(_) {
        self.in_tag = None
        return Some("tag")
      }
      if stream.matches(keywords) {
        return Some("keyword")
      }
      Some(if close == "#" { "comment" } else { "string" })
    }
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tornado:inner", (_, _) => {
    @mode.Mode::new("tornado:inner", _ => {
      let st : InnerState = { in_tag: None, }
      st
    })
  })
  @mode.define_mode("tornado", (config, _) => {
    @mode.overlay_mode(
      @mode.get_mode(config, @mode.ModeSpec::new("text/html")),
      @mode.get_mode(config, @mode.ModeSpec::new("tornado:inner")),
    )
  })
  @mode.define_mime("text/x-tornado", @mode.ModeSpec::new("tornado"))
}

///|
fn init {
  register()
}
