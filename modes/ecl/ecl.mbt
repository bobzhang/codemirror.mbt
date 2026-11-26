// ECL mode (port of mode/ecl/ecl.js).

///|
using @js {type RegExp}

///|
fn words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let keyword : Map[String, Unit] = words(keyword_str)

///|
let variable : Map[String, Unit] = words(variable_str)

///|
let variable_2 : Map[String, Unit] = words(variable_2_str)

///|
let variable_3 : Map[String, Unit] = words(variable_3_str)

///|
let builtin : Map[String, Unit] = words(builtin_str)

///|
let block_keywords : Map[String, Unit] = words(
  "catch class do else finally for if switch try while",
)

///|
let atoms : Map[String, Unit] = words("true false null")

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?|\\/]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv enum Tok {
  Str(String)
  Comment
}

///|
priv struct EclState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : EclState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "#" && state.start_of_line {
    stream.skip_to_end()
    return Some("meta")
  }
  if ch == "\"" || ch == "'" {
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    return None
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize = Some(Comment)
      return run(Comment, stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = @js.to_lower(stream.current())
  for
    group in [
      (keyword, "keyword"),
      (variable, "variable"),
      (variable_2, "variable-2"),
      (variable_3, "variable-3"),
      (builtin, "builtin"),
    ] {
    let (set, style) = group
    if set.contains(cur) {
      if block_keywords.contains(cur) {
        state.cur_punc.val = Some("newstatement")
      }
      return Some(style)
    }
  }
  // Data types are of from KEYWORD##
  let mut i = cur.length() - 1
  while i >= 0 {
    let c = @js.str_char_at(cur, i)
    if digit_re.matches(c) || c == "_" {
      i -= 1
    } else {
      break
    }
  }
  if i > 0 {
    let cur2 = @js.str_slice(cur, 0, i + 1)
    if variable_3.contains(cur2) {
      if block_keywords.contains(cur2) {
        state.cur_punc.val = Some("newstatement")
      }
      return Some("variable-3")
    }
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : EclState) -> String? {
  match tok {
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end || !escaped {
        state.tokenize = None
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          state.tokenize = None
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
  }
}

///|
fn push_context(state : EclState, col : Int32, type_ : String) -> Ctx {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : EclState) -> Ctx {
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  state.context
}

///|
impl @mode.ModeState for EclState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for EclState with fn token(self, stream) {
  let state = self
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
  }
  if stream.eat_space() {
    return None
  }
  state.cur_punc.val = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") || style == Some("meta") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some(":")) &&
    ctx.type_ == "statement" {
    ignore(pop_context(state))
  } else if cur_punc == Some("{") {
    ignore(push_context(state, stream.column(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, stream.column(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, stream.column(), ")"))
  } else if cur_punc == Some("}") {
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
    if ctx.type_ == "}" {
      ctx = pop_context(state)
    }
    while ctx.type_ == "statement" {
      ctx = pop_context(state)
    }
  } else if cur_punc == Some(ctx.type_) {
    ignore(pop_context(state))
  } else if ctx.type_ == "}" ||
    ctx.type_ == "top" ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for EclState with fn indent(self, text_after, _line) {
  if self.tokenize is Some(_) {
    return Some(0)
  }
  let mut ctx = self.context
  let first_char = @js.str_char_at(text_after, 0)
  if ctx.type_ == "statement" && first_char == "}" {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" {
    Some(ctx.indented + (if first_char == "{" { 0 } else { self.indent_unit }))
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ecl", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "ecl",
      basecolumn => {
        let st : EclState = {
          indent_unit: config.indent_unit,
          cur_punc,
          tokenize: None,
          context: {
            indented: basecolumn - config.indent_unit,
            column: 0,
            type_: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
          start_of_line: true,
        }
        st
      },
      has_indent=true,
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-ecl", @mode.ModeSpec::new("ecl"))
}

///|
fn init {
  register()
}
