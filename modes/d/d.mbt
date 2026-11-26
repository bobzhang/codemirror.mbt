// D mode (port of mode/d/d.js).

///|
using @js {type RegExp, type JsVal}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
priv enum Words {
  Set(Map[String, Unit])
  Foreign(JsVal)
}

///|
fn words(s : String) -> Words {
  let m : Map[String, Unit] = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  Set(m)
}

///|
fn Words::contains(self : Words, w : String) -> Bool {
  match self {
    Set(m) => m.contains(w)
    Foreign(o) => prop_is_enumerable(o, w)
  }
}

///|
extern "js" fn prop_is_enumerable(o : JsVal, k : String) -> Bool = "(o, k) => Object.prototype.propertyIsEnumerable.call(o, k)"

///|
let block_keywords_str : String = "body catch class do else enum for foreach foreach_reverse if in interface mixin " +
  "out scope struct switch try union unittest version while with"

///|
let d_keywords : String = "abstract alias align asm assert auto break case cast cdouble cent cfloat const continue " +
  "debug default delegate delete deprecated export extern final finally function goto immutable " +
  "import inout invariant is lazy macro module new nothrow override package pragma private " +
  "protected public pure ref return shared short static super synchronized template this " +
  "throw typedef typeid typeof volatile __FILE__ __LINE__ __gshared __traits __vector __parameters " +
  block_keywords_str

///|
let d_builtin : String = "bool byte char creal dchar double float idouble ifloat int ireal long real short ubyte " +
  "ucent uint ulong ushort wchar wstring void size_t sizediff_t"

///|
let d_atoms : String = "exit failure success true false null"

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
  NestedComment
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent_unit : Int32
  keywords : Words
  builtin : Words
  block_keywords : Words
  atoms : Words
  hooks : Map[String, (@mode.StringStream, DState) -> String??]
  multi_line_strings : Bool
  mut cur_punc : String?
}

///|
priv struct DState {
  conf : Conf
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
let operator_re : RegExp = re("[+\\-*&%=<>!?|\\/]")

///|
let punc_re : RegExp = re("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let digit_re : RegExp = re("\\d")

///|
let number_re : RegExp = re("[\\w\\.]")

///|
let ident_re : RegExp = re("[\\w\\$_\\xa1-\\uffff]")

///|
let meta_re : RegExp = re("[\\w\\$_]")

///|
fn token_base(stream : @mode.StringStream, state : DState) -> String? {
  let conf = state.conf
  let ch = stream.next().unwrap_or("")
  match conf.hooks.get(ch) {
    Some(h) =>
      match h(stream, state) {
        Some(r) => return r
        None => ()
      }
    None => ()
  }
  if ch == "\"" || ch == "'" || ch == "`" {
    state.tokenize = Some(Str(ch))
    return run_tok(Str(ch), stream, state)
  }
  if punc_re.matches(ch) {
    conf.cur_punc = Some(ch)
    return None
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if ch == "/" {
    if stream.eat("+") is Some(_) {
      state.tokenize = Some(NestedComment)
      return token_comment("+", stream, state)
    }
    if stream.eat("*") is Some(_) {
      state.tokenize = Some(Comment)
      return token_comment("*", stream, state)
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
  let cur = stream.current()
  if conf.keywords.contains(cur) {
    if conf.block_keywords.contains(cur) {
      conf.cur_punc = Some("newstatement")
    }
    return Some("keyword")
  }
  if conf.builtin.contains(cur) {
    if conf.block_keywords.contains(cur) {
      conf.cur_punc = Some("newstatement")
    }
    return Some("builtin")
  }
  if conf.atoms.contains(cur) {
    return Some("atom")
  }
  Some("variable")
}

///|
fn run_tok(tok : Tok, stream : @mode.StringStream, state : DState) -> String? {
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
    Comment => token_comment("*", stream, state)
    NestedComment => token_comment("+", stream, state)
  }
}

///|
fn token_comment(
  end_char : String,
  stream : @mode.StringStream,
  state : DState,
) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if ch == "/" && maybe_end {
      state.tokenize = None
      break
    }
    maybe_end = ch == end_char
  }
  Some("comment")
}

///|
fn push_context(state : DState, col : Int32, type_ : String) -> Ctx {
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
fn pop_context(state : DState) -> Ctx {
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
impl @mode.ModeState for DState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for DState with fn token(self, stream) {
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
  conf.cur_punc = None
  let style = match state.tokenize {
    Some(t) => run_tok(t, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") || style == Some("meta") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = conf.cur_punc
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
  } else if ((ctx.type_ == "}" || ctx.type_ == "top") && cur_punc != Some(";")) ||
    (ctx.type_ == "statement" && cur_punc == Some("newstatement")) {
    ignore(push_context(state, stream.column(), "statement"))
  }
  state.start_of_line = false
  style
}

///|
impl @mode.ModeState for DState with fn indent(self, text_after, _line) {
  if self.tokenize is Some(_) {
    return None
  }
  let conf = self.conf
  let mut ctx = self.context
  let first_char = @js.str_char_at(text_after, 0)
  if ctx.type_ == "statement" && first_char == "}" {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" {
    Some(
      ctx.indented +
      (if first_char == "{" { 0 } else { conf.statement_indent_unit }),
    )
  } else if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { conf.indent_unit }))
  }
}

///|
impl @mode.ModeState for DState with fn get(self, key) {
  match key {
    "indented" => Json::number(self.indented.to_double())
    "startOfLine" => Json::boolean(self.start_of_line)
    "tokenize" =>
      if self.tokenize is None {
        Json::null()
      } else {
        Json::string("tokenize")
      }
    _ => Json::null()
  }
}

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> Words? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) => Some(Foreign(v))
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(Set(m))
        }
      }
    _ => None
  }
}

///|
fn foreign_hooks(
  spec : @mode.ModeSpec,
) -> Map[String, (@mode.StringStream, DState) -> String??]? {
  guard spec.get("hooks") is Some(j) else { return None }
  guard @mode.foreign_value(j) is Some(obj) else { return None }
  let hooks : Map[String, (@mode.StringStream, DState) -> String??] = Map([])
  for k in obj.keys() {
    let f = obj.get(k)
    if f.is_function() {
      hooks[k] = (stream, state) => {
        let r = @mode.call_foreign(f, stream, state, [])
        if r.is_bool() && !r.as_bool() {
          None
        } else if r.is_nullish() {
          Some(None)
        } else {
          Some(Some(r.as_string()))
        }
      }
    }
  }
  Some(hooks)
}

///|
pub fn d_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let is_d = spec.get_string("dialect") == Some("d")
  let empty = () => Words::Set(Map([]))
  let default_hooks : Map[String, (@mode.StringStream, DState) -> String??] = if is_d {
    {
      "@": (stream, _state) => {
        ignore(stream.eat_while_re(meta_re))
        Some(Some("meta"))
      },
    }
  } else {
    Map([])
  }
  let indent_unit = config.indent_unit
  let conf : Conf = {
    indent_unit,
    statement_indent_unit: match spec.get_int("statementIndentUnit") {
      Some(n) if n != 0 => n
      _ => indent_unit
    },
    keywords: spec_words(spec, "keywords").unwrap_or(
      if is_d {
        words(d_keywords)
      } else {
        empty()
      },
    ),
    builtin: spec_words(spec, "builtin").unwrap_or(
      if is_d {
        words(d_builtin)
      } else {
        empty()
      },
    ),
    block_keywords: spec_words(spec, "blockKeywords").unwrap_or(
      if is_d {
        words(block_keywords_str)
      } else {
        empty()
      },
    ),
    atoms: spec_words(spec, "atoms").unwrap_or(
      if is_d {
        words(d_atoms)
      } else {
        empty()
      },
    ),
    hooks: foreign_hooks(spec).unwrap_or(default_hooks),
    multi_line_strings: spec.get_bool("multiLineStrings"),
    cur_punc: None,
  }
  @mode.Mode::new(
    "d",
    basecolumn => {
      let st : DState = {
        conf,
        tokenize: None,
        context: {
          indented: basecolumn - indent_unit,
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
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment="//",
    props={ "fold": Json::string("brace") },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("d", d_mode)
  @mode.define_mime("text/x-d", {
    name: "d",
    options: { "dialect": Json::string("d") },
  })
}

///|
fn init {
  register()
}
