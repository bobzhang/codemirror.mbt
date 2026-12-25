///|
priv struct Config {
  directives : Map[String, String]
  registers : Map[String, String]
  line_comment : String
  arm : Bool
}

///|
fn Config::for_architecture(name : String) -> Config {
  match name.to_lower() {
    "" | "x86" =>
      {
        directives: x86_directives,
        registers: x86_registers,
        line_comment: x86_line_comment,
        arm: false,
      }
    "arm" | "armv6" =>
      {
        directives: arm_directives,
        registers: arm_registers,
        line_comment: arm_line_comment,
        arm: true,
      }
    _ =>
      {
        directives: x86_directives,
        registers: {},
        line_comment: "",
        arm: false,
      }
  }
}

///|
struct State {
  config : Config
  mut in_comment : Bool
}

///|
/// Start a GNU assembler document in the given dialect (x86 by default).
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(architecture~ : String = "x86") -> State {
  { config: Config::for_architecture(architecture), in_comment: false, }
}

///|
fn State::read_comment(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  // An editor may start on the low surrogate of an embedded delimiter.
  // Scan code units; the closing delimiter is always ASCII.
  for i in pos.max(0)..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      self.in_comment = false
      return (i + 2, Some("comment"))
    }
  }
  (pos.max(line.length()), Some("comment"))
}

///|
/// Advance one assembler token using the host's character and spelling rules.
pub fn State::read_code_unit(
  self : State,
  input : @lexer.Input,
  pos : Int32,
) -> (Int32, String?) {
  let line = input.line
  if self.in_comment {
    return self.read_comment(line, pos)
  }
  if pos < 0 {
    // StringStream.next returns the empty string in the virtual prefix.
    return if self.config.line_comment.is_empty() {
      (line.length(), Some("comment"))
    } else {
      (pos + 1, None)
    }
  }
  let space = @tokenizer.whitespace_end(line, pos)
  if space > pos {
    return (space, None)
  }
  guard line.get(pos) is Some(c) else {
    // A parent mode may already have consumed the word at stream.start.
    return (pos, self.config.registers.get((input.lowercase_word)(pos, pos)))
  }
  let next = pos + (input.width)(c)
  let config = self.config
  match c {
    '/' if line.get(next) == Some('*') => {
      self.in_comment = true
      self.read_comment(line, next + 1)
    }
    '#' | '@' if config.line_comment.get(0) == Some(c) =>
      (line.length(), Some("comment"))
    '"' => {
      let (end, _) = @lexer.quoted_end(line, next, c)
      (end, Some("string"))
    }
    '.' => {
      let end = @lexer.take_while(line, next, @lexer.ascii_word)
      (end, config.directives.get((input.lowercase_word)(pos, end)))
    }
    '=' => (@lexer.take_while(line, next, @lexer.ascii_word), Some("tag"))
    '{' | '}' => (next, Some("bracket"))
    '0' if line.get(next) == Some('x') =>
      (
        @lexer.take_while(line, next + 1, u => {
          u is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
        }),
        Some("number"),
      )
    '0'..<='9' =>
      (@lexer.take_while(line, next, u => u is ('0'..<='9')), Some("number"))
    _ if @lexer.ascii_word(c) => {
      let end = @lexer.take_while(line, next, @lexer.ascii_word)
      if line.get(end) == Some(':') {
        (end + 1, Some("tag"))
      } else {
        (end, config.registers.get((input.lowercase_word)(pos, end)))
      }
    }
    '#' if config.arm =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("number"))
    _ => (next, None)
  }
}

///|
/// Highlight one assembler line, keeping block comments open across lines.
///
/// ```mbt check
/// test {
///   let s = @gas.State::new(architecture="ARMv6")
///   assert_eq(s.tokenize_line("r0")[0].style, Some("variable"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.tokenize_line(line, (input, pos) => self.read_code_unit(input, pos))
}

///|
/// Tokenize a GNU assembler document into line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@gas.tokenize("eax")[0][0].style, Some("variable-2"))
/// }
/// ```
pub fn tokenize(
  text : String,
  architecture~ : String = "x86",
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(architecture~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// The line comment prefix for this assembler architecture.
pub fn State::line_comment(self : State) -> String {
  self.config.line_comment
}
