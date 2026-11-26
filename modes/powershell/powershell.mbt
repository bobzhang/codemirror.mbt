// PowerShell mode (port of mode/powershell/powershell.js).

///|
using @js {type RegExp}

///|
let var_names : RegExp = RegExp::new("[\\w\\-:]")

///|
let quote_re : RegExp = RegExp::new("[\"']")

///|
let paren_brace_re : RegExp = RegExp::new("[({]")

///|
priv enum Tok {
  Base
  DoubleQuoteString
  StringInterpolation
  MultiStringReturn
  HereStringInterpolation
  Comment
  Variable
  VariableWithBraces
  MultiString
}

///|
/// Where to return to after an interpolation: when the bracket nesting
/// is back at the saved level (None: immediately), and the tokenizer.
priv struct Return {
  nesting : Int32?
  tokenize : Tok
}

///|
priv struct PsState {
  return_stack : Array[Return]
  mut bracket_nesting : Int32
  mut tokenize : Tok
  mut start_quote : String
}

///|
fn token_base(stream : @mode.StringStream, state : PsState) -> String? {
  match state.return_stack.last() {
    Some(parent) =>
      if (match parent.nesting {
          Some(n) => state.bracket_nesting == n
          None => true
        }) {
        state.tokenize = parent.tokenize
        ignore(state.return_stack.pop())
        return run(state.tokenize, stream, state)
      }
    None => ()
  }
  if stream.eat_space() {
    return None
  }
  if stream.eat("(") is Some(_) {
    state.bracket_nesting += 1
    return Some("punctuation")
  }
  if stream.eat(")") is Some(_) {
    state.bracket_nesting -= 1
    return Some("punctuation")
  }
  for entry in grammar {
    let (key, re) = entry
    if stream.matches(re) {
      return Some(key)
    }
  }
  let ch = stream.next().unwrap_or("")
  // single-quote string
  if ch == "'" {
    return token_single_quote_string(stream, state)
  }
  if ch == "$" {
    return token_variable(stream, state)
  }
  // double-quote string
  if ch == "\"" {
    return token_double_quote_string(stream, state)
  }
  if ch == "<" && stream.eat("#") is Some(_) {
    state.tokenize = Comment
    return token_comment(stream, state)
  }
  if ch == "#" {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "@" {
    let quote_match = stream.eat_re(quote_re)
    if quote_match is Some(q) && stream.eol() {
      state.tokenize = MultiString
      state.start_quote = q
      return token_multi_string(stream, state)
    } else if stream.eol() {
      return Some("error")
    } else if paren_brace_re.matches(stream.peek().unwrap_or("")) {
      return Some("punctuation")
    } else if var_names.matches(stream.peek().unwrap_or("")) {
      // splatted variable
      return token_variable(stream, state)
    }
  }
  Some("error")
}

///|
fn token_single_quote_string(
  stream : @mode.StringStream,
  state : PsState,
) -> String? {
  while stream.peek() is Some(ch) {
    ignore(stream.next())
    if ch == "'" && stream.eat("'") is None {
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("error")
}

///|
fn token_double_quote_string(
  stream : @mode.StringStream,
  state : PsState,
) -> String? {
  while stream.peek() is Some(ch) {
    if ch == "$" {
      state.tokenize = StringInterpolation
      return Some("string")
    }
    ignore(stream.next())
    if ch == "`" {
      ignore(stream.next())
      continue
    }
    if ch == "\"" && stream.eat("\"") is None {
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("error")
}

///|
fn token_interpolation(
  stream : @mode.StringStream,
  state : PsState,
  parent : Tok,
) -> String? {
  if stream.match_str("$(") {
    state.return_stack.push({
      nesting: Some(state.bracket_nesting),
      tokenize: parent,
    })
    state.tokenize = Base
    state.bracket_nesting += 1
    Some("punctuation")
  } else {
    ignore(stream.next())
    state.return_stack.push({ nesting: None, tokenize: parent, })
    state.tokenize = Variable
    token_variable(stream, state)
  }
}

///|
fn token_comment(stream : @mode.StringStream, state : PsState) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if maybe_end && ch == ">" {
      state.tokenize = Base
      break
    }
    maybe_end = ch == "#"
  }
  Some("comment")
}

///|
fn token_variable(stream : @mode.StringStream, state : PsState) -> String? {
  let ch = stream.peek()
  if stream.eat("{") is Some(_) {
    state.tokenize = VariableWithBraces
    token_variable_with_braces(stream, state)
  } else if ch is Some(c) && var_names.matches(c) {
    ignore(stream.eat_while_re(var_names))
    state.tokenize = Base
    Some("variable-2")
  } else {
    state.tokenize = Base
    Some("error")
  }
}

///|
fn token_variable_with_braces(
  stream : @mode.StringStream,
  state : PsState,
) -> String? {
  while stream.next() is Some(ch) {
    if ch == "}" {
      state.tokenize = Base
      break
    }
  }
  Some("variable-2")
}

///|
fn token_multi_string(stream : @mode.StringStream, state : PsState) -> String? {
  let quote = state.start_quote
  if stream.sol() && stream.matches(RegExp::new(quote + "@")) {
    state.tokenize = Base
  } else if quote == "\"" {
    while !stream.eol() {
      let ch = stream.peek()
      if ch == Some("$") {
        state.tokenize = HereStringInterpolation
        return Some("string")
      }
      ignore(stream.next())
      if ch == Some("`") {
        ignore(stream.next())
      }
    }
  } else {
    stream.skip_to_end()
  }
  Some("string")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : PsState) -> String? {
  match tok {
    Base => token_base(stream, state)
    DoubleQuoteString => token_double_quote_string(stream, state)
    StringInterpolation => token_interpolation(stream, state, DoubleQuoteString)
    MultiStringReturn => {
      state.tokenize = MultiString
      state.start_quote = "\""
      token_multi_string(stream, state)
    }
    HereStringInterpolation =>
      token_interpolation(stream, state, MultiStringReturn)
    Comment => token_comment(stream, state)
    Variable => token_variable(stream, state)
    VariableWithBraces => token_variable_with_braces(stream, state)
    MultiString => token_multi_string(stream, state)
  }
}

///|
impl @mode.ModeState for PsState with fn copy(self) {
  { ..self, return_stack: self.return_stack.copy(), }
}

///|
impl @mode.ModeState for PsState with fn token(self, stream) {
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("powershell", (_, _) => {
    @mode.Mode::new(
      "powershell",
      _ => {
        let st : PsState = {
          return_stack: [],
          bracket_nesting: 0,
          tokenize: Base,
          start_quote: "",
        }
        st
      },
      block_comment_start="<#",
      block_comment_end="#>",
      line_comment="#",
      props={ "fold": Json::string("brace") },
    )
  })
  @mode.define_mime(
    "application/x-powershell",
    @mode.ModeSpec::new("powershell"),
  )
}

///|
fn init {
  register()
}
