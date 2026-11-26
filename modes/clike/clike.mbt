// C-like mode (port of mode/clike/clike.js): C, C++, Java, C#, Scala,
// Kotlin, GLSL, nesC, Objective-C(++), Squirrel and Ceylon. The mode can be
// extended from JavaScript (as mode/php and mode/dart do) with hook
// functions, which may install JavaScript tokenizers in the state.

///|
using @js {type JsVal, type RegExp}

///|
fn re(s : String, flags~ : String = "") -> RegExp {
  RegExp::new(s, flags~)
}

///|
priv struct Ctx {
  indented : Int32
  column : Int32
  type_ : String
  info : String?
  /// null (None), false or true
  mut align : Bool?
  prev : Ctx?
}

///|
fn Ctx::to_json(self : Ctx) -> Json {
  let o : Map[String, Json] = {
    "indented": Json::number(self.indented.to_double()),
    "column": Json::number(self.column.to_double()),
    "type": Json::string(self.type_),
    "info": match self.info {
      Some(s) => Json::string(s)
      None => Json::null()
    },
    "align": match self.align {
      Some(b) => Json::boolean(b)
      None => Json::null()
    },
    "prev": match self.prev {
      Some(p) => p.to_json()
      None => Json::null()
    },
  }
  Json::object(o)
}

///|
priv enum Words {
  Set(Map[String, Unit])
  Pred((String) -> Bool)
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
fn no_words() -> Words {
  Set(Map([]))
}

///|
fn Words::contains(self : Words, w : String) -> Bool {
  match self {
    Set(m) => m.contains(w)
    Pred(f) => f(w)
    Foreign(f) =>
      if f.is_function() {
        f.call1(JsVal::from_string(w)).truthy()
      } else {
        prop_is_enumerable(f, w)
      }
  }
}

///|
extern "js" fn prop_is_enumerable(o : JsVal, k : String) -> Bool = "(o, k) => Object.prototype.propertyIsEnumerable.call(o, k)"

///|
fn Words::list(self : Words) -> Array[String] {
  match self {
    Set(m) => m.keys().collect()
    _ => []
  }
}

///|
/// The tokenizers that can be installed in `state.tokenize`.
priv enum Tok {
  Str(String)
  Comment
  RawString
  AtString
  TripleString
  NestedComment(Int32)
  KotlinString(Bool)
  CeylonString(String)
  CppLine
  /// PHP strings: closing delimiter, whether `$` interpolation applies.
  PhpString(String, Bool)
  /// PHP interpolated array/object access: sequence kind (0 = array,
  /// 1 = object), step, closing delimiter, escapes.
  PhpSeq(Int32, Int32, String, Bool)
  /// Dart strings: quote, raw, triple-quoted.
  DartString(String, Bool, Bool)
  DartInterpolation
  DartInterpolationIdentifier
  ForeignTok(JsVal)
}

///|
/// Hooks. A character hook's result `None` means "not handled" (false in
/// the original), `Some(style)` a token. A token hook's `None` keeps the
/// style.
priv struct Hooks {
  chars : Map[String, (@mode.StringStream, CState) -> String??]
  token : ((@mode.StringStream, CState, String?) -> String??)?
  indent : ((CState, Ctx, String, Int32) -> Int32?)?
}

///|
priv struct Conf {
  indent_unit : Int32
  statement_indent_unit : Int32
  dont_align_calls : Bool
  keywords : Words
  types : Words
  builtin : Words
  block_keywords : Words
  def_keywords : Words
  atoms : Words
  hooks : Hooks
  multi_line_strings : Bool
  indent_statements : Bool
  namespace_separator : String?
  is_punctuation_char : RegExp
  number_start : RegExp
  number : RegExp
  is_operator_char : RegExp
  is_identifier_char : RegExp
  is_reserved_identifier : ((String) -> Bool)?
  type_first_definitions : Bool
  style_defs : Bool
  allman_indentation : Bool
  dont_indent_statements : RegExp?
  mut cur_punc : String?
  mut is_def_keyword : Bool
}

///|
priv struct CState {
  conf : Conf
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
  mut prev_token : String?
  mut type_at_end_of_line : Bool
  mut cpp11_raw_string_delim : String
  /// PHP's stack of (string delimiter, brace depth) pairs.
  tok_stack : Array[(String, Int32)]
  /// Dart's stack of tokenizers to resume after string interpolations.
  interpolation_stack : Array[Tok?]
  /// Properties set by JavaScript hooks (e.g. PHP's `tokStack`).
  mut extra : JsVal?
}

///|
fn push_context(
  state : CState,
  col : Int32,
  type_ : String,
  info? : String,
) -> Ctx {
  let mut indent = state.indented
  if state.context.type_ == "statement" && type_ != "statement" {
    indent = state.context.indented
  }
  state.context = {
    indented: indent,
    column: col,
    type_,
    info,
    align: None,
    prev: Some(state.context),
  }
  state.context
}

///|
fn pop_context(state : CState) -> Ctx {
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  // The top context is never popped by well-formed callers; keep it.
  match state.context.prev {
    Some(p) => state.context = p
    None => ()
  }
  state.context
}

///|
let type_before_re : RegExp = re("\\S(?:[^- ]>|[*\\]])\\s*$|\\*$")

///|
fn type_before(
  stream : @mode.StringStream,
  state : CState,
  pos : Int32,
) -> Bool {
  if state.prev_token == Some("variable") || state.prev_token == Some("type") {
    return true
  }
  if type_before_re.matches(@js.str_slice(stream.string, 0, pos)) {
    return true
  }
  if state.type_at_end_of_line && stream.column() == stream.indentation() {
    return true
  }
  false
}

///|
fn is_top_scope(context : Ctx?) -> Bool {
  let mut c = context
  while true {
    match c {
      None => return true
      Some(ctx) => {
        if ctx.type_ == "top" {
          return true
        }
        if ctx.type_ == "}" &&
          (match ctx.prev {
            Some(p) => p.info != Some("namespace")
            None => true
          }) {
          return false
        }
        c = ctx.prev
      }
    }
  }
  true
}

///|
fn token_base(stream : @mode.StringStream, state : CState) -> String? {
  let conf = state.conf
  let ch = stream.next().unwrap_or("")
  match conf.hooks.chars.get(ch) {
    Some(hook) =>
      match hook(stream, state) {
        Some(result) => return result
        None => ()
      }
    None => ()
  }
  if ch == "\"" || ch == "'" {
    state.tokenize = Some(Str(ch))
    return run_tok(Str(ch), stream, state)
  }
  if conf.number_start.matches(ch) {
    stream.back_up(1)
    if stream.matches(conf.number) {
      return Some("number")
    }
    ignore(stream.next())
  }
  if conf.is_punctuation_char.matches(ch) {
    conf.cur_punc = Some(ch)
    return None
  }
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize = Some(Comment)
      return token_comment(stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if conf.is_operator_char.matches(ch) {
    while !stream.matches(comment_start_re, consume=false) &&
          stream.eat_re(conf.is_operator_char) is Some(_) {

    }
    return Some("operator")
  }
  ignore(stream.eat_while_re(conf.is_identifier_char))
  match conf.namespace_separator {
    Some(sep) =>
      while stream.match_str(sep) {
        ignore(stream.eat_while_re(conf.is_identifier_char))
      }
    None => ()
  }
  let cur = stream.current()
  if conf.keywords.contains(cur) {
    if conf.block_keywords.contains(cur) {
      conf.cur_punc = Some("newstatement")
    }
    if conf.def_keywords.contains(cur) {
      conf.is_def_keyword = true
    }
    return Some("keyword")
  }
  if conf.types.contains(cur) {
    return Some("type")
  }
  if conf.builtin.contains(cur) ||
    (match conf.is_reserved_identifier {
      Some(f) => f(cur)
      None => false
    }) {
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
let comment_start_re : RegExp = re("^\\/[\\/*]")

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  state : CState,
) -> String? {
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

///|
fn token_comment(stream : @mode.StringStream, state : CState) -> String? {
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

///|
fn run_tok(tok : Tok, stream : @mode.StringStream, state : CState) -> String? {
  match tok {
    Str(q) => token_string(q, stream, state)
    Comment => token_comment(stream, state)
    RawString => token_raw_string(stream, state)
    AtString => token_at_string(stream, state)
    TripleString => token_triple_string(stream, state)
    NestedComment(depth) => token_nested_comment(depth, stream, state)
    KotlinString(triple) => token_kotlin_string(triple, stream, state)
    CeylonString(ty) => token_ceylon_string(ty, stream, state)
    CppLine => cpp_hook(stream, state).unwrap_or(None)
    PhpString(closing, escapes) => php_string(stream, state, closing, escapes)
    DartString(quote, raw, triple) =>
      dart_string_helper(quote, raw, triple, stream, state)
    DartInterpolation => dart_interpolation(stream, state)
    DartInterpolationIdentifier => dart_interpolation_identifier(stream, state)
    PhpSeq(kind, step, closing, escapes) =>
      php_match_sequence(kind, step, closing, escapes, stream, state)
    ForeignTok(f) => style_of_js(@mode.call_foreign(f, stream, state, []))
  }
}

///|
fn style_of_js(v : JsVal) -> String? {
  if v.is_nullish() || (v.is_bool() && !v.as_bool()) {
    None
  } else {
    Some(v.as_string())
  }
}

///|
let eol_comment_re : RegExp = re("^\\s*(?:\\/\\/.*)?$")

///|
let def_paren_re : RegExp = re("^\\s*\\(")

///|
fn maybe_eol(stream : @mode.StringStream, state : CState) -> Unit {
  if state.conf.type_first_definitions &&
    stream.eol() &&
    is_top_scope(Some(state.context)) {
    state.type_at_end_of_line = type_before(stream, state, stream.pos)
  }
}

///|
impl @mode.ModeState for CState with fn copy(self) {
  {
    ..self,
    tok_stack: self.tok_stack.copy(),
    interpolation_stack: self.interpolation_stack.copy(),
    extra: match self.extra {
      Some(e) => Some(@js.copy_props(e))
      None => None
    },
  }
}

///|
impl @mode.ModeState for CState with fn token(self, stream) {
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
    maybe_eol(stream, state)
    return None
  }
  conf.cur_punc = None
  conf.is_def_keyword = false
  let mut style = match state.tokenize {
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
  if cur_punc == Some(";") ||
    cur_punc == Some(":") ||
    (cur_punc == Some(",") && stream.matches(eol_comment_re, consume=false)) {
    while state.context.type_ == "statement" {
      ignore(pop_context(state))
    }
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
    ignore(
      push_context(state, stream.column(), "statement", info=stream.current()),
    )
  }
  if style == Some("variable") &&
    (
      state.prev_token == Some("def") ||
      (
        conf.type_first_definitions &&
        type_before(stream, state, stream.start) &&
        is_top_scope(Some(state.context)) &&
        stream.matches(def_paren_re, consume=false)
      )
    ) {
    style = Some("def")
  }
  match conf.hooks.token {
    Some(hook) =>
      match hook(stream, state, style) {
        Some(result) => style = result
        None => ()
      }
    None => ()
  }
  if style == Some("def") && !conf.style_defs {
    style = Some("variable")
  }
  state.start_of_line = false
  state.prev_token = if conf.is_def_keyword {
    Some("def")
  } else {
    match style {
      Some(s) if s != "" => Some(s)
      _ => conf.cur_punc
    }
  }
  maybe_eol(stream, state)
  style
}

///|
let case_default_re : RegExp = re("^(?:case|default)\\b")

///|
impl @mode.ModeState for CState with fn indent(self, text_after, _line) {
  let state = self
  let conf = self.conf
  if state.tokenize is Some(_) ||
    (state.type_at_end_of_line && is_top_scope(Some(state.context))) {
    return None
  }
  let mut ctx = state.context
  let first_char = @js.str_char_at(text_after, 0)
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" && first_char == "}" {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  match conf.dont_indent_statements {
    Some(dis) =>
      while ctx.type_ == "statement" && dis.matches(ctx.info.unwrap_or("null")) {
        ctx = ctx.prev.unwrap_or(ctx)
      }
    None => ()
  }
  match conf.hooks.indent {
    Some(hook) =>
      match hook(state, ctx, text_after, conf.indent_unit) {
        Some(n) => return Some(n)
        None => ()
      }
    None => ()
  }
  let switch_block = match ctx.prev {
    Some(p) => p.info == Some("switch")
    None => false
  }
  if conf.allman_indentation && (first_char == "{" || first_char == "(") {
    while ctx.type_ != "top" && ctx.type_ != "}" {
      ctx = ctx.prev.unwrap_or(ctx)
    }
    return Some(ctx.indented)
  }
  if ctx.type_ == "statement" {
    return Some(
      ctx.indented +
      (if first_char == "{" { 0 } else { conf.statement_indent_unit }),
    )
  }
  if ctx.align == Some(true) && (!conf.dont_align_calls || ctx.type_ != ")") {
    return Some(ctx.column + (if closing { 0 } else { 1 }))
  }
  if ctx.type_ == ")" && !closing {
    return Some(ctx.indented + conf.statement_indent_unit)
  }
  Some(
    ctx.indented +
    (if closing { 0 } else { conf.indent_unit }) +
    (if !closing && switch_block && !case_default_re.matches(text_after) {
      conf.indent_unit
    } else {
      0
    }),
  )
}

///|
impl @mode.ModeState for CState with fn get(self, key) {
  match key {
    "tokenize" =>
      match self.tokenize {
        None => Json::null()
        Some(_) => Json::string("tokenize")
      }
    "context" => self.context.to_json()
    "indented" => Json::number(self.indented.to_double())
    "startOfLine" => Json::boolean(self.start_of_line)
    "prevToken" =>
      match self.prev_token {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    "typeAtEndOfLine" => Json::boolean(self.type_at_end_of_line)
    "cpp11RawStringDelim" => Json::string(self.cpp11_raw_string_delim)
    "tokStack" => {
      let a = []
      for e in self.tok_stack {
        a.push(Json::string(e.0))
        a.push(Json::number(e.1.to_double()))
      }
      Json::array(a)
    }
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for CState with fn set(self, key, value) {
  match (key, value) {
    ("indented", Number(n, ..)) => self.indented = n.to_int()
    ("startOfLine", True) => self.start_of_line = true
    ("startOfLine", False) => self.start_of_line = false
    ("prevToken", String(s)) => self.prev_token = Some(s)
    ("prevToken", Null) => self.prev_token = None
    ("typeAtEndOfLine", v) => self.type_at_end_of_line = v is True
    ("cpp11RawStringDelim", String(s)) => self.cpp11_raw_string_delim = s
    _ => ()
  }
}

///|
let native_keys : Array[String] = [
  "context", "indented", "startOfLine", "prevToken", "typeAtEndOfLine", "cpp11RawStringDelim",
]

///|
impl @mode.ModeState for CState with fn get_foreign(self, key) {
  if key == "tokenize" {
    return match self.tokenize {
      Some(ForeignTok(f)) => Some(f)
      _ => None
    }
  }
  if native_keys.contains(key) {
    return None
  }
  match self.extra {
    Some(e) => Some(e.get(key))
    None => Some(JsVal::undefined())
  }
}

///|
impl @mode.ModeState for CState with fn set_foreign(self, key, value) {
  if key == "tokenize" {
    self.tokenize = if value.is_function() {
      Some(ForeignTok(value))
    } else {
      None
    }
    return true
  }
  if native_keys.contains(key) {
    return false
  }
  let e = match self.extra {
    Some(e) => e
    None => {
      let e = JsVal::object()
      self.extra = Some(e)
      e
    }
  }
  e.set(key, value)
  true
}
