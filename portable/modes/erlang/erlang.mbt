///|
priv struct Tok {
  token : String
  column : Int32
  indent : Int32
  type_ : String?
}

///|
struct State {
  indent_unit : Int32
  mut token_stack : Array[Tok]
  mut in_string : Bool
  mut in_atom : Bool
}

///|
fn is_member(element : String, list : Array[String]) -> Bool {
  list.contains(element)
}

///|
fn is_member_opt(element : String?, list : Array[String]) -> Bool {
  match element {
    Some(e) => list.contains(e)
    None => false
  }
}

///|
fn peek_token(state : State, depth : Int32) -> Tok? {
  let len = state.token_stack.length()
  if len < depth {
    None
  } else {
    Some(state.token_stack[len - depth])
  }
}

///|
fn peek_token_str(state : State, depth : Int32) -> String? {
  match peek_token(state, depth) {
    Some(t) => Some(t.token)
    None => None
  }
}

///|
fn rval(state : State, stream : Cursor, type_ : String?) -> String? {
  if !(type_ is Some("comment" | "whitespace")) {
    maybe_drop_pre(state.token_stack, {
      token: stream.current(),
      column: (stream.column)(),
      indent: (stream.indentation)(),
      type_,
    })
    state.token_stack = maybe_drop_post(state.token_stack)
  }
  // map erlang token type to CodeMirror style class
  match type_ {
    Some("atom") => Some("atom")
    Some("attribute") => Some("attribute")
    Some("boolean") => Some("atom")
    Some("builtin") => Some("builtin")
    Some("comment") => Some("comment")
    Some("error") => Some("error")
    Some("fun") => Some("meta")
    Some("function") => Some("tag")
    Some("guard") => Some("property")
    Some("keyword") => Some("keyword")
    Some("macro") => Some("variable-2")
    Some("number") => Some("number")
    Some("operator") => Some("operator")
    Some("record") => Some("bracket")
    Some("string") => Some("string")
    Some("type") => Some("def")
    Some("variable") => Some("variable")
    _ => None
  }
}

///|
fn r(state : State, stream : Cursor, type_ : String) -> String? {
  rval(state, stream, Some(type_))
}

///|
fn maybe_drop_pre(s : Array[Tok], token : Tok) -> Unit {
  let last = s.length() - 1
  if 0 < last && s[last].type_ == Some("record") && token.type_ == Some("dot") {
    ignore(s.pop())
  } else if 0 < last && s[last].type_ == Some("group") {
    ignore(s.pop())
    s.push(token)
  } else {
    s.push(token)
  }
}

///|
fn maybe_drop_post(s : Array[Tok]) -> Array[Tok] {
  if s.length() == 0 {
    return s
  }
  let last = s.length() - 1
  if s[last].type_ == Some("dot") {
    return []
  }
  if last > 1 && s[last].type_ == Some("fun") && s[last - 1].token == "fun" {
    return s[0:last - 1].to_owned()
  }
  match s[last].token {
    "}" => d(s, [("g", ["{"])])
    "]" => d(s, [("i", ["["])])
    ")" => d(s, [("i", ["("])])
    ">>" => d(s, [("i", ["<<"])])
    "end" => d(s, [("i", ["begin", "case", "fun", "if", "receive", "try"])])
    "," =>
      d(s, [("e", ["begin", "try", "when", "->", ",", "(", "[", "{", "<<"])])
    "->" => d(s, [("r", ["when"]), ("m", ["try", "if", "case", "receive"])])
    ";" => d(s, [("E", ["case", "fun", "if", "receive", "try", "when"])])
    "catch" => d(s, [("e", ["try"])])
    "of" => d(s, [("e", ["case"])])
    "after" => d(s, [("e", ["receive", "try"])])
    _ => s
  }
}

///|
/// Descends the stack looking for a token in the given lists, truncating it
/// according to the list's type (see the original for the semantics).
fn d(stack : Array[Tok], tt : Array[(String, Array[String])]) -> Array[Tok] {
  let mut last_type = ""
  for entry in tt {
    let (type_, tokens) = entry
    last_type = type_
    let len = stack.length() - 1
    for i = len - 1; -1 < i; i = i - 1 {
      if is_member(stack[i].token, tokens) {
        let ss = stack[0:i].to_owned()
        match type_ {
          "m" => {
            ss.push(stack[i])
            ss.push(stack[len])
            return ss
          }
          "r" => {
            ss.push(stack[len])
            return ss
          }
          "i" => return ss
          "g" => {
            ss.push({
              token: "group",
              column: 0,
              indent: 0,
              type_: Some("group"),
            })
            return ss
          }
          _ => {
            ss.push(stack[i])
            return ss
          }
        }
      }
    }
  }
  if last_type == "E" {
    []
  } else {
    stack
  }
}

///|
fn get_token_index(
  objs : Array[Tok],
  by_type : Bool,
  propvals : Array[String],
) -> Int32? {
  for i = objs.length() - 1; -1 < i; i = i - 1 {
    let v = if by_type { objs[i].type_ } else { Some(objs[i].token) }
    if is_member_opt(v, propvals) {
      return Some(i)
    }
  }
  None
}

///|
fn get_token(state : State, tokens : Array[String]) -> Tok? {
  let objs = state.token_stack
  match get_token_index(objs, false, tokens) {
    Some(i) => Some(objs[i])
    None => None
  }
}

///|
fn postcomma_token(state : State) -> Tok? {
  let n = state.token_stack.length()
  let objs = state.token_stack[0:if n > 0 { n - 1 } else { 0 }].to_owned()
  match get_token_index(objs, true, ["open_paren"]) {
    Some(i) => Some(objs[i])
    None => None
  }
}

///|
fn default_token(state : State) -> Tok? {
  let objs = state.token_stack
  let stop = get_token_index(objs, true, ["open_paren", "separator", "keyword"])
  let oper = get_token_index(objs, true, ["operator"])
  match (stop, oper) {
    (Some(stop), Some(oper)) if stop < oper => Some(objs[stop + 1])
    (Some(stop), _) => Some(objs[stop])
    _ => None
  }
}

///|
/// Return the same raw indentation hint as the editor for the already-trimmed
/// suffix of the next line. Multiline strings and quoted atoms defer.
pub fn State::indent_hint(state : State, text_after : String) -> Int32? {
  let unit = state.indent_unit
  let word_after = word_after(text_after)
  if state.in_string || state.in_atom {
    return None
  }
  guard peek_token(state, 2) is Some(prev_t) else { return Some(0) }
  let curr_t = peek_token(state, 1).unwrap()
  if curr_t.token == "when" {
    Some(curr_t.column + unit)
  } else if word_after == "when" && prev_t.type_ == Some("function") {
    Some(prev_t.indent + unit)
  } else if word_after == "(" && curr_t.token == "fun" {
    Some(curr_t.column + 3)
  } else if word_after == "catch" && get_token(state, ["try"]) is Some(t) {
    Some(t.column)
  } else if is_member(word_after, ["end", "after", "of"]) {
    match get_token(state, ["begin", "case", "fun", "if", "receive", "try"]) {
      Some(t) => Some(t.column)
      None => None
    }
  } else if is_member(word_after, close_paren_words) {
    match get_token(state, open_paren_words) {
      Some(t) => Some(t.column)
      None => None
    }
  } else if is_member(curr_t.token, [",", "|", "||"]) ||
    is_member(word_after, [",", "|", "||"]) {
    match postcomma_token(state) {
      Some(t) => Some(t.column + t.token.length())
      None => Some(unit)
    }
  } else if curr_t.token == "->" {
    if is_member(prev_t.token, ["receive", "case", "if", "try"]) {
      Some(prev_t.column + unit + unit)
    } else {
      Some(prev_t.column + unit)
    }
  } else if is_member(curr_t.token, open_paren_words) {
    Some(curr_t.column + curr_t.token.length())
  } else {
    match default_token(state) {
      Some(t) => Some(t.column + unit)
      None => Some(0)
    }
  }
}

///|
/// Start an Erlang document with an indentation unit in columns.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { indent_unit, token_stack: [], in_string: false, in_atom: false, }
}

///|
/// Highlight one line of Erlang, retaining the parser stack and multiline
/// literals. Tokens use scalar-aligned UTF-16 offsets and visual tab columns.
///
/// ```mbt check
/// test {
///   let s = @erlang.State::new()
///   assert_eq(s.tokenize_line("f(X) -> X.")[0].style, Some("tag"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let tab = if tab_size == 0 { 8 } else { tab_size }
  fn advance_column(col : Int32, c : UInt16) -> Int32 {
    if c == '\t' {
      col + tab - col % tab
    } else {
      col + 1
    }
  }
  let mut indent = 0
  for i in 0..<line.length() {
    if !@tokenizer.is_space(line[i]) {
      break
    }
    indent = advance_column(indent, line[i])
  }
  let mut tracked = 0
  let mut col = 0
  let mut token_start = 0
  let s : Cursor = {
    line,
    pos: 0,
    start: 0,
    indentation: () => indent,
    column: () => {
      while tracked < token_start {
        col = advance_column(col, line[tracked])
        tracked += 1
      }
      col
    },
  }
  @lexer.spans_from_code_units(line, pos => {
    s.pos = pos
    s.start = pos
    token_start = pos
    let style = tokenizer(s, self)
    (s.pos, style)
  })
}

///|
/// Highlight complete Erlang source, keeping empty lines and line-relative offsets.
///
/// ```mbt check
/// test {
///   assert_eq(@erlang.tokenize("-spec f()")[0][0].style, Some("def"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, token_stack: self.token_stack.copy(), }
}

///|
/// Read one raw token with the host's UTF-16 start and column measurements.
pub fn State::read_token(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let cursor : Cursor = { line, pos, start, indentation, column, }
  let style = tokenizer(cursor, self)
  (cursor.pos, style)
}
