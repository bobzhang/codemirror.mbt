// FCL (fuzzy control language) mode (port of mode/fcl/fcl.js).

///|
using @js {type RegExp}

///|
let keywords : Array[String] = [
  "term", "method", "accu", "rule", "then", "is", "and", "or", "if", "default",
]

///|
let start_blocks : Array[String] = [
  "var_input", "var_output", "fuzzify", "defuzzify", "function_block", "ruleblock",
]

///|
let end_blocks : Array[String] = [
  "end_ruleblock", "end_defuzzify", "end_function_block", "end_fuzzify", "end_var",
]

///|
let atoms : Array[String] = [
  "true", "false", "nan", "real", "min", "max", "cog", "cogs",
]

///|
let operator_re : RegExp = RegExp::new("[+\\-*&^%:=<>!|\\/]")

///|
let number_start_re : RegExp = RegExp::new("[\\d\\.]")

///|
let frac_re : RegExp = RegExp::new("^[0-9]+([eE][\\-+]?[0-9]+)?")

///|
let hex_re : RegExp = RegExp::new("^[xX][0-9a-fA-F]+")

///|
let oct_re : RegExp = RegExp::new("^0[0-7]+")

///|
let dec_re : RegExp = RegExp::new("^[0-9]*\\.?[0-9]*([eE][\\-+]?[0-9]+)?")

///|
let ident_re : RegExp = RegExp::new("[\\w\\$_\\xa1-\\uffff]")

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv struct FclState {
  indent_unit : Int32
  mut in_comment : Bool
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : FclState) -> String? {
  let ch = stream.next().unwrap_or("")
  if number_start_re.matches(ch) {
    if ch == "." {
      ignore(stream.match_re(frac_re))
    } else if ch == "0" {
      if !stream.matches(hex_re) {
        ignore(stream.match_re(oct_re))
      }
    } else {
      ignore(stream.match_re(dec_re))
    }
    return Some("number")
  }
  if ch == "/" || ch == "(" {
    if stream.eat("*") is Some(_) {
      state.in_comment = true
      return token_comment(stream, state)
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
  ignore(stream.eat_while_re(ident_re))
  let cur = @js.to_lower(stream.current())
  if keywords.contains(cur) ||
    start_blocks.contains(cur) ||
    end_blocks.contains(cur) {
    return Some("keyword")
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  Some("variable")
}

///|
fn token_comment(stream : @mode.StringStream, state : FclState) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if (ch == "/" || ch == ")") && maybe_end {
      state.in_comment = false
      break
    }
    maybe_end = ch == "*"
  }
  Some("comment")
}

///|
impl @mode.ModeState for FclState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for FclState with fn token(self, stream) {
  let state = self
  let ctx = state.context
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
  let style = if state.in_comment {
    token_comment(stream, state)
  } else {
    token_base(stream, state)
  }
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur = @js.to_lower(stream.current())
  if start_blocks.contains(cur) {
    state.context = {
      indented: state.indented,
      column: stream.column(),
      type_: "end_block",
      align: None,
      prev: Some(state.context),
    }
  } else if end_blocks.contains(cur) {
    match state.context.prev {
      Some(prev) => {
        if state.context.type_ == "end_block" {
          state.indented = state.context.indented
        }
        state.context = prev
      }
      None => ()
    }
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for FclState with fn indent(self, text_after, _line) {
  if self.in_comment {
    return Some(0)
  }
  let ctx = self.context
  let closing = end_blocks.contains(text_after)
  if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("fcl", (config, _) => {
    @mode.Mode::new(
      "fcl",
      basecolumn => {
        let st : FclState = {
          indent_unit: config.indent_unit,
          in_comment: false,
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
      electric_chars="ryk",
      block_comment_start="(*",
      block_comment_end="*)",
      line_comment="//",
      props={ "fold": Json::string("brace") },
    )
  })
  @mode.define_mime("text/x-fcl", @mode.ModeSpec::new("fcl"))
}

///|
fn init {
  register()
}
