// Julia mode (port of mode/julia/julia.js).

///|
using @js {type RegExp}

///|
let keywords_list : Array[String] = [
  "if", "else", "elseif", "while", "for", "begin", "let", "end", "do", "try", "catch",
  "finally", "return", "break", "continue", "global", "local", "const", "export",
  "import", "importall", "using", "function", "where", "macro", "module", "baremodule",
  "struct", "type", "mutable", "immutable", "quote", "typealias", "abstract", "primitive",
  "bitstype",
]

///|
let builtins_list : Array[String] = ["true", "false", "nothing", "NaN", "Inf"]

///|
fn re_at(i : Int32) -> RegExp {
  inline_res[i]
}

///|
let indent_res : Array[RegExp] = [
  RegExp::new("^end\\b"),
  RegExp::new("^else"),
  RegExp::new("^catch\\b"),
  RegExp::new("^elseif\\b"),
  RegExp::new("^finally"),
]

///|
priv enum Tok {
  Base
  Annotation
  Comment
  Char
  Str(String)
}

///|
priv struct JuliaState {
  indent_unit : Int32
  mut tokenize : Tok
  scopes : Array[String]
  mut last_token : String?
  mut leaving_expr : Bool
  mut is_definition : Bool
  mut nested_arrays : Int32
  mut nested_comments : Int32
  mut nested_generators : Int32
  mut nested_parameters : Int32
}

///|
fn hex_value(s : String) -> Int32 {
  let mut v = 0
  for c in s {
    let d = if c >= '0' && c <= '9' {
      c.to_int() - '0'.to_int()
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 'a'.to_int() + 10
    } else {
      c.to_int() - 'A'.to_int() + 10
    }
    v = v * 16 + d
  }
  v
}

///|
fn token_base(stream : @mode.StringStream, state : JuliaState) -> String? {
  // Handle multiline comments
  if stream.match_str("#=", consume=false) {
    state.tokenize = Comment
    return run(Comment, stream, state)
  }
  // Handle scope changes
  let mut leaving_expr = state.leaving_expr
  if stream.sol() {
    leaving_expr = false
  }
  state.leaving_expr = false
  if leaving_expr {
    if stream.matches(re_at(0)) {
      return Some("operator")
    }
  }
  if stream.matches(re_at(1)) {
    return Some("error")
  } else if stream.matches(re_at(2)) {
    return Some("operator")
  }
  if stream.eat_space() {
    return None
  }
  let ch = stream.peek()
  // Handle single line comments
  if ch == Some("#") {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == Some("[") {
    state.scopes.push("[")
    state.nested_arrays += 1
  }
  if ch == Some("(") {
    state.scopes.push("(")
    state.nested_generators += 1
  }
  if state.nested_arrays > 0 && ch == Some("]") {
    while state.scopes.length() > 0 && state.scopes.last() != Some("[") {
      ignore(state.scopes.pop())
    }
    ignore(state.scopes.pop())
    state.nested_arrays -= 1
    state.leaving_expr = true
  }
  if state.nested_generators > 0 && ch == Some(")") {
    while state.scopes.length() > 0 && state.scopes.last() != Some("(") {
      ignore(state.scopes.pop())
    }
    ignore(state.scopes.pop())
    state.nested_generators -= 1
    state.leaving_expr = true
  }
  if state.nested_arrays > 0 {
    if state.last_token == Some("end") && stream.match_str(":") {
      return Some("operator")
    }
    if stream.match_str("end") {
      return Some("number")
    }
  }
  match stream.match_re(openers_re, consume=false) {
    Some(m) => state.scopes.push(m.text())
    None => ()
  }
  if stream.matches(closers_re, consume=false) {
    ignore(state.scopes.pop())
  }
  // Handle type annotations
  if stream.matches(re_at(3)) {
    state.tokenize = Annotation
    return run(Annotation, stream, state)
  }
  // Handle symbols
  if !leaving_expr &&
    (stream.matches(symbol_re) || stream.matches(symbol_operators_re)) {
    return Some("builtin")
  }
  // Handle operators and Delimiters
  if stream.matches(operators_re) {
    return Some("operator")
  }
  // Handle Number Literals
  if stream.matches(re_at(5), consume=false) {
    let mut number_literal = false
    for i in 7..<=12 {
      if stream.matches(re_at(i)) {
        number_literal = true
      }
    }
    if number_literal {
      // Integer literals may be "long"
      ignore(stream.match_re(re_at(6)))
      state.leaving_expr = true
      return Some("number")
    }
  }
  // Handle Chars
  if stream.match_str("'") {
    state.tokenize = Char
    return run(Char, stream, state)
  }
  // Handle Strings
  if stream.matches(string_prefixes_re) {
    let cur = stream.current()
    let len = cur.length()
    let delimiter = if len >= 3 && @js.str_slice(cur, len - 3, len) == "\"\"\"" {
      "\"\"\""
    } else if len >= 1 && @js.str_slice(cur, len - 1, len) == "\"" {
      "\""
    } else {
      cur
    }
    state.tokenize = Str(delimiter)
    return run(state.tokenize, stream, state)
  }
  if stream.matches(macro_re) || stream.matches(macro_operators_re) {
    return Some("meta")
  }
  if stream.matches(delimiters_re) {
    return None
  }
  if stream.matches(keywords_re) {
    return Some("keyword")
  }
  if stream.matches(builtins_re) {
    return Some("builtin")
  }
  let is_definition = state.is_definition ||
    state.last_token == Some("function") ||
    state.last_token == Some("macro") ||
    state.last_token == Some("type") ||
    state.last_token == Some("struct") ||
    state.last_token == Some("immutable")
  if stream.matches(identifiers_re) {
    if is_definition {
      if stream.peek() == Some(".") {
        state.is_definition = true
        return Some("variable")
      }
      state.is_definition = false
      return Some("def")
    }
    state.leaving_expr = true
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  Some("error")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : JuliaState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Annotation => {
      ignore(stream.match_re(re_at(13)))
      if stream.match_str("{") {
        state.nested_parameters += 1
      } else if stream.match_str("}") && state.nested_parameters > 0 {
        state.nested_parameters -= 1
      }
      if state.nested_parameters > 0 {
        if !stream.matches(re_at(14)) {
          ignore(stream.next())
        }
      } else if state.nested_parameters == 0 {
        state.tokenize = Base
      }
      Some("builtin")
    }
    Comment => {
      if stream.match_str("#=") {
        state.nested_comments += 1
      }
      if !stream.matches(re_at(15)) {
        stream.skip_to_end()
      }
      if stream.match_str("=#") {
        state.nested_comments -= 1
        if state.nested_comments == 0 {
          state.tokenize = Base
        }
      }
      Some("comment")
    }
    Char => {
      let mut is_char = false
      if stream.matches(chars_re) {
        is_char = true
      } else {
        match stream.match_re(re_at(16)) {
          Some(m) => {
            let value = hex_value(m.group(1).unwrap_or(""))
            if value <= 55295 || value >= 57344 {
              is_char = true
              ignore(stream.next())
            }
          }
          None =>
            match stream.match_re(re_at(17)) {
              Some(m) => {
                let value = hex_value(m.group(1).unwrap_or(""))
                if value <= 1114111 {
                  is_char = true
                  ignore(stream.next())
                }
              }
              None => ()
            }
        }
      }
      if is_char {
        state.leaving_expr = true
        state.tokenize = Base
        return Some("string")
      }
      if !stream.matches(re_at(18)) {
        stream.skip_to_end()
      }
      if stream.match_str("'") {
        state.tokenize = Base
      }
      Some("error")
    }
    Str(delimiter) => {
      if stream.eat("\\") is Some(_) {
        ignore(stream.next())
      } else if stream.match_str(delimiter) {
        state.tokenize = Base
        state.leaving_expr = true
        return Some("string")
      } else {
        ignore(stream.eat_re(re_at(19)))
      }
      ignore(stream.eat_while_re(re_at(20)))
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for JuliaState with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for JuliaState with fn token(self, stream) {
  let style = run(self.tokenize, stream, self)
  let current = stream.current()
  match style {
    Some(s) if s != "" && current != "" => self.last_token = Some(current)
    _ => ()
  }
  style
}

///|
impl @mode.ModeState for JuliaState with fn indent(self, text_after, _line) {
  let delta = if text_after == "]" ||
    text_after == ")" ||
    indent_res.iter().any(r => r.matches(text_after)) {
    -1
  } else {
    0
  }
  Some((self.scopes.length() + delta) * self.indent_unit)
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [keywords_list, builtins_list] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "julia", hint)
  @mode.define_mode("julia", (config, _) => {
    @mode.Mode::new(
      "julia",
      _ => {
        let st : JuliaState = {
          indent_unit: config.indent_unit,
          tokenize: Base,
          scopes: [],
          last_token: None,
          leaving_expr: false,
          is_definition: false,
          nested_arrays: 0,
          nested_comments: 0,
          nested_generators: 0,
          nested_parameters: 0,
        }
        st
      },
      has_indent=true,
      electric_input=RegExp::new("\\b(end|else|catch|finally)\\b"),
      block_comment_start="#=",
      block_comment_end="=#",
      line_comment="#",
      props={
        "closeBrackets": Json::string("()[]{}\"\""),
        "fold": Json::string("indent"),
      },
    )
  })
  @mode.define_mime("text/x-julia", @mode.ModeSpec::new("julia"))
}

///|
fn init {
  register()
}
