///|
priv enum Tok {
  Base
  Nest(String, String, String?, Bool)
  Macro(String, String, Bool)
  MacroDef
  FollowIdent
  FollowType
  Quote(UInt16?, String, Bool)
  HereDoc(String, Bool)
}

///|
struct State {
  stack : Array[Tok]
  lib_blocks : Array[Bool]
  mut lib_depth : Int32
  mut current_indent : Int32
  mut last_token : String?
  mut last_style : String?
}

///|
/// Start outside a Crystal string, macro or declaration.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    stack: [Base],
    lib_blocks: [],
    lib_depth: 0,
    current_indent: 0,
    last_token: None,
    last_style: None,
  }
}

///|
fn matching(c : UInt16) -> UInt16 {
  match c {
    '[' => ']'
    '{' => '}'
    '(' => ')'
    '<' => '>'
    _ => c
  }
}

///|
fn State::chain(self : State, s : Cursor, tok : Tok) -> String? {
  self.stack.push(tok)
  self.run(s, tok)
}

///|
fn State::name(self : State, s : Cursor) -> String? {
  s.qmark()
  if s.eat(':') {
    return Some("atom")
  }
  if self.last_token == Some(".") {
    return Some("property")
  }
  let word = s.word()
  if !keyword(word) {
    return Some(
      if word is ("true" | "false" | "nil" | "self") {
        "atom"
      } else {
        "variable"
      },
    )
  }
  let exact = index_at(s.line, s.pos) - index_at(s.line, s.start) ==
    word.length()
  if indent_word(word) {
    if !(exact && word == "fun" && self.lib_depth > 0) &&
      !(exact && word == "def" && self.last_token == Some("abstract")) {
      let is_lib = exact && word == "lib"
      self.lib_blocks.push(is_lib)
      if is_lib {
        self.lib_depth += 1
      }
      self.current_indent += 1
    }
  } else if (self.last_style is None || self.last_style == Some("operator")) &&
    expression_word(word) {
    self.lib_blocks.push(false)
    self.current_indent += 1
  } else if exact && word == "end" {
    if self.lib_blocks.pop() == Some(true) {
      self.lib_depth -= 1
    }
    self.current_indent -= 1
  }
  if exact {
    match word {
      "def" | "fun" => self.stack.push(FollowIdent)
      "macro" => self.stack.push(MacroDef)
      "class" | "module" | "struct" | "lib" | "enum" | "union" =>
        self.stack.push(FollowType)
      _ => ()
    }
  }
  Some("keyword")
}

///|
fn State::percent(self : State, s : Cursor) -> String? {
  let mut style = "string"
  let mut embed = true
  let delim = if s.lit("%r") {
    style = "string-2"
    s.next()
  } else if s.lit("%w") || s.lit("%q") {
    embed = false
    s.next()
  } else {
    ignore(s.eat('%'))
    match s.line.get(s.pos) {
      Some(c) if !@lexer.ascii_word(c) && !@tokenizer.is_space(c) && c != '=' =>
        s.next()
      _ =>
        if s.ident() || s.ident(upper=true) {
          return Some("meta")
        } else {
          return Some("operator")
        }
    }
  }
  self.chain(s, Quote(delim.map(matching), style, embed))
}

///|
fn State::base(self : State, s : Cursor) -> String? {
  if s.space() {
    return None
  }
  if self.last_token != Some("\\") &&
    s.line.get(index_at(s.line, s.pos)) == Some('{') {
    if s.lit("{%", consume=false) {
      return self.chain(s, Macro("{%", "%}", false))
    }
    if s.lit("{{", consume=false) {
      return self.chain(s, Macro("{{", "}}", false))
    }
  }
  if s.line.get(s.pos) == Some('#') {
    s.pos = s.line.length()
    return Some("comment")
  }
  if s.ident() {
    return self.name(s)
  }
  if s.eat('@') {
    if s.line.get(s.pos) == Some('[') {
      return self.chain(s, Nest("[", "]", Some("meta"), false))
    }
    ignore(s.eat('@'))
    ignore(s.ident() || s.ident(upper=true))
    return Some("variable-2")
  }
  if s.ident(upper=true) {
    return Some("tag")
  }
  if s.eat(':') {
    if s.eat('"') {
      return self.chain(s, Quote(Some('"'), "atom", false))
    }
    if s.ident() ||
      s.ident(upper=true) ||
      s.punct(Arithmetic) ||
      s.punct(Conditional) ||
      s.punct(Indexing) {
      return Some("atom")
    }
    ignore(s.eat(':'))
    return Some("operator")
  }
  if s.eat('"') {
    return self.chain(s, Quote(Some('"'), "string", true))
  }
  if s.line.get(s.pos) == Some('%') {
    return self.percent(s)
  }
  if s.here() is Some((phrase, embed)) {
    return self.chain(s, HereDoc(phrase, embed))
  }
  if s.eat('\'') {
    // The first alternative in the mode's character rule consumes one unit
    // other than a quote, including a backslash.
    if s.line.get(index_at(s.line, s.pos)) is Some(c) && c != '\'' {
      s.pos += 1
    }
    ignore(s.eat('\''))
    return Some("atom")
  }
  if s.eat('0') {
    if s.line.get(s.pos) is Some('x' | 'o' | 'b' as base) {
      s.pos += 1
      s.digits(base)
    }
    return Some("number")
  }
  if s.line.get(s.pos) is Some('0'..<='9') {
    s.pos += 1
    s.number()
    return Some("number")
  }
  if s.punct(Arithmetic) {
    ignore(s.eat('='))
    return Some("operator")
  }
  if s.punct(Conditional) || s.punct(Other) {
    return Some("operator")
  }
  let i = index_at(s.line, s.pos)
  let nest = match s.line.get(i) {
    Some('[') => Some(("[", "]"))
    Some('(') => Some(("(", ")"))
    Some('{') => Some(("{", "}"))
    _ => None
  }
  if nest is Some((open, close)) && s.lit(open, consume=false) {
    return self.chain(s, Nest(open, close, None, false))
  }
  if s.eat('\\') {
    ignore(s.next())
    return Some("meta")
  }
  ignore(s.next())
  None
}

///|
fn State::quoted(
  self : State,
  s : Cursor,
  closer : UInt16?,
  style : String,
  embed : Bool,
) -> String? {
  let mut escaped = false
  while s.pos < s.line.length() {
    if !escaped {
      match s.line.get(index_at(s.line, s.pos)) {
        Some('{') if s.lit("{%", consume=false) => {
          self.stack.push(Macro("{%", "%}", false))
          break
        }
        Some('{') if s.lit("{{", consume=false) => {
          self.stack.push(Macro("{{", "}}", false))
          break
        }
        Some('#') if embed && s.lit("#{", consume=false) => {
          self.stack.push(Nest("#{", "}", Some("meta"), false))
          break
        }
        _ => ()
      }
    }
    let c = s.next()
    if !escaped && closer is Some(end) && c == Some(end) {
      ignore(self.stack.pop())
      break
    }
    escaped = !escaped && embed && c == Some('\\')
  }
  Some(style)
}

///|
fn State::run(self : State, s : Cursor, tok : Tok) -> String? {
  match tok {
    Base => self.base(s)
    Nest(open, close, style, started) => {
      if !started && s.lit(open) {
        self.stack[self.stack.length() - 1] = Nest(open, close, style, true)
        self.current_indent += 1
        return style
      }
      let inner = self.base(s)
      if s.current_is(close) {
        ignore(self.stack.pop())
        self.current_indent -= 1
        style
      } else {
        inner
      }
    }
    Macro(open, close, started) => {
      if !started && s.lit(open) {
        self.stack[self.stack.length() - 1] = Macro(open, close, true)
        self.current_indent += 1
        return Some("meta")
      }
      if s.lit(close) {
        ignore(self.stack.pop())
        self.current_indent -= 1
        return Some("meta")
      }
      self.base(s)
    }
    MacroDef | FollowIdent | FollowType => {
      if s.space() {
        return None
      }
      match tok {
        MacroDef => {
          let i = index_at(s.line, s.pos)
          let raw = s.pos
          if s.ident() {
            if s.pos - raw == 3 &&
              s.line.unsafe_range_equal(start=i, "def", other_start=0, len=3) {
              return Some("keyword")
            }
            s.qmark()
          }
        }
        FollowIdent =>
          if s.ident() {
            s.qmark()
          } else {
            ignore(
              s.punct(Arithmetic) || s.punct(Conditional) || s.punct(Indexing),
            )
          }
        _ => ignore(s.ident(upper=true))
      }
      ignore(self.stack.pop())
      Some("def")
    }
    Quote(close, style, embed) => self.quoted(s, close, style, embed)
    HereDoc(phrase, embed) => {
      if s.pos == s.line_start {
        ignore(s.space())
        if s.lit(phrase) {
          ignore(self.stack.pop())
          return Some("string")
        }
      }
      self.quoted(s, None, "string", embed)
    }
  }
}

///|
fn State::read(self : State, s : Cursor) -> String? {
  let style = self.run(s, self.stack[self.stack.length() - 1])
  if style is Some(k) && k != "comment" {
    self.last_style = style
    self.last_token = if s.current_is(".") {
      Some(".")
    } else if s.current_is("abstract") {
      Some("abstract")
    } else if s.current_is("\\") {
      Some("\\")
    } else {
      None
    }
  }
  style
}

///|
/// Tokenize one line and carry Crystal macro, heredoc and interpolation state.
/// Spans are half-open UTF-16 ranges aligned to whole Unicode scalars.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @crystal.State::new().tokenize_line("class Demo")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    let s : Cursor = { line, start: pos, pos, line_start: 0, }
    // Quoted interpolation and declaration followers hand off without consuming
    // source. Each handoff changes the tokenizer at the top of the stack.
    let mut style = self.read(s)
    while s.pos == pos {
      style = self.read(s)
    }
    (s.pos, style)
  })
}

///|
/// Tokenize a Crystal document, including its blank and trailing lines.
///
/// ```mbt check
/// test {
///   assert_eq(@crystal.tokenize("def a\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}
