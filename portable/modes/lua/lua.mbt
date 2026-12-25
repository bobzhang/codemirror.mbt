///|
priv enum Context {
  Normal
  LongBracket(Int32, String)
  Quoted(UInt16)
}

///|
struct State {
  indent_unit : Int32
  base : Int32
  is_special : (String) -> Bool
  mut depth : Int32
  mut context : Context
}

///|
/// Start a Lua document. A matching special name is styled as `variable-2`
/// after checking the standard Lua keywords and builtins.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  is_special~ : (String) -> Bool = _ => false,
) -> State {
  { indent_unit, base, is_special, depth: 0, context: Normal, }
}

///|
fn is_keyword(word : String) -> Bool {
  match word {
    "and"
    | "break"
    | "elseif"
    | "false"
    | "nil"
    | "not"
    | "or"
    | "return"
    | "true"
    | "function"
    | "end"
    | "if"
    | "then"
    | "else"
    | "do"
    | "while"
    | "repeat"
    | "until"
    | "for"
    | "in"
    | "local" => true
    _ => false
  }
}

///|
fn is_builtin(word : String) -> Bool {
  if globals.contains(word) {
    return true
  }
  // CodeMirror's builtin patterns use an unescaped dot between the library
  // and its member. It matches any one code unit except a line terminator.
  for lib, members in libraries {
    let sep = lib.length()
    if word.has_prefix(lib) &&
      word.get(sep) is Some(c) &&
      !(c is ('\r' | '\n' | '\u{2028}' | '\u{2029}')) {
      let name = word.clamped_view(start=sep + 1)
      return name.start_offset() == sep + 1 && members.contains(name.to_owned())
    }
  }
  false
}

///|
fn State::long_bracket(
  self : State,
  line : String,
  pos : Int32,
  level : Int32,
  style : String,
) -> (Int32, String?) {
  let mut closing_level = -1
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if closing_level < 0 {
      if c == ']' {
        closing_level = 0
      }
    } else if c == '=' {
      closing_level += 1
    } else if c == ']' && closing_level == level {
      self.context = Normal
      return (i + 1, Some(style))
    } else {
      closing_level = -1
    }
  }
  (pos.max(line.length()), Some(style))
}

///|
fn State::open_bracket(
  self : State,
  line : String,
  pos : Int32,
  style : String,
) -> (Int32, String?) {
  let after_equals = @lexer.take_while(line, pos, c => c == '=')
  let level = after_equals - pos
  let start = if line.get(after_equals) == Some('[') {
    after_equals + 1
  } else {
    after_equals
  }
  self.context = LongBracket(level, style)
  self.long_bracket(line, start, level, style)
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let (end, continued) = @lexer.quoted_end(line, pos.max(0), quote)
  self.context = if continued { Quoted(quote) } else { Normal }
  (pos.max(end), Some("string"))
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
  current : (Int32) -> String,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.context {
    LongBracket(level, style) =>
      return self.long_bracket(line, pos, level, style)
    Quoted(q) => return self.quoted(line, pos, q)
    Normal => ()
  }
  let (end, style) = match line.get(pos) {
    Some('-') if line.get(pos + 1) == Some('-') => {
      if line.get(pos + 2) == Some('[') && line.get(pos + 3) == Some('[') {
        return self.open_bracket(line, pos + 4, "comment")
      }
      return (line.length(), Some("comment"))
    }
    Some('\'' | '"' as q) => return self.quoted(line, pos + 1, q)
    Some('[') if line.get(pos + 1) is Some('[' | '=') =>
      return self.open_bracket(line, pos + 1, "string")
    Some('0'..<='9') =>
      (
        @lexer.take_while(line, pos + 1, u => {
          @lexer.ascii_word(u) || u is ('.' | '%')
        }),
        Some("number"),
      )
    Some(c) if @lexer.ascii_word(c) =>
      (
        @lexer.take_while(line, pos + 1, u => {
          @lexer.ascii_word(u) || u is ('\\' | '-' | '.')
        }),
        Some("variable"),
      )
    Some(c) => (pos + width(c), None)
    None if pos < 0 => (pos + 1, None)
    // At end of line the JS mode tests /\w/ against undefined, which matches.
    None => (pos, Some("variable"))
  }
  // A containing editor mode can leave stream.start behind stream.pos.
  // Classification and indentation both use the complete current() slice.
  let word = current(end)
  let lower = word[:].to_lower().to_owned()
  match lower {
    "function" | "if" | "repeat" | "do" | "(" | "{" => self.depth += 1
    "end" | "until" | ")" | "}" => self.depth -= 1
    _ => ()
  }
  let style = if style != Some("variable") {
    style
  } else if is_keyword(lower) {
    Some("keyword")
  } else if is_builtin(lower) {
    Some("builtin")
  } else if (self.is_special)(word) {
    Some("variable-2")
  } else {
    style
  }
  (end, style)
}

///|
/// Return the indentation in columns for the following text.
/// `text_after` starts at the first non-indentation character.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  let closing = ["end", "until", ")", "}", "else"].any(p => {
    text_after.clamped_view(end=p.length()).equal_ignore_ascii_case(p)
  })
  self.base + self.indent_unit * (self.depth - (if closing { 1 } else { 0 }))
}

///|
/// Tokenize a Lua line and retain the indentation and lexical state.
///
/// ```mbt check
/// test {
///   let s = @lua.State::new()
///   assert_eq(s.tokenize_line("function f()")[0].style, Some("keyword"))
///   assert_eq(s.indent("return 0"), 2)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, @tokenizer.scalar_width, end => {
      line[pos:end].to_owned()
    })
  }).collect()
}

///|
/// Tokenize a Lua document into line-relative UTF-16 spans at Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@lua.tokenize("[=[😀\n]=]")[1][0].style, Some("string"))
/// }
/// ```
pub fn tokenize(
  text : String,
  is_special~ : (String) -> Bool = _ => false,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(is_special~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
