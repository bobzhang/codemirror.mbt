// Smalltalk mode (port of mode/smalltalk/smalltalk.js).

///|
using @js {type RegExp}

///|
let special_chars : RegExp = RegExp::new("[+\\-\\/\\\\*~<>=@%|&?!.,:;^]")

///|
let keywords : RegExp = RegExp::new("true|false|nil|self|super|thisContext")

///|
priv enum Next {
  Main
  Comment
  Str
  Symbol
  Temporaries
}

///|
priv struct Ctx {
  next : Next
  parent : Ctx?
}

///|
priv struct Token {
  name : String?
  context : Ctx
  eos : Bool
}

///|
priv struct StState {
  indent_unit : Int32
  mut context : Ctx
  mut expect_variable : Bool
  mut indentation : Int32
  mut user_indentation_delta : Double
}

///|
fn StState::user_indent(self : StState, indentation : Int32) -> Unit {
  self.user_indentation_delta = if indentation > 0 {
    indentation.to_double() / self.indent_unit.to_double() -
    self.indentation.to_double()
  } else {
    0.0
  }
}

///|
let symbol_chars_re : RegExp = RegExp::new("[^\\s.{}\\[\\]()]")

///|
let not_gt_re : RegExp = RegExp::new("[^\\s>]")

///|
let bracket_re : RegExp = RegExp::new("[\\[\\]{}()]")

///|
let open_re : RegExp = RegExp::new("[\\[{(]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let alnum_re : RegExp = RegExp::new("[\\w\\d]")

///|
let ident_start_re : RegExp = RegExp::new("[\\w_]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\d_]")

///|
let not_dq_re : RegExp = RegExp::new("[^\"]")

///|
let not_sq_re : RegExp = RegExp::new("[^']")

///|
let not_bar_re : RegExp = RegExp::new("[^|]")

///|
fn parent_or(context : Ctx) -> Ctx {
  context.parent.unwrap_or(context)
}

///|
fn next_main(
  stream : @mode.StringStream,
  context : Ctx,
  state : StState,
) -> Token {
  let mut token : Token = { name: None, context, eos: false, }
  let a_char = stream.next().unwrap_or("")
  if a_char == "\"" {
    token = next_quoted(stream, { next: Comment, parent: Some(context), }, "\"")
  } else if a_char == "'" {
    token = next_quoted(stream, { next: Str, parent: Some(context), }, "'")
  } else if a_char == "#" {
    if stream.peek() == Some("'") {
      ignore(stream.next())
      token = next_quoted(stream, { next: Symbol, parent: Some(context), }, "'")
    } else if stream.eat_while_re(symbol_chars_re) {
      token = { ..token, name: Some("string-2"), }
    } else {
      token = { ..token, name: Some("meta"), }
    }
  } else if a_char == "$" {
    if stream.next() == Some("<") {
      ignore(stream.eat_while_re(not_gt_re))
      ignore(stream.next())
    }
    token = { ..token, name: Some("string-2"), }
  } else if a_char == "|" && state.expect_variable {
    token = { ..token, context: { next: Temporaries, parent: Some(context), }, }
  } else if bracket_re.matches(a_char) {
    token = { ..token, name: Some("bracket"), eos: open_re.matches(a_char), }
    if a_char == "[" {
      state.indentation += 1
    } else if a_char == "]" {
      state.indentation = if state.indentation - 1 > 0 {
        state.indentation - 1
      } else {
        0
      }
    }
  } else if special_chars.matches(a_char) {
    ignore(stream.eat_while_re(special_chars))
    // ; cascaded message expression
    token = { ..token, name: Some("operator"), eos: a_char != ";", }
  } else if digit_re.matches(a_char) {
    ignore(stream.eat_while_re(alnum_re))
    token = { ..token, name: Some("number"), }
  } else if ident_start_re.matches(a_char) {
    ignore(stream.eat_while_re(ident_re))
    token = {
      ..token,
      name: if state.expect_variable {
        Some(
          if keywords.matches(stream.current()) {
            "keyword"
          } else {
            "variable"
          },
        )
      } else {
        None
      },
    }
  } else {
    token = { ..token, eos: state.expect_variable, }
  }
  token
}

///|
fn next_quoted(
  stream : @mode.StringStream,
  context : Ctx,
  quote : String,
) -> Token {
  let (re, name, eos) = match context.next {
    Comment => (not_dq_re, "comment", true)
    Str => (not_sq_re, "string", false)
    _ => (not_sq_re, "string-2", false)
  }
  ignore(stream.eat_while_re(re))
  let ctx = if stream.eat(quote) is Some(_) {
    parent_or(context)
  } else {
    context
  }
  { name: Some(name), context: ctx, eos, }
}

///|
fn next_temporaries(stream : @mode.StringStream, context : Ctx) -> Token {
  let a_char = stream.next()
  if a_char == Some("|") {
    { name: None, context: parent_or(context), eos: true, }
  } else {
    ignore(stream.eat_while_re(not_bar_re))
    { name: Some("variable"), context, eos: false, }
  }
}

///|
impl @mode.ModeState for StState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for StState with fn token(self, stream) {
  let state = self
  state.user_indent(stream.indentation())
  if stream.eat_space() {
    return None
  }
  let context = state.context
  let token = match context.next {
    Main => next_main(stream, context, state)
    Comment => next_quoted(stream, context, "\"")
    Str | Symbol => next_quoted(stream, context, "'")
    Temporaries => next_temporaries(stream, context)
  }
  state.context = token.context
  state.expect_variable = token.eos
  token.name
}

///|
impl @mode.ModeState for StState with fn blank_line(self) {
  self.user_indent(0)
  None
}

///|
impl @mode.ModeState for StState with fn indent(self, text_after, _line) {
  let i = if self.context.next is Main && @js.str_char_at(text_after, 0) == "]" {
    -1.0
  } else {
    self.user_indentation_delta
  }
  Some(
    ((self.indentation.to_double() + i) * self.indent_unit.to_double())
    .round()
    .to_int(),
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("smalltalk", (config, _) => {
    @mode.Mode::new(
      "smalltalk",
      _ => {
        let st : StState = {
          indent_unit: config.indent_unit,
          context: { next: Main, parent: None, },
          expect_variable: true,
          indentation: 0,
          user_indentation_delta: 0.0,
        }
        st
      },
      has_indent=true,
      electric_chars="]",
    )
  })
  @mode.define_mime("text/x-stsrc", @mode.ModeSpec::new("smalltalk"))
}

///|
fn init {
  register()
}
