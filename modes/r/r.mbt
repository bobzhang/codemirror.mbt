// R mode (port of mode/r/r.js).

///|
using @js {type RegExp}

///|
let common_atoms : Array[String] = [
  "NULL", "NA", "Inf", "NaN", "NA_integer_", "NA_real_", "NA_complex_", "NA_character_",
  "TRUE", "FALSE",
]

///|
let common_builtins : Array[String] = [
  "list", "quote", "bquote", "eval", "return", "call", "parse", "deparse",
]

///|
let common_keywords : Array[String] = [
  "if", "else", "repeat", "while", "function", "for", "in", "next", "break",
]

///|
let common_block_keywords : Array[String] = [
  "if", "else", "repeat", "while", "function", "for",
]

///|
let op_chars : RegExp = RegExp::new("[+\\-*\\/^<>=!&|~$:]")

///|
let hex_re : RegExp = RegExp::new("[\\da-f]", flags="i")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let frac_re : RegExp = RegExp::new("\\d*(?:e[+\\-]?\\d+)?")

///|
let number_re : RegExp = RegExp::new("\\d*(?:\\.\\d+)?(?:e[+\\-]\\d+)?L?")

///|
let backtick_re : RegExp = RegExp::new("[^`]+`")

///|
let dots_re : RegExp = RegExp::new(".(?:[.]|\\d+)")

///|
let ident_start_re : RegExp = RegExp::new("[a-zA-Z\\.]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\.]")

///|
let else_if_re : RegExp = RegExp::new("\\s*if(\\s+|$)")

///|
let arrow_re : RegExp = RegExp::new(">>?")

///|
let punc_re : RegExp = RegExp::new("[\\(\\){}\\[\\];]")

///|
let hex2_re : RegExp = RegExp::new("^[a-f0-9]{2}", flags="i")

///|
let hex4_re : RegExp = RegExp::new("^[a-f0-9]{4}", flags="i")

///|
let hex8_re : RegExp = RegExp::new("^[a-f0-9]{8}", flags="i")

///|
let oct_re : RegExp = RegExp::new("[0-7]")

///|
let oct12_re : RegExp = RegExp::new("^[0-7]{1,2}")

///|
let align_yes : Int32 = 1

///|
let align_no : Int32 = 2

///|
let braceless : Int32 = 4

///|
priv struct Ctx {
  type_ : String
  indent : Int32
  /// Updated in place at line starts (contexts are shared between copies
  /// of the state, as in the original).
  mut flags : Int32
  column : Int32
  prev : Ctx?
  mut arg_list : Bool
}

///|
priv struct RState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut string_quote : String?
  mut ctx : Ctx
  mut indent : Int32
  mut after_ident : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : RState) -> String? {
  state.cur_punc.val = None
  let ch = stream.next().unwrap_or("")
  if ch == "#" {
    stream.skip_to_end()
    Some("comment")
  } else if ch == "0" && stream.eat("x") is Some(_) {
    ignore(stream.eat_while_re(hex_re))
    Some("number")
  } else if ch == "." && stream.eat_re(digit_re) is Some(_) {
    ignore(stream.match_re(frac_re))
    Some("number")
  } else if digit_re.matches(ch) {
    ignore(stream.match_re(number_re))
    Some("number")
  } else if ch == "'" || ch == "\"" {
    state.string_quote = Some(ch)
    Some("string")
  } else if ch == "`" {
    ignore(stream.match_re(backtick_re))
    Some("variable-3")
  } else if ch == "." && stream.matches(dots_re) {
    Some("keyword")
  } else if ident_start_re.matches(ch) {
    ignore(stream.eat_while_re(ident_re))
    let word = stream.current()
    if common_atoms.contains(word) {
      return Some("atom")
    }
    if common_keywords.contains(word) {
      // Block keywords start new blocks, except 'else if', which only
      // starts one new block for the 'if', no block for the 'else'.
      if common_block_keywords.contains(word) &&
        !stream.matches(else_if_re, consume=false) {
        state.cur_punc.val = Some("block")
      }
      return Some("keyword")
    }
    if common_builtins.contains(word) {
      return Some("builtin")
    }
    Some("variable")
  } else if ch == "%" {
    if stream.skip_to("%") {
      ignore(stream.next())
    }
    Some("operator variable-2")
  } else if (ch == "<" && stream.eat("-") is Some(_)) ||
    (ch == "<" && stream.match_str("<-")) ||
    (ch == "-" && stream.matches(arrow_re)) {
    Some("operator arrow")
  } else if ch == "=" && state.ctx.arg_list {
    Some("arg-is")
  } else if op_chars.matches(ch) {
    if ch == "$" {
      return Some("operator dollar")
    }
    ignore(stream.eat_while_re(op_chars))
    Some("operator")
  } else if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    if ch == ";" {
      return Some("semi")
    }
    None
  } else {
    None
  }
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  state : RState,
) -> String? {
  if stream.eat("\\") is Some(_) {
    let ch = stream.next().unwrap_or("undefined")
    if ch == "x" {
      ignore(stream.match_re(hex2_re))
    } else if (ch == "u" || ch == "U") &&
      stream.eat("{") is Some(_) &&
      stream.skip_to("}") {
      ignore(stream.next())
    } else if ch == "u" {
      ignore(stream.match_re(hex4_re))
    } else if ch == "U" {
      ignore(stream.match_re(hex8_re))
    } else if oct_re.matches(ch) {
      ignore(stream.match_re(oct12_re))
    }
    Some("string-2")
  } else {
    while stream.next() is Some(next) {
      if next == quote {
        state.string_quote = None
        break
      }
      if next == "\\" {
        stream.back_up(1)
        break
      }
    }
    Some("string")
  }
}

///|
fn push(state : RState, type_ : String, stream : @mode.StringStream) -> Unit {
  state.ctx = {
    type_,
    indent: state.indent,
    flags: 0,
    column: stream.column(),
    prev: Some(state.ctx),
    arg_list: false,
  }
}

///|
fn set_flag(state : RState, flag : Int32) -> Unit {
  let ctx = state.ctx
  state.ctx = { ..ctx, flags: ctx.flags | flag, arg_list: false, }
}

///|
fn pop(state : RState) -> Unit {
  state.indent = state.ctx.indent
  match state.ctx.prev {
    Some(p) => state.ctx = p
    None => ()
  }
}

///|
impl @mode.ModeState for RState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for RState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    if (state.ctx.flags & 3) == 0 {
      state.ctx.flags = state.ctx.flags | align_no
    }
    if (state.ctx.flags & braceless) != 0 {
      pop(state)
    }
    state.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let style = match state.string_quote {
    Some(q) => token_string(q, stream, state)
    None => token_base(stream, state)
  }
  if style != Some("comment") && (state.ctx.flags & align_no) == 0 {
    set_flag(state, align_yes)
  }
  let cur_punc = state.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some("{") || cur_punc == Some("}")) &&
    state.ctx.type_ == "block" {
    pop(state)
  }
  if cur_punc == Some("{") {
    push(state, "}", stream)
  } else if cur_punc == Some("(") {
    push(state, ")", stream)
    if state.after_ident {
      state.ctx.arg_list = true
    }
  } else if cur_punc == Some("[") {
    push(state, "]", stream)
  } else if cur_punc == Some("block") {
    push(state, "block", stream)
  } else if cur_punc == Some(state.ctx.type_) {
    pop(state)
  } else if state.ctx.type_ == "block" && style != Some("comment") {
    set_flag(state, braceless)
  }
  state.after_ident = style == Some("variable") || style == Some("keyword")
  style
}

///|
impl @mode.ModeState for RState with fn indent(self, text_after, _line) {
  if self.string_quote is Some(_) {
    return Some(0)
  }
  let first_char = @js.str_char_at(text_after, 0)
  let mut ctx = self.ctx
  let closing = first_char == ctx.type_
  if (ctx.flags & braceless) != 0 {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  if ctx.type_ == "block" {
    Some(ctx.indent + (if first_char == "{" { 0 } else { self.indent_unit }))
  } else if (ctx.flags & align_yes) != 0 {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indent + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn register() -> Unit {
  @mode.register_helper("wordChars", "r", ident_re.to_jsval())
  let hint = @js.JsVal::array()
  for list in [common_atoms, common_builtins, common_keywords] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "r", hint)
  @mode.define_mode("r", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "r",
      _ => {
        let st : RState = {
          indent_unit: config.indent_unit,
          cur_punc,
          string_quote: None,
          ctx: {
            type_: "top",
            indent: -config.indent_unit,
            flags: align_no,
            column: 0,
            prev: None,
            arg_list: false,
          },
          indent: 0,
          after_ident: false,
        }
        st
      },
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-rsrc", @mode.ModeSpec::new("r"))
}

///|
fn init {
  register()
}
