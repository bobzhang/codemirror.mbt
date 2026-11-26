// Verilog / SystemVerilog mode, with the TL-Verilog dialect (port of
// mode/verilog/verilog.js).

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
let punc_re : RegExp = RegExp::new("[,;:\\.]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\$_]")

///|
let time_re : RegExp = RegExp::new("[\\d_.]")

///|
let at_re : RegExp = RegExp::new("[@]")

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
  Str(String)
  Comment
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent_unit : Int32
  dont_align_calls : Bool
  compiler_directives_use_regular_indentation : Bool
  multi_line_strings : Bool
  /// Opening keyword -> closing keyword(s); extended at runtime with
  /// `uvm_*_begin macros, as in the original.
  open_close : Map[String, String]
  tlv : Bool
  cur_punc : Ref[String?]
  cur_keyword : Ref[String?]
}

///|
priv struct VState {
  conf : Conf
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut compiler_directive_indented : Int32
  mut start_of_line : Bool
  // TL-Verilog
  tlv_indentation_style : Array[String]
  mut tlv_code_active : Bool
  mut tlv_next_indent : Int32
  mut tlv_in_block_comment : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : VState) -> String? {
  let conf = state.conf
  let ch = stream.peek().unwrap_or("")
  if punc_re.matches(ch) {
    conf.cur_punc.val = stream.next()
    return None
  }
  if is_bracket_char_re.matches(ch) {
    conf.cur_punc.val = stream.next()
    return Some("bracket")
  }
  // Macros (tick-defines)
  if ch == "`" {
    ignore(stream.next())
    if stream.eat_while_re(ident_re) {
      let cur = stream.current()
      conf.cur_keyword.val = Some(cur)
      // Macros that end in _begin, are start of block and end with _end
      if cur.has_prefix("`uvm_") && cur.has_suffix("_begin") {
        let keyword_close = @js.str_slice(cur, 0, cur.length() - 5) + "end"
        conf.open_close[cur] = keyword_close
        conf.cur_punc.val = Some("newblock")
      } else {
        ignore(stream.eat_space())
        if stream.peek() == Some("(") {
          // Check if this is a block
          conf.cur_punc.val = Some("newmacro")
        }
        let with_space = stream.current()
        // Move the stream back before the spaces
        stream.back_up(with_space.length() - cur.length())
      }
      return Some("def")
    } else {
      return None
    }
  }
  // System calls
  if ch == "$" {
    ignore(stream.next())
    return if stream.eat_while_re(ident_re) { Some("meta") } else { None }
  }
  // Time literals
  if ch == "#" {
    ignore(stream.next())
    ignore(stream.eat_while_re(time_re))
    return Some("def")
  }
  // Event
  if ch == "@" {
    ignore(stream.next())
    ignore(stream.eat_while_re(at_re))
    return Some("def")
  }
  // Strings
  if ch == "\"" {
    ignore(stream.next())
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  // Comments
  if ch == "/" {
    ignore(stream.next())
    if stream.eat("*") is Some(_) {
      state.tokenize = Some(Comment)
      return run(Comment, stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
    stream.back_up(1)
  }
  // Numeric literals
  if stream.matches(real_literal_re) ||
    stream.matches(decimal_literal_re) ||
    stream.matches(binary_literal_re) ||
    stream.matches(oct_literal_re) ||
    stream.matches(hex_literal_re) ||
    stream.matches(unsigned_number_re) ||
    stream.matches(real_literal_re) {
    return Some("number")
  }
  // Operators
  if stream.eat_while_re(is_operator_char_re) {
    conf.cur_punc.val = Some(stream.current())
    return Some("meta")
  }
  // Keywords / plain variables
  if stream.eat_while_re(ident_re) {
    let cur = stream.current()
    if keywords.contains(cur) {
      if conf.open_close.contains(cur) {
        conf.cur_punc.val = Some("newblock")
        if cur == "fork" {
          // Fork can be a statement instead of block in cases of:
          // "disable fork;" and "wait fork;" (trailing semicolon)
          ignore(stream.eat_space())
          if stream.peek() == Some(";") {
            conf.cur_punc.val = Some("newstatement")
          }
          stream.back_up(stream.current().length() - cur.length())
        }
      }
      if statement_keywords.contains(cur) {
        conf.cur_punc.val = Some("newstatement")
      }
      conf.cur_keyword.val = Some(cur)
      return Some("keyword")
    }
    return Some("variable")
  }
  ignore(stream.next())
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : VState) -> String? {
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
      if end || !(escaped || state.conf.multi_line_strings) {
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
fn push_context(
  state : VState,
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
fn pop_context(state : VState) -> Ctx? {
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
    (Some(t), Some(c)) => t == c || @js.str_split(c, ";").contains(t)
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
impl @mode.ModeState for VState with fn copy(self) {
  { ..self, tlv_indentation_style: self.tlv_indentation_style.copy(), }
}

///|
impl @mode.ModeState for VState with fn token(self, stream) {
  let state = self
  let conf = self.conf
  let ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
  }
  if conf.tlv {
    // Call hook, with an optional return value of a style to override
    // verilog styling.
    match tlv_token(stream, state) {
      Some(style) => return style
      None => ()
    }
  }
  if stream.eat_space() {
    return None
  }
  conf.cur_punc.val = None
  conf.cur_keyword.val = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  let cur_punc = conf.cur_punc.val
  let cur_keyword = conf.cur_keyword.val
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
            stream.column() + p.length(),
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
    closing_bracket_re.matches(cur_punc.unwrap_or("null")) &&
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
    ignore(push_context(state, stream.column(), Some("}")))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, stream.column(), Some("]")))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, stream.column(), Some(")")))
  } else if ctx.type_ == Some("endcase") && cur_punc == Some(":") {
    ignore(
      push_context(state, stream.column(), Some("statement"), scopekind="case"),
    )
  } else if cur_punc == Some("newstatement") {
    ignore(
      push_context(
        state,
        stream.column(),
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
          stream.column(),
          conf.open_close.get(kw),
          scopekind=kw,
        ),
      )
    }
  } else if cur_punc == Some("newmacro") ||
    (cur_keyword is Some(k) && compiler_directive_regex_re.matches(k)) {
    if cur_punc == Some("newmacro") {
      // Macros (especially if they have parenthesis) potentially have a
      // semicolon or complete statement/block inside, and should be treated
      // as such.
      ignore(
        push_context(state, stream.column(), Some("macro"), scopekind="macro"),
      )
    }
    let k = cur_keyword.unwrap_or("")
    if compiler_directive_end_regex_re.matches(k) {
      state.compiler_directive_indented -= conf.statement_indent_unit
    }
    if compiler_directive_begin_regex_re.matches(k) {
      state.compiler_directive_indented += conf.statement_indent_unit
    }
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for VState with fn indent(self, text_after, _line) {
  let state = self
  let conf = self.conf
  if state.tokenize is Some(_) {
    return None
  }
  if conf.tlv && state.tlv_code_active && state.tlv_next_indent >= 0 {
    return Some(state.tlv_next_indent)
  }
  let ctx0 = state.context
  let first_char = @js.str_char_at(text_after, 0)
  let ctx = if ctx0.type_ == Some("statement") && first_char == "}" {
    ctx0.prev.unwrap_or(ctx0)
  } else {
    ctx0
  }
  let closing = match closing_bracket_or_word_re.match_str(text_after) {
    Some(m) => is_closing(Some(m.text()), ctx.type_)
    None => false
  }
  if !conf.compiler_directives_use_regular_indentation &&
    compiler_directive_regex_re.matches(text_after) {
    if compiler_directive_end_regex_re.matches(text_after) {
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
      (if first_char == "{" { 0 } else { conf.statement_indent_unit }),
    )
  } else if (closing_bracket_re.matches(t) || t == "assignment") &&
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
pub fn register() -> Unit {
  @mode.define_mode("verilog", (config, spec) => {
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
    match spec.get("noIndentKeywords") {
      Some(Array(a)) =>
        for k in a {
          if k is String(s) {
            open_close.remove(s)
          }
        }
      _ => ()
    }
    // Reindentation should occur on any bracket char: {}()[] or on a match
    // of any of the block closing keywords, at the end of a line
    let all_closings = []
    for _, v in open_close {
      all_closings.append(@js.str_split(v, ";"))
    }
    let electric_input = RegExp::new(
      "[{}()\\[\\]]|(" + all_closings.join("|") + ")$",
    )
    let indent_unit = config.indent_unit
    let conf : Conf = {
      indent_unit,
      statement_indent_unit: match spec.get_int("statementIndentUnit") {
        Some(n) if n != 0 => n
        _ => indent_unit
      },
      dont_align_calls: spec.get_bool("dontAlignCalls"),
      compiler_directives_use_regular_indentation: spec.get_bool(
        "compilerDirectivesUseRegularIndentation",
      ),
      multi_line_strings: spec.get_bool("multiLineStrings"),
      open_close,
      tlv: spec.get_string("dialect") == Some("tlv"),
      cur_punc: { val: None, },
      cur_keyword: { val: None, },
    }
    @mode.Mode::new(
      "verilog",
      basecolumn => {
        let st : VState = {
          conf,
          tokenize: None,
          context: {
            indented: basecolumn - indent_unit,
            column: 0,
            type_: Some("top"),
            scopekind: "top",
            align: Some(false),
            prev: None,
          },
          indented: 0,
          compiler_directive_indented: 0,
          start_of_line: true,
          tlv_indentation_style: [],
          tlv_code_active: true,
          tlv_next_indent: -1,
          tlv_in_block_comment: false,
        }
        st
      },
      has_indent=true,
      electric_input~,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-verilog", @mode.ModeSpec::new("verilog"))
  @mode.define_mime("text/x-systemverilog", @mode.ModeSpec::new("verilog"))
  @mode.define_mime("text/x-tlv", {
    name: "verilog",
    options: { "dialect": Json::string("tlv") },
  })
}

///|
fn init {
  register()
}
