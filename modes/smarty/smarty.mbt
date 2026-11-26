// Smarty templates mode (port of mode/smarty/smarty.js).

///|
using @js {type RegExp}

///|
let key_functions : Array[String] = [
  "debug", "extends", "function", "include", "literal",
]

///|
let operator_chars : RegExp = RegExp::new("[+\\-*&%=<>!?]")

///|
let valid_identifier : RegExp = RegExp::new("[a-zA-Z0-9_]")

///|
let string_char : RegExp = RegExp::new("['\"]")

///|
let space_re : RegExp = RegExp::new("\\s")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
priv struct Conf {
  right : String
  left : String
  version : Int32
  base_mode : @mode.Mode
  /// The last token type (a closure variable of the original).
  last : Ref[String?]
}

///|
priv enum Tok {
  Top
  Smarty
  Attribute(String)
  Block(String, String)
}

///|
priv struct SmartyState {
  conf : Conf
  base : &@mode.ModeState
  mut tokenize : Tok
  mut last : String?
  mut depth : Int32
}

///|
fn cont(state : SmartyState, style : String?, last_type : String?) -> String? {
  state.conf.last.val = last_type
  style
}

///|
fn does_not_count(
  conf : Conf,
  stream : @mode.StringStream,
  pos : Int32,
) -> Bool {
  conf.version == 3 &&
  conf.left == "{" &&
  (
    pos == stream.string.length() ||
    space_re.matches(@js.str_char_at(stream.string, pos))
  )
}

///|
fn token_top(stream : @mode.StringStream, state : SmartyState) -> String? {
  let conf = state.conf
  let string = stream.string
  let mut scan = stream.pos
  let mut next_match = -1
  while true {
    next_match = @js.str_index_of(string, conf.left, scan)
    scan = next_match + conf.left.length()
    if next_match == -1 ||
      !does_not_count(conf, stream, next_match + conf.left.length()) {
      break
    }
  }
  if next_match == stream.pos {
    ignore(stream.match_str(conf.left))
    if stream.eat("*") is Some(_) {
      let t = Block("comment", "*" + conf.right)
      state.tokenize = t
      return run(t, stream, state)
    } else {
      state.depth += 1
      state.tokenize = Smarty
      conf.last.val = Some("startTag")
      return Some("tag")
    }
  }
  if next_match > -1 {
    stream.string = @js.str_slice(string, 0, next_match)
  }
  let token = state.base.token(stream)
  if next_match > -1 {
    stream.string = string
  }
  token
}

///|
fn token_smarty(stream : @mode.StringStream, state : SmartyState) -> String? {
  let conf = state.conf
  if stream.match_str(conf.right) {
    if conf.version == 3 {
      state.depth -= 1
      if state.depth <= 0 {
        state.tokenize = Top
      }
    } else {
      state.tokenize = Top
    }
    return cont(state, Some("tag"), None)
  }
  if stream.match_str(conf.left) {
    state.depth += 1
    return cont(state, Some("tag"), Some("startTag"))
  }
  let ch = stream.next().unwrap_or("")
  if ch == "$" {
    ignore(stream.eat_while_re(valid_identifier))
    cont(state, Some("variable-2"), Some("variable"))
  } else if ch == "|" {
    cont(state, Some("operator"), Some("pipe"))
  } else if ch == "." {
    cont(state, Some("operator"), Some("property"))
  } else if string_char.matches(ch) {
    state.tokenize = Attribute(ch)
    cont(state, Some("string"), Some("string"))
  } else if operator_chars.matches(ch) {
    ignore(stream.eat_while_re(operator_chars))
    cont(state, Some("operator"), Some("operator"))
  } else if ch == "[" || ch == "]" {
    cont(state, Some("bracket"), Some("bracket"))
  } else if ch == "(" || ch == ")" {
    cont(state, Some("bracket"), Some("operator"))
  } else if digit_re.matches(ch) {
    ignore(stream.eat_while_re(digit_re))
    cont(state, Some("number"), Some("number"))
  } else {
    if state.last == Some("variable") {
      if ch == "@" {
        ignore(stream.eat_while_re(valid_identifier))
        return cont(state, Some("property"), Some("property"))
      } else if ch == "|" {
        ignore(stream.eat_while_re(valid_identifier))
        return cont(state, Some("qualifier"), Some("modifier"))
      }
    } else if state.last == Some("pipe") {
      ignore(stream.eat_while_re(valid_identifier))
      return cont(state, Some("qualifier"), Some("modifier"))
    } else if state.last == Some("whitespace") {
      ignore(stream.eat_while_re(valid_identifier))
      return cont(state, Some("attribute"), Some("modifier"))
    }
    if state.last == Some("property") {
      ignore(stream.eat_while_re(valid_identifier))
      return cont(state, Some("property"), None)
    } else if space_re.matches(ch) {
      conf.last.val = Some("whitespace")
      return None
    }
    let mut str = if ch != "/" { ch } else { "" }
    while stream.eat_re(valid_identifier) is Some(c) {
      str += c
    }
    if key_functions.contains(str) {
      return cont(state, Some("keyword"), Some("keyword"))
    }
    if space_re.matches(ch) {
      return None
    }
    cont(state, Some("tag"), Some("tag"))
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : SmartyState) -> String? {
  match tok {
    Top => token_top(stream, state)
    Smarty => token_smarty(stream, state)
    Attribute(quote) => {
      let mut prev_char = None
      while !stream.eol() {
        let curr_char = stream.peek()
        if stream.next() == Some(quote) && prev_char != Some("\\") {
          state.tokenize = Smarty
          break
        }
        prev_char = curr_char
      }
      Some("string")
    }
    Block(style, terminator) => {
      while !stream.eol() {
        if stream.match_str(terminator) {
          state.tokenize = Top
          break
        }
        ignore(stream.next())
      }
      Some(style)
    }
  }
}

///|
impl @mode.ModeState for SmartyState with fn copy(self) {
  { ..self, base: self.base.copy(), }
}

///|
impl @mode.ModeState for SmartyState with fn token(self, stream) {
  let style = run(self.tokenize, stream, self)
  self.last = self.conf.last.val
  style
}

///|
impl @mode.ModeState for SmartyState with fn inner_mode(self) {
  if self.tokenize is Top {
    Some((self.conf.base_mode, self.base))
  } else {
    None
  }
}

///|
impl @mode.ModeState for SmartyState with fn indent(self, text, line) {
  if self.tokenize is Top && self.conf.base_mode.has_indent {
    self.base.indent(text, line)
  } else {
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("smarty", (config, spec) => {
    let right = spec.get_string("rightDelimiter").unwrap_or("}")
    let left = spec.get_string("leftDelimiter").unwrap_or("{")
    let version = match spec.get_int("version") {
      Some(v) if v != 0 => v
      _ => 2
    }
    let base_mode = @mode.get_mode(
      config,
      match spec.get("baseMode") {
        Some(Null) | None => @mode.ModeSpec::new("null")
        Some(j) => @mode.ModeSpec::from_json(j)
      },
    )
    let conf : Conf = { right, left, version, base_mode, last: { val: None, }, }
    @mode.Mode::new(
      "smarty",
      _ => {
        let st : SmartyState = {
          conf,
          base: @mode.start_state(base_mode),
          tokenize: Top,
          last: None,
          depth: 0,
        }
        st
      },
      has_inner_mode=true,
      has_indent=true,
      block_comment_start=left + "*",
      block_comment_end="*" + right,
    )
  })
  @mode.define_mime("text/x-smarty", @mode.ModeSpec::new("smarty"))
}

///|
fn init {
  register()
}
