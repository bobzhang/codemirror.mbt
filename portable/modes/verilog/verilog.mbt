///|
fn words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in s.split(" ") {
    m[w.to_owned()] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = words(keywords_str)

///|
let block_keywords : Array[String] = [
  "case", "checker", "class", "clocking", "config", "function", "generate", "interface",
  "module", "package", "primitive", "program", "property", "specify", "sequence",
  "table", "task",
]

///|
let statement_keywords : Map[String, Unit] = words(
  "always always_comb always_ff always_latch assert assign assume else export for foreach forever if import initial repeat while extern typedef",
)

///|
let tlv_indent_unit : Int32 = 3

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String?
  scopekind : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv enum Tok {
  Str
  Comment
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent_unit : Int32
  dont_align_calls : Bool
  compiler_directives_use_regular_indentation : Bool
  multi_line_strings : Bool
  /// Built-in opening keywords and their matching closing keywords.
  open_close : Map[String, String]
  tlv : Bool
}

///|
struct State {
  conf : Conf
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut compiler_directive_indented : Int32
  // TL-Verilog
  tlv_indentation_style : Array[String]
  mut tlv_code_active : Bool
  mut tlv_next_indent : Int32
  mut tlv_in_block_comment : Bool
}

///|
fn closing_words(disabled : Array[String]) -> Map[String, String] {
  let open_close : Map[String, String] = Map([])
  for k in block_keywords {
    open_close[k] = "end" + k
  }
  open_close["begin"] = "end"
  open_close["casex"] = "endcase"
  open_close["casez"] = "endcase"
  open_close["do"] = "while"
  open_close["fork"] = "join;join_any;join_none"
  open_close["covergroup"] = "endgroup"
  open_close["macro_begin"] = "macro_end"
  for w in disabled {
    open_close.remove(w)
  }
  open_close
}

///|
fn initial(conf : Conf, base_column : Int32) -> State {
  {
    conf,
    tokenize: None,
    context: {
      indented: base_column - conf.indent_unit,
      column: 0,
      type_: Some("top"),
      scopekind: "top",
      align: Some(false),
      prev: None,
    },
    indented: 0,
    compiler_directive_indented: 0,
    tlv_indentation_style: [],
    tlv_code_active: true,
    tlv_next_indent: -1,
    tlv_in_block_comment: false,
  }
}

///|
/// Start a Verilog, SystemVerilog or TL-Verilog document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  tlv~ : Bool = false,
  indent_unit~ : Int32 = 2,
  base_column~ : Int32 = 0,
  statement_indent_unit~ : Int32 = 0,
  dont_align_calls~ : Bool = false,
  compiler_directives_use_regular_indentation~ : Bool = false,
  multi_line_strings~ : Bool = false,
  no_indent_keywords~ : Array[String] = [],
) -> State {
  initial(
    {
      indent_unit,
      statement_indent_unit: if statement_indent_unit == 0 {
        indent_unit
      } else {
        statement_indent_unit
      },
      dont_align_calls,
      compiler_directives_use_regular_indentation,
      multi_line_strings,
      open_close: closing_words(no_indent_keywords),
      tlv,
    },
    base_column,
  )
}

///|
fn push_context(
  state : State,
  col : Int32,
  type_ : String?,
  scopekind~ : String = "",
) -> Ctx {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    scopekind,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : State) -> Ctx? {
  let t = state.context.type_
  if t == Some(")") || t == Some("]") || t == Some("}") {
    state.indented = state.context.indented
  }
  match state.context.prev {
    Some(p) => {
      state.context = p
      Some(p)
    }
    None => None
  }
}

///|
fn is_closing(text : String?, context_closing : String?) -> Bool {
  match (text, context_closing) {
    (Some(t), Some(c)) => t == c || c.split(";").any(word => word == t[:])
    _ => false
  }
}

///|
fn is_inside_scope_kind(ctx : Ctx?, scopekind : String) -> Bool {
  let mut c = ctx
  while c is Some(x) {
    if x.scopekind == scopekind {
      return true
    }
    c = x.prev
  }
  false
}

///|
fn ctx_type_is(ctx : Ctx?, t : String) -> Bool {
  match ctx {
    Some(c) => c.type_ == Some(t)
    None => false
  }
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  let state = self
  let conf = self.conf
  let ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = (stream.indentation)()
  }
  if conf.tlv {
    // Call hook, with an optional return value of a style to override
    // verilog styling.
    if tlv_token(stream, state) is Some(style) {
      return Some(style)
    }
  }
  if stream.eat_space() {
    return None
  }
  stream.punc = None
  stream.word = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  let cur_punc = stream.punc
  let cur_keyword = stream.word
  if style == Some("comment") ||
    style == Some("meta") ||
    style == Some("variable") {
    match cur_punc {
      Some("=" | "<=" as p) if !is_inside_scope_kind(Some(ctx), "assignment") => {
        // '<=' could be nonblocking assignment or lessthan-equals (which
        // shouldn't cause indent); '=' could be inside port declaration
        // with comma or ')' afterward, or inside for(;;) block.
        ignore(
          push_context(
            state,
            (stream.column)() + p.length(),
            Some("assignment"),
            scopekind="assignment",
          ),
        )
        if ctx.align is None {
          ctx.align = Some(true)
        }
      }
      _ => ()
    }
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let is_closing_assignment = ctx.type_ == Some("assignment") &&
    cur_punc is Some(")" | "}" | "]") &&
    (match ctx.prev {
      Some(p) => p.type_ == cur_punc
      None => false
    })
  if cur_punc == ctx.type_ || is_closing_assignment {
    if is_closing_assignment {
      ignore(pop_context(state))
    }
    let mut c = pop_context(state)
    if cur_punc == Some(")") {
      // Handle closing macros, assuming they could have a semicolon or
      // begin/end block inside.
      if ctx_type_is(c, "macro") {
        c = pop_context(state)
        while ctx_type_is(c, "statement") || ctx_type_is(c, "assignment") {
          c = pop_context(state)
        }
      }
    } else if cur_punc == Some("}") {
      // Handle closing statements like constraint block: "foreach () {}"
      // which do not have semicolon at end.
      while ctx_type_is(c, "statement") {
        c = pop_context(state)
      }
    }
  } else if (
      (cur_punc == Some(";") || cur_punc == Some(",")) &&
      (ctx.type_ == Some("statement") || ctx.type_ == Some("assignment"))
    ) ||
    (ctx.type_ is Some(_) && is_closing(cur_keyword, ctx.type_)) {
    let mut c = pop_context(state)
    while ctx_type_is(c, "statement") || ctx_type_is(c, "assignment") {
      c = pop_context(state)
    }
  } else if cur_punc == Some("{") {
    ignore(push_context(state, (stream.column)(), Some("}")))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, (stream.column)(), Some("]")))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, (stream.column)(), Some(")")))
  } else if ctx.type_ == Some("endcase") && cur_punc == Some(":") {
    ignore(
      push_context(
        state,
        (stream.column)(),
        Some("statement"),
        scopekind="case",
      ),
    )
  } else if cur_punc == Some("newstatement") {
    ignore(
      push_context(
        state,
        (stream.column)(),
        Some("statement"),
        scopekind=cur_keyword.unwrap_or(""),
      ),
    )
  } else if cur_punc == Some("newblock") {
    let kw = cur_keyword.unwrap_or("")
    if kw == "function" &&
      (ctx.type_ == Some("statement") || ctx.type_ == Some("endgroup")) {
      // The 'function' keyword can appear in some other contexts where it
      // actually does not indicate a function (import/export DPI and
      // covergroup definitions). Do nothing in this case
    } else if kw == "task" && ctx.type_ == Some("statement") {
      // Same thing for task
    } else if kw == "class" && ctx.type_ == Some("statement") {
      // Same thing for class (e.g. typedef)
    } else {
      ignore(
        push_context(
          state,
          (stream.column)(),
          if kw.has_prefix("`uvm_") && kw.has_suffix("_begin") {
            Some(kw[:kw.length() - 5].to_owned() + "end")
          } else {
            conf.open_close.get(kw)
          },
          scopekind=kw,
        ),
      )
    }
  } else if cur_punc == Some("newmacro") ||
    (cur_keyword is Some(k) && directive(k)) {
    if cur_punc == Some("newmacro") {
      // Macros (especially if they have parenthesis) potentially have a
      // semicolon or complete statement/block inside, and should be treated
      // as such.
      ignore(
        push_context(state, (stream.column)(), Some("macro"), scopekind="macro"),
      )
    }
    let k = cur_keyword.unwrap_or("")
    if directive_end(k) {
      state.compiler_directive_indented -= conf.statement_indent_unit
    }
    if directive_begin(k) {
      state.compiler_directive_indented += conf.statement_indent_unit
    }
  }
  style
}

///|
/// Return the editor indentation hint, including the TL-Verilog region state.
pub fn State::indent(self : State, text_after : String) -> Int32? {
  let state = self
  let conf = self.conf
  if state.tokenize is Some(_) {
    return None
  }
  if conf.tlv && state.tlv_code_active && state.tlv_next_indent >= 0 {
    return Some(state.tlv_next_indent)
  }
  let ctx0 = state.context
  let first_char = text_after.get(0)
  let ctx = if ctx0.type_ == Some("statement") && first_char == Some('}') {
    ctx0.prev.unwrap_or(ctx0)
  } else {
    ctx0
  }
  let closing = is_closing(closing_head(text_after), ctx.type_)
  if !conf.compiler_directives_use_regular_indentation && directive(text_after) {
    if directive_end(text_after) {
      return Some(
        state.compiler_directive_indented - conf.statement_indent_unit,
      )
    }
    return Some(state.compiler_directive_indented)
  }
  let t = ctx.type_.unwrap_or("undefined")
  if t == "statement" {
    Some(
      ctx.indented +
      (if first_char == Some('{') { 0 } else { conf.statement_indent_unit }),
    )
  } else if (t is (")" | "}" | "]") || t == "assignment") &&
    ctx.align == Some(true) &&
    !conf.dont_align_calls {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else if t == ")" && !closing {
    Some(ctx.indented + conf.statement_indent_unit)
  } else {
    Some(ctx.indented + (if closing { 0 } else { conf.indent_unit }))
  }
}

///|
/// Tokenize a physical line and retain context and indentation across lines.
/// Spans use UTF-16 offsets on complete Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @verilog.State::new().tokenize_line("module m;")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let mut start = 0
  let c : Cursor = {
    punc: None,
    word: None,
    line,
    pos: 0,
    start: 0,
    origin: 0,
    indentation: () => source.indentation(),
    column: () => source.column(start),
  }
  @lexer.spans_from_code_units(line, pos => {
    start = pos
    c.start = pos
    c.pos = pos
    let k = self.read(c)
    (c.pos, k)
  })
}

///|
/// Tokenize a whole document, preserving empty and trailing lines.
pub fn tokenize(
  text : String,
  tlv~ : Bool = false,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(tlv~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
