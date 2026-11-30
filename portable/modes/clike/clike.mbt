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
priv enum Words {
  Set(Map[String, Unit])
  Pred((String) -> Bool)
}

///|
fn words(s : String) -> Words {
  let m : Map[String, Unit] = Map([])
  for w in s.split(" ") {
    m[w.to_owned()] = ()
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
  External
}

///|
/// Hooks. A character hook's result `None` means "not handled" (false in
/// the original), `Some(style)` a token. A token hook's `None` keeps the
/// style.
priv struct Hooks {
  chars : Map[String, (Cursor, State) -> String??]
  token : ((Cursor, State, String?) -> String??)?
  indent : ((State, Ctx, String, Int32) -> Int32?)?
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
  is_punctuation_char : UnitRule
  number_start : UnitRule
  number : Matcher
  is_operator_char : UnitRule
  is_identifier_char : UnitRule
  is_reserved_identifier : ((String) -> Bool)?
  type_first_definitions : Bool
  style_defs : Bool
  allman_indentation : Bool
  dont_indent_statements : ((String) -> Bool)?
  mut cur_punc : String?
  mut is_def_keyword : Bool
}

///|
pub struct State {
  priv conf : Conf
  priv ceylon_resume : Ref[Tok?]
  priv mut tokenize : Tok?
  priv mut context : Ctx
  priv mut indented : Int32
  priv mut start_of_line : Bool
  priv mut prev_token : String?
  priv mut type_at_end_of_line : Bool
  priv mut cpp11_raw_string_delim : String
  /// PHP's stack of (string delimiter, brace depth) pairs.
  priv tok_stack : Array[(String, Int32)]
  /// Dart's stack of tokenizers to resume after string interpolations.
  priv interpolation_stack : Array[Tok?]
}

///|
fn push_context(
  state : State,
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
fn pop_context(state : State) -> Ctx {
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
fn type_before(stream : Cursor, state : State, pos : Int32) -> Bool {
  if state.prev_token == Some("variable") || state.prev_token == Some("type") {
    return true
  }
  let physical = stream.physical
  let end = @lexer.token_view(physical, pos, pos).start_offset()
  if type_prefix(physical.data(), end, stream.whitespace_start) {
    return true
  }
  if state.type_at_end_of_line && (stream.column)() == (stream.indentation)() {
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
fn token_base(stream : Cursor, state : State) -> String? {
  let conf = state.conf
  let first = stream.pos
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
  if (conf.number_start)(stream.line, first) {
    stream.back_up(1)
    let offset = slice_index(stream.line, stream.pos)
    if (conf.number)(stream.line, offset) is Some(n) &&
      n >= stream.min_number_length &&
      n <= stream.line.length() - offset {
      stream.pos += n
      return Some("number")
    }
    ignore(stream.next())
  }
  if (conf.is_punctuation_char)(stream.line, first) {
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
  if (conf.is_operator_char)(stream.line, first) {
    while !stream.matches(comment_start, consume=false) &&
          stream.eat_if(conf.is_operator_char) is Some(_) {

    }
    return Some("operator")
  }
  ignore(stream.eat_while(conf.is_identifier_char))
  match conf.namespace_separator {
    Some(sep) =>
      while !sep.is_empty() && stream.match_str(sep) {
        ignore(stream.eat_while(conf.is_identifier_char))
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
fn token_string(quote : String, stream : Cursor, state : State) -> String? {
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
fn token_comment(stream : Cursor, state : State) -> String? {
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
fn run_tok(tok : Tok, stream : Cursor, state : State) -> String? {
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
    External =>
      match stream.dispatch(Resume) {
        Some(style) => style
        None => {
          state.tokenize = None
          token_base(stream, state)
        }
      }
  }
}

///|
fn maybe_eol(stream : Cursor, state : State) -> Unit {
  if state.conf.type_first_definitions &&
    stream.eol() &&
    is_top_scope(Some(state.context)) {
    state.type_at_end_of_line = type_before(stream, state, stream.pos)
  }
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  let state = self
  let conf = self.conf
  let mut ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = (stream.indentation)()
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
    (
      cur_punc == Some(",") &&
      stream.matches(line_end_or_comment, consume=false)
    ) {
    while state.context.type_ == "statement" {
      ignore(pop_context(state))
    }
  } else if cur_punc == Some("{") {
    ignore(push_context(state, (stream.column)(), "}"))
  } else if cur_punc == Some("[") {
    ignore(push_context(state, (stream.column)(), "]"))
  } else if cur_punc == Some("(") {
    ignore(push_context(state, (stream.column)(), ")"))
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
      push_context(state, (stream.column)(), "statement", info=stream.current()),
    )
  }
  if style == Some("variable") &&
    (
      state.prev_token == Some("def") ||
      (
        conf.type_first_definitions &&
        type_before(stream, state, stream.start) &&
        is_top_scope(Some(state.context)) &&
        stream.matches(opening_paren_after_space, consume=false)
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
/// CodeMirror's indentation hint for the text following the cursor. A missing
/// hint delegates indentation to the editor.
pub fn State::indent_hint(self : State, text_after : String) -> Int32? {
  let state = self
  let conf = self.conf
  if state.tokenize is Some(_) ||
    (state.type_at_end_of_line && is_top_scope(Some(state.context))) {
    return None
  }
  let mut ctx = state.context
  let first_char = first_text(text_after)
  let closing = first_char == ctx.type_
  if ctx.type_ == "statement" && first_char == "}" {
    ctx = ctx.prev.unwrap_or(ctx)
  }
  match conf.dont_indent_statements {
    Some(dis) =>
      while ctx.type_ == "statement" && dis(ctx.info.unwrap_or("null")) {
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
    (if !closing && switch_block && !case_or_default(text_after) {
      conf.indent_unit
    } else {
      0
    }),
  )
}
