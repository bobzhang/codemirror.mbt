// TTCN-3 mode (port of mode/ttcn/ttcn.js).

///|
using @js {type RegExp}

///|
fn spec_set(spec : @mode.ModeSpec, key : String) -> Map[String, Unit] {
  let m = Map([])
  match spec.get(key) {
    Some(Object(o)) =>
      for k, _ in o {
        m[k] = ()
      }
    _ => ()
  }
  m
}

///|
/// Word classes and their styles, in the order the original tests them.
let classes : Array[(String, String)] = [
  ("keywords", "keyword"),
  ("builtin", "builtin"),
  ("timerOps", "def timerOps"),
  ("configOps", "def configOps"),
  ("verdictOps", "def verdictOps"),
  ("portOps", "def portOps"),
  ("sutOps", "def sutOps"),
  ("functionOps", "def functionOps"),
  ("verdictConsts", "string verdictConsts"),
  ("booleanConsts", "string booleanConsts"),
  ("otherConsts", "string otherConsts"),
  ("types", "builtin types"),
  ("visibilityModifiers", "builtin visibilityModifiers"),
  ("templateMatch", "atom templateMatch"),
]

///|
let operator_re : RegExp = RegExp::new("[+\\-*&@=<>!\\/]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\\\:\\?\\.]")

///|
let boundary_re : RegExp = RegExp::new("\\b")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_\\xa1-\\uffff]")

///|
priv struct Conf {
  indent_unit : Int32
  sets : Array[(Map[String, Unit], String)]
  multi_line_strings : Bool
  indent_statements : Bool
  cur_punc : Ref[String?]
}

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
priv struct TtcnState {
  conf : Conf
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : TtcnState) -> String? {
  let conf = state.conf
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" {
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  if punc_re.matches(ch) {
    conf.cur_punc.val = Some(ch)
    return Some("punctuation")
  }
  if ch == "#" {
    stream.skip_to_end()
    return Some("atom preprocessor")
  }
  if ch == "%" {
    ignore(stream.eat_while_re(boundary_re))
    return Some("atom ttcn3Macros")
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
    if ch == "@" {
      if stream.match_str("try") ||
        stream.match_str("catch") ||
        stream.match_str("lazy") {
        return Some("keyword")
      }
    }
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  for entry in conf.sets {
    let (set, style) = entry
    if set.contains(cur) {
      return Some(style)
    }
  }
  Some("variable")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : TtcnState) -> String? {
  match tok {
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          // look if the character after the quote is like the B in
          // '10100010'B
          match stream.peek() {
            Some(a) => {
              let a = @js.to_lower(a)
              if a == "b" || a == "h" || a == "o" {
                ignore(stream.next())
              }
            }
            None => ()
          }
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
fn push_context(state : TtcnState, col : Int32, type_ : String) -> Ctx {
  let mut indent = state.indented
  if state.context.type_ == "statement" {
    indent = state.context.indented
  }
  state.context = {
    indented: indent,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : TtcnState) -> Ctx {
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
impl @mode.ModeState for TtcnState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TtcnState with fn token(self, stream) {
  let state = self
  let conf = self.conf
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
  conf.cur_punc.val = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = conf.cur_punc.val
  if (cur_punc == Some(";") || cur_punc == Some(":") || cur_punc == Some(",")) &&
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
  } else if conf.indent_statements &&
    (
      ((ctx.type_ == "}" || ctx.type_ == "top") && cur_punc != Some(";")) ||
      (ctx.type_ == "statement" && cur_punc == Some("newstatement"))
    ) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ttcn", (config, spec) => {
    let conf : Conf = {
      indent_unit: config.indent_unit,
      sets: classes.map(c => (spec_set(spec, c.0), c.1)),
      multi_line_strings: spec.get_bool("multiLineStrings"),
      indent_statements: !(spec.get("indentStatements") is Some(False)),
      cur_punc: { val: None, },
    }
    @mode.Mode::new(
      "ttcn",
      basecolumn => {
        let st : TtcnState = {
          conf,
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
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("brace") },
    )
  })
  for entry in mime_specs {
    let (mime, text) = entry
    @mode.define_mime(
      mime,
      @mode.ModeSpec::from_json(@json.parse(text) catch { _ => Json::null() }),
    )
  }
  for entry in hint_words {
    let (name, ws) = entry
    let hint = @js.JsVal::array()
    for w in ws {
      hint.push(@js.JsVal::from_string(w))
    }
    @mode.register_helper("hintWords", name, hint)
  }
}

///|
fn init {
  register()
}
