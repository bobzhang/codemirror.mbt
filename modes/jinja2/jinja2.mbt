// Jinja2 templates mode (port of mode/jinja2/jinja2.js).

///|
using @js {type RegExp}

///|
let keywords : RegExp = RegExp::new(
  "((" +
  [
    "and", "as", "block", "endblock", "by", "cycle", "debug", "else", "elif", "extends",
    "filter", "endfilter", "firstof", "do", "for", "endfor", "if", "endif", "ifchanged",
    "endifchanged", "ifequal", "endifequal", "ifnotequal", "set", "raw", "endraw",
    "endifnotequal", "in", "include", "load", "not", "now", "or", "parsed", "regroup",
    "reversed", "spaceless", "call", "endcall", "macro", "endmacro", "endspaceless",
    "ssi", "templatetag", "openblock", "closeblock", "openvariable", "closevariable",
    "without", "context", "openbrace", "closebrace", "opencomment", "closecomment",
    "widthratio", "url", "with", "endwith", "get_current_language", "trans", "endtrans",
    "noop", "blocktrans", "endblocktrans", "get_available_languages", "get_current_language_bidi",
    "pluralize", "autoescape", "endautoescape",
  ].join(")|(") +
  "))\\b",
)

///|
let operator : RegExp = RegExp::new("^[+\\-*&%=<>!?|~^]")

///|
let sign : RegExp = RegExp::new("^[:\\[\\(\\{]")

///|
let atom : RegExp = RegExp::new("((true)|(false))\\b")

///|
let number : RegExp = RegExp::new("^(\\d[+\\-\\*\\/])?\\d+(\\.\\d+)?")

///|
let comment_close_re : RegExp = RegExp::new("\\#|}")

///|
let tag_open_re : RegExp = RegExp::new("\\{|%")

///|
priv struct JinjaState {
  mut incomment : Bool
  /// The closing character of the current tag ("true" for line statements).
  mut intag : String?
  mut line_tag : Bool
  mut operator : Bool
  mut sign : Bool
  mut instring : String?
  mut inbraces : Int32
  mut inbrackets : Int32
}

///|
fn skip_comment(stream : @mode.StringStream, state : JinjaState) -> Unit {
  if !stream.skip_to("#}") {
    stream.skip_to_end()
  } else {
    ignore(stream.eat_while_re(comment_close_re))
    state.incomment = false
  }
}

///|
fn token_base(stream : @mode.StringStream, state : JinjaState) -> String? {
  let ch = stream.peek()
  if state.incomment {
    skip_comment(stream, state)
    return Some("comment")
  }
  match state.intag {
    Some(intag) => {
      // After operator
      if state.operator {
        state.operator = false
        if stream.matches(atom) {
          return Some("atom")
        }
        if stream.matches(number) {
          return Some("number")
        }
      }
      // After sign
      if state.sign {
        state.sign = false
        if stream.matches(atom) {
          return Some("atom")
        }
        if stream.matches(number) {
          return Some("number")
        }
      }
      match state.instring {
        Some(q) => {
          if ch == Some(q) {
            state.instring = None
          }
          ignore(stream.next())
          return Some("string")
        }
        None => ()
      }
      if ch == Some("'") || ch == Some("\"") {
        state.instring = ch
        ignore(stream.next())
        return Some("string")
      } else if state.inbraces > 0 && ch == Some(")") {
        ignore(stream.next())
        state.inbraces -= 1
      } else if ch == Some("(") {
        ignore(stream.next())
        state.inbraces += 1
      } else if state.inbrackets > 0 && ch == Some("]") {
        ignore(stream.next())
        state.inbrackets -= 1
      } else if ch == Some("[") {
        ignore(stream.next())
        state.inbrackets += 1
      } else if !state.line_tag &&
        (
          stream.match_str(intag + "}") ||
          (stream.eat("-") is Some(_) && stream.match_str(intag + "}"))
        ) {
        state.intag = None
        return Some("tag")
      } else if stream.matches(operator) {
        state.operator = true
        return Some("operator")
      } else if stream.matches(sign) {
        state.sign = true
      } else {
        if stream.column() == 1 && state.line_tag && stream.matches(keywords) {
          // allow nospace after tag before the keyword
          return Some("keyword")
        }
        if stream.eat(" ") is Some(_) || stream.sol() {
          if stream.matches(keywords) {
            return Some("keyword")
          }
          if stream.matches(atom) {
            return Some("atom")
          }
          if stream.matches(number) {
            return Some("number")
          }
          if stream.sol() {
            ignore(stream.next())
          }
        } else {
          ignore(stream.next())
        }
      }
      return Some("variable")
    }
    None => ()
  }
  if stream.eat("{") is Some(_) {
    if stream.eat("#") is Some(_) {
      state.incomment = true
      skip_comment(stream, state)
      return Some("comment")
    } else {
      match stream.eat_re(tag_open_re) {
        Some(c) => {
          // Cache close tag
          state.intag = Some(if c == "{" { "}" } else { c })
          state.inbraces = 0
          state.inbrackets = 0
          ignore(stream.eat("-"))
          return Some("tag")
        }
        None => ()
      }
    }
  } else if stream.eat("#") is Some(_) {
    // Line statements
    if stream.peek() == Some("#") {
      stream.skip_to_end()
      return Some("comment")
    } else if !stream.eol() {
      state.intag = Some("true")
      state.line_tag = true
      state.inbraces = 0
      state.inbrackets = 0
      return Some("tag")
    }
  }
  ignore(stream.next())
  None
}

///|
impl @mode.ModeState for JinjaState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for JinjaState with fn token(self, stream) {
  let state = self
  let style = token_base(stream, state)
  if stream.eol() &&
    state.line_tag &&
    state.instring is None &&
    state.inbraces == 0 &&
    state.inbrackets == 0 {
    // Close line statement at the EOL
    state.intag = None
    state.line_tag = false
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("jinja2", (_, _) => {
    @mode.Mode::new(
      "jinja2",
      _ => {
        let st : JinjaState = {
          incomment: false,
          intag: None,
          line_tag: false,
          operator: false,
          sign: false,
          instring: None,
          inbraces: 0,
          inbrackets: 0,
        }
        st
      },
      block_comment_start="{#",
      block_comment_end="#}",
      line_comment="##",
    )
  })
  @mode.define_mime("text/jinja2", @mode.ModeSpec::new("jinja2"))
}

///|
fn init {
  register()
}
