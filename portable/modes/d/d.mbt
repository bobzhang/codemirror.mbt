///|
priv enum Phase {
  Str(UInt16)
  Comment(UInt16)
}

///|
struct State {
  rules : Rules
  mut phase : Phase?
}

///|
/// Start a D document using the built-in text/x-d keywords and metadata rules.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { rules: d_rules, phase: None, }
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '%' | '=' | '<' | '>' | '!' | '?' | '|' | '/')
}

///|
fn identifier(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '$' || c >= 0xa1
}

///|
fn eat_while(line : String, pos : Int32, matches : (UInt16) -> Bool) -> Int32 {
  if pos < 0 || pos >= line.length() {
    pos
  } else {
    @lexer.take_while(line, pos, matches)
  }
}

///|
fn State::continuation(
  self : State,
  line : String,
  pos : Int32,
  phase : Phase,
) -> (Int32, String?, String?) {
  let limit = line.length()
  match phase {
    Str(quote) => {
      let mut escaped = false
      for i in pos.max(0)..<limit {
        let c = line[i]
        if c == quote && !escaped {
          self.phase = None
          return (i + 1, Some("string"), None)
        }
        escaped = c == '\\' && !escaped
      }
      self.phase = if escaped || self.rules.multi_line_strings {
        Some(phase)
      } else {
        None
      }
      (limit.max(pos), Some("string"), None)
    }
    Comment(close) => {
      for i in pos.max(0)..<(limit - 1) {
        if line[i] == close && line[i + 1] == '/' {
          self.phase = None
          return (i + 2, Some("comment"), None)
        }
      }
      self.phase = Some(phase)
      (limit.max(pos), Some("comment"), None)
    }
  }
}

///|
pub fn State::read_after_char(
  self : State,
  line : String,
  first : UInt16?,
  pos : Int32,
  start : Int32,
  slice : (String, Int32, Int32) -> String,
) -> (Int32, String?, String?) {
  match first {
    Some('"' | '\'' | '`' as q) => return self.continuation(line, pos, Str(q))
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.' as c) =>
      return (pos, None, Some(c.to_char().unwrap().to_string()))
    Some('0'..<='9') =>
      return (
        eat_while(line, pos, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
        None,
      )
    Some('/') =>
      match line.get(pos) {
        Some('+' | '*' as close) =>
          return self.continuation(line, pos + 1, Comment(close))
        Some('/') => return (line.length(), Some("comment"), None)
        _ => ()
      }
    Some('@') if self.rules.metadata =>
      return (
        eat_while(line, pos, c => @lexer.ascii_word(c) || c == '$'),
        Some("meta"),
        None,
      )
    _ => ()
  }
  if first is Some(c) && operator(c) {
    return (eat_while(line, pos, operator), Some("operator"), None)
  }
  let end = eat_while(line, pos, identifier)
  let word = slice(line, start, end)
  let style = if (self.rules.keywords)(word) {
    "keyword"
  } else if (self.rules.builtin)(word) {
    "builtin"
  } else if (self.rules.atoms)(word) {
    "atom"
  } else {
    "variable"
  }
  let punctuation = if (style == "keyword" || style == "builtin") &&
    (self.rules.block_keywords)(word) {
    Some("newstatement")
  } else {
    None
  }
  (end, Some(style), punctuation)
}

///|
/// Read a non-whitespace token using raw UTF-16 cursor positions. The editor
/// consumes whitespace first and uses the punctuation result for indentation.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  slice : (String, Int32, Int32) -> String,
) -> (Int32, String?, String?) {
  match self.phase {
    Some(phase) => self.continuation(line, pos, phase)
    None =>
      self.read_after_char(
        line,
        line.get(pos),
        if pos < line.length() {
          pos + 1
        } else {
          pos
        },
        start,
        slice,
      )
  }
}

///|
/// Highlight a line, preserving block comments and continued string literals.
/// The returned spans use half-open UTF-16 offsets on whole Unicode scalars.
///
/// ```mbt check
/// test {
///   assert_eq(@d.State::new().tokenize_line("@safe")[0].style, Some("meta"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
      return (@tokenizer.whitespace_end(line, pos), None)
    }
    let (end, style, _) = self.read_token(line, pos, pos, (s, a, b) => {
      s[a:b].to_owned()
    })
    (end, style)
  })
}

///|
/// Highlight a D document and keep its source lines, including trailing blanks.
///
/// ```mbt check
/// test {
///   assert_eq(@d.tokenize("int i;\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}

///|
pub fn State::at_base(self : State) -> Bool {
  self.phase is None
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
pub fn State::configured(
  standard~ : Bool,
  keywords? : (String) -> Bool,
  builtin? : (String) -> Bool,
  block_keywords? : (String) -> Bool,
  atoms? : (String) -> Bool,
  multi_line_strings~ : Bool,
  metadata~ : Bool,
) -> State {
  let never = (_ : String) => false
  let defaults = if standard {
    d_rules
  } else {
    {
      ..d_rules,
      keywords: never,
      builtin: never,
      block_keywords: never,
      atoms: never,
    }
  }
  {
    phase: None,
    rules: {
      keywords: keywords.unwrap_or(defaults.keywords),
      builtin: builtin.unwrap_or(defaults.builtin),
      block_keywords: block_keywords.unwrap_or(defaults.block_keywords),
      atoms: atoms.unwrap_or(defaults.atoms),
      multi_line_strings,
      metadata,
    },
  }
}
