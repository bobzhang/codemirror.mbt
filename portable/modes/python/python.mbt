// Python highlighting, formatting strings and indentation from CodeMirror 5.

///|
priv enum Tok {
  Base
  Str(String, Bool, Tok)
  FmtStr(String, Bool, Tok)
  Nested(Int32, Tok)
}

///|
#derive(Eq)
priv enum ScopeKind {
  Suite
  Bracket(UInt16, Int32?)
}

///|
priv struct Scope {
  offset : Int32
  kind : ScopeKind
}

///|
struct State {
  conf : Config
  mut tokenize : Tok
  scopes : Array[Scope]
  mut indent : Int32
  mut last_token : String?
  mut lambda : Bool
  mut dedent : Bool
  mut error_token : Bool
  mut beginning_of_line : Bool
}

///|
fn top(st : State) -> Scope {
  st.scopes[st.scopes.length() - 1]
}

///|
fn str_concat(style : String?, extra : String) -> String {
  style.unwrap_or("null") + extra
}

///|
fn token_base(stream : Stream, st : State) -> String? {
  let sol = stream.sol() && st.last_token != Some("\\")
  if sol {
    st.indent = (stream.indentation)()
  }
  // Handle scope changes
  if sol && top(st).kind == Suite {
    let scope_offset = top(st).offset
    if stream.eat_space() {
      let line_offset = (stream.indentation)()
      if line_offset > scope_offset {
        push_py_scope(st)
      } else if line_offset < scope_offset &&
        dedent(stream, st) &&
        stream.line.get(stream.pos) != Some('#') {
        st.error_token = true
      }
      return None
    } else {
      let style = token_base_inner(stream, st, false)
      if scope_offset > 0 && dedent(stream, st) {
        return Some(str_concat(style, " error"))
      }
      return style
    }
  }
  token_base_inner(stream, st, false)
}

///|
fn token_base_inner(stream : Stream, st : State, in_format : Bool) -> String? {
  let conf = st.conf
  if stream.eat_space() {
    return None
  }
  let pos = stream.suffix_start()
  if !in_format && stream.line.get(pos) == Some('#') {
    let end = @lexer.take_while(stream.line, pos + 1, c => {
      !(c is ('\n' | '\r' | '\u{2028}' | '\u{2029}'))
    })
    stream.pos += end - pos
    return Some("comment")
  }
  if stream.number() {
    return Some("number")
  }
  if stream.open_string(conf.py3) {
    st.tokenize = string_factory(stream.current(), st.tokenize)
    return run_tokenizer(stream, st)
  }
  for op in conf.operators {
    if stream.matches(op) {
      return Some("operator")
    }
  }
  if stream.matches(conf.delimiters) {
    return Some("punctuation")
  }
  if st.last_token == Some(".") && stream.matches(conf.identifiers) {
    return Some("property")
  }
  if stream.matches(conf.keywords) || stream.matches(word_operators) {
    return Some("keyword")
  }
  if stream.matches(conf.builtins) {
    return Some("builtin")
  }
  if stream.matches(self_names) {
    return Some("variable-2")
  }
  if stream.matches(conf.identifiers) {
    return Some(
      if st.last_token is Some("def" | "class") {
        "def"
      } else {
        "variable"
      },
    )
  }
  stream.advance()
  if in_format {
    None
  } else {
    Some("error")
  }
}

///|
fn token_nested(
  depth : Int32,
  str_tok : Tok,
  stream : Stream,
  st : State,
) -> String? {
  let inner = token_base_inner(stream, st, true)
  if inner == Some("punctuation") {
    if stream.current() == "{" {
      st.tokenize = Nested(depth + 1, str_tok)
    } else if stream.current() == "}" {
      st.tokenize = if depth > 1 { Nested(depth - 1, str_tok) } else { str_tok }
    }
  }
  inner
}

///|
fn run_tokenizer(stream : Stream, st : State) -> String? {
  match st.tokenize {
    Base => token_base(stream, st)
    Str(d, single, outer) => token_string(d, single, outer, stream, st, false)
    FmtStr(d, single, outer) => token_string(d, single, outer, stream, st, true)
    Nested(depth, str_tok) => token_nested(depth, str_tok, stream, st)
  }
}

///|
fn push_py_scope(st : State) -> Unit {
  while top(st).kind != Suite {
    st.scopes.pop() |> ignore
  }
  st.scopes.push({ offset: top(st).offset + st.conf.indent_unit, kind: Suite, })
}

///|
/// Test the remaining suffix for optional whitespace and opening brackets followed by a comment or EOL.
fn line_tail(stream : Stream, allow_brackets : Bool) -> Bool {
  let pos = stream.suffix_start()
  let end = @lexer.take_while(stream.line, pos, c => {
    @tokenizer.is_space(c) || (allow_brackets && c is ('[' | '{' | '('))
  })
  end == stream.line.length() || stream.line[end] == '#'
}

///|
fn push_bracket_scope(stream : Stream, st : State, closer : UInt16) -> Unit {
  let align = match stream.column {
    Some(column) if !line_tail(stream, true) => Some(column() + 1)
    _ => None
  }
  st.scopes.push({
    offset: st.indent + st.conf.hanging_indent,
    kind: Bracket(closer, align),
  })
}

///|
fn dedent(stream : Stream, st : State) -> Bool {
  let indented = (stream.indentation)()
  while st.scopes.length() > 1 && top(st).offset > indented {
    if top(st).kind != Suite {
      return true
    }
    st.scopes.pop() |> ignore
  }
  top(st).offset != indented
}

///|
fn token_lexer(stream : Stream, st : State) -> String? {
  let conf = st.conf
  if stream.sol() {
    st.beginning_of_line = true
    st.dedent = false
  }
  let mut style = run_tokenizer(stream, st)
  let current = stream.current()
  // Handle decorators
  if st.beginning_of_line && current == "@" {
    return if stream.matches(conf.identifiers, consume=false) {
      Some("meta")
    } else if conf.py3 {
      Some("operator")
    } else {
      Some("error")
    }
  }
  if @tokenizer.whitespace_end(current, 0) < current.length() {
    st.beginning_of_line = false
  }
  if (style == Some("variable") || style == Some("builtin")) &&
    st.last_token == Some("meta") {
    style = Some("meta")
  }
  // Handle scope changes.
  if current == "pass" || current == "return" {
    st.dedent = true
  }
  if current == "lambda" {
    st.lambda = true
  }
  if current == ":" &&
    !st.lambda &&
    top(st).kind == Suite &&
    line_tail(stream, false) {
    push_py_scope(st)
  }
  if current.length() == 1 &&
    !(style is Some(s) && (s.contains("string") || s.contains("comment"))) {
    let open = "[({".find_code_unit(current[0])
    if open is Some(i) {
      push_bracket_scope(stream, st, "])}"[i])
    }
    let close = "])}".contains_code_unit(current[0])
    if close {
      if top(st).kind is Bracket(closer, _) && current[0] == closer {
        st.indent = st.scopes.pop().unwrap().offset - conf.hanging_indent
      } else {
        return Some("error")
      }
    }
  }
  if st.dedent &&
    stream.eol() &&
    top(st).kind == Suite &&
    st.scopes.length() > 1 {
    st.scopes.pop() |> ignore
  }
  style
}

///|
fn State::read(self : State, stream : Stream) -> String? {
  let add_err = self.error_token
  if add_err {
    self.error_token = false
  }
  let mut style = token_lexer(stream, self)
  match style {
    Some(s) if s != "comment" =>
      self.last_token = Some(
        if s == "keyword" || s == "punctuation" {
          stream.current()
        } else {
          s
        },
      )
    _ => ()
  }
  if style == Some("punctuation") {
    style = None
  }
  if stream.eol() && self.lambda {
    self.lambda = false
  }
  if add_err {
    Some(str_concat(style, " error"))
  } else {
    style
  }
}

///|
fn State::from_config(conf : Config, base : Int32) -> State {
  {
    conf,
    tokenize: Base,
    scopes: [{ offset: base, kind: Suite, }],
    indent: base,
    last_token: None,
    lambda: false,
    dedent: false,
    error_token: false,
    beginning_of_line: false,
  }
}

///|
/// Start a Python 2, Python 3, or Cython document. Python 3 is the default.
/// The hanging indentation defaults to the indentation unit.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  dialect~ : Dialect = Python3,
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  hanging_indent? : Int32,
  single_line_string_errors~ : Bool = false,
) -> State {
  State::from_config(
    Config::standard(
      dialect,
      indent_unit,
      hanging_indent.unwrap_or(indent_unit),
      single_line_string_errors,
    ),
    base,
  )
}

///|
/// Tokenize one line, retaining Python indentation, bracket and f-string state.
/// Tabs expand to eight columns by default.
///
/// ```mbt check
/// test {
///   let s = @python.State::new(indent_unit=4)
///   assert_eq(s.tokenize_line("if x:")[0].style, Some("keyword"))
///   assert_eq(s.tokenize_line("    return x")[1].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(
    line,
    self.line_reader(@tokenizer.Line::new(line, tab_size~)),
  ).collect()
}

///|
/// Read a Python token at a UTF-16 offset on an immutable source line.
/// Embedded modes can enter after their own prefix and keep document state.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let line = source.text
  let stream : Stream = {
    line,
    start: 0,
    pos: 0,
    line_start: source.start,
    width: @tokenizer.scalar_width,
    slice: (start, end) => @lexer.scalar_slice(line, start, end),
    indentation: () => source.indentation(),
    column: None,
  }
  pos => {
    stream.pos = pos
    stream.start = pos
    let style = self.read(stream)
    (stream.pos, style)
  }
}

///|
/// Highlight a document into line-relative, scalar-aligned UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @python.tokenize("cdef int x", dialect=Cython)[0][0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = Python3,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
