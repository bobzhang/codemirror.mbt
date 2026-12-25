///|
let align_yes : Int32 = 1

///|
let align_no : Int32 = 2

///|
let braceless : Int32 = 4

///|
priv struct Ctx {
  type_ : String
  pos : (Int32, Int32)
  /// Updated in place at line starts (contexts are shared between copies
  /// of the state, as in the original).
  mut flags : Int32
  prev : Ctx?
  mut arg_list : Bool
}

///|
struct State {
  cur_punc : Ref[String?]
  mut string_quote : UInt16?
  mut ctx : Ctx
  mut indent : Int32
  mut after_ident : Bool
}

///|
fn State::start(cur_punc : Ref[String?], base : Int32) -> State {
  {
    cur_punc,
    string_quote: None,
    ctx: {
      type_: "top",
      pos: (base, 0),
      flags: align_no,
      prev: None,
      arg_list: false,
    },
    indent: 0,
    after_ident: false,
  }
}

///|
/// Start an R document. Each document tracks its own quoted strings, argument
/// lists, and braceless blocks.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  State::start({ val: None, }, 0)
}

///|
fn push(
  state : State,
  type_ : String,
  position : (() -> Int32, () -> Int32)?,
) -> Unit {
  state.ctx = {
    type_,
    pos: (
      state.indent,
      match position {
        Some((_, col)) => col()
        None => 0
      },
    ),
    flags: 0,
    prev: Some(state.ctx),
    arg_list: false,
  }
}

///|
fn set_flag(state : State, flag : Int32) -> Unit {
  let ctx = state.ctx
  state.ctx = { ..ctx, flags: ctx.flags | flag, arg_list: false, }
}

///|
fn pop(state : State) -> Unit {
  state.indent = state.ctx.pos.0
  match state.ctx.prev {
    Some(p) => state.ctx = p
    None => ()
  }
}

///|
fn State::read(
  state : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  position : (() -> Int32, () -> Int32)?,
  failed_brace : Ref[Bool]?,
) -> (Int32, String?) {
  if sol {
    if (state.ctx.flags & 3) == 0 {
      state.ctx.flags = state.ctx.flags | align_no
    }
    if (state.ctx.flags & braceless) != 0 {
      pop(state)
    }
    if position is Some((indent, _)) {
      state.indent = indent()
    }
  }
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let (end, style) = match state.string_quote {
    Some(q) => state.string_token(q, line, pos, failed_brace)
    None => state.base(line, pos, start)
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
    push(state, "}", position)
  } else if cur_punc == Some("(") {
    push(state, ")", position)
    if state.after_ident {
      state.ctx.arg_list = true
    }
  } else if cur_punc == Some("[") {
    push(state, "]", position)
  } else if cur_punc == Some("block") {
    push(state, "block", position)
  } else if cur_punc == Some(state.ctx.type_) {
    pop(state)
  } else if state.ctx.type_ == "block" && style != Some("comment") {
    set_flag(state, braceless)
  }
  state.after_ident = style == Some("variable") || style == Some("keyword")
  (end, style)
}

///|
/// Highlight one physical line using scalar-aligned UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @r.State::new().tokenize_line("return(NA)")[0].style,
///     Some("builtin"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let failed_brace : Ref[Bool] = { val: false, }
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, pos == 0, None, Some(failed_brace))
  })
}

///|
/// Return line-relative token spans for an R source file.
///
/// ```mbt check
/// test {
///   assert_eq(@r.tokenize("a <- 2\n")[0][2].style, Some("operator arrow"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Compute the editor's indentation hint. The editor creates this state with
/// `editor_state_factory` and supplies line and token columns to `read_code_unit`.
pub fn State::indent_for_editor(
  self : State,
  text_after : String,
  indent_unit : Int32,
) -> Int32? {
  if self.string_quote is Some(_) {
    return Some(0)
  }
  let first_char = text_after.get(0)
  let mut ctx = self.ctx
  let closing = ctx.type_.length() == 1 && first_char == Some(ctx.type_[0])
  if (ctx.flags & braceless) != 0 {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  if ctx.type_ == "block" {
    Some(ctx.pos.0 + (if first_char == Some('{') { 0 } else { indent_unit }))
  } else if (ctx.flags & align_yes) != 0 {
    Some(ctx.pos.1 + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.pos.0 + (if closing { 0 } else { indent_unit }))
  }
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  indentation : () -> Int32,
  column : () -> Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, sol, Some((indentation, column)), None)
}

///|
/// Completion words in the order used by the R mode.
pub fn hint_words() -> Iter[String] {
  common_atoms
  .iter()
  .concat(common_builtins.iter())
  .concat(common_keywords.iter())
}

///|
/// Documents created by one editor mode share the current punctuation marker.
pub fn editor_state_factory(indent_unit : Int32) -> () -> State {
  let punctuation : Ref[String?] = { val: None, }
  () => State::start(punctuation, -indent_unit)
}

///|
/// Duplicate the editor state while sharing the current context chain and
/// the mode's last punctuation marker. Alignment and argument-list flags in
/// existing context frames remain visible to both editor states.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}
