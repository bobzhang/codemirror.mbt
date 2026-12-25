///|
let plugin_styles : Map[String, Array[String]] = {
  "importmodule": ["string", "builtin"],
  "documentclass": ["", "atom"],
  "usepackage": ["atom"],
  "begin": ["atom"],
  "end": ["atom"],
  "label": ["atom"],
  "ref": ["atom"],
  "eqref": ["atom"],
  "cite": ["atom"],
  "bibitem": ["atom"],
  "Bibitem": ["atom"],
  "RBibitem": ["atom"],
}

///|
priv struct Plugin {
  styles : Array[String]
  mut argument : Int32
}

///|
/// An anonymous group inherits the nearest command's argument style. Only a
/// command counts its own successive bracketed arguments.
priv enum Frame {
  Group(Plugin?)
  Command(Plugin)
}

///|
priv enum Phase {
  Normal
  Math(String?)
  BeginParams
}

///|
struct State {
  stack : Array[Frame]
  mut phase : Phase
}

///|
/// Start a TeX document or a math-only fragment.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(in_math_mode~ : Bool = false) -> State {
  { stack: [], phase: if in_math_mode { Math(None) } else { Normal }, }
}

///|
fn State::plugin(self : State) -> Plugin? {
  match self.stack.last() {
    Some(Command(p)) => Some(p)
    Some(Group(p)) => p
    None => None
  }
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
/// ASCII TeX commands other than control symbols.
fn command_end(line : String, at : Int32) -> Int32 {
  if line.get(at) == Some('\\') {
    let end = @lexer.take_while(line, at + 1, c => letter(c) || c == '@')
    if end > at + 1 {
      return end
    }
  }
  at
}

///|
fn control(line : String, at : Int32, math~ : Bool) -> Bool {
  line.get(at) == Some('\\') &&
  (
    line.get(at + 1)
    is Some('$' | '&' | '%' | '#' | '{' | '}' | '_' | ',' | ';' | '!' | '/') ||
    (!math && line.get(at + 1) == Some('\\'))
  )
}

///|
fn State::normal(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let at = slice_index(line, pos)
  let command = command_end(line, at)
  if command > at {
    let end = pos + command - at
    // Plugin selection uses the parent stream's current token, including
    // when the parent began its token before this command.
    let from = slice_index(line, start) + 1
    let till = slice_index(line, end)
    let styles = if from < till &&
      till - from <= 13 &&
      line.get(from) is Some(c) &&
      letter(c) {
      plugin_styles.get(line.unsafe_view(start=from, end=till).to_owned())
    } else {
      None
    }
    let frame = match styles {
      Some(styles) => Command({ styles, argument: 0, })
      None => Group(self.plugin())
    }
    self.stack.push(frame)
    self.phase = BeginParams
    return (end, Some("tag"))
  }
  if control(line, at, math=false) {
    return (pos + 2, Some("tag"))
  }
  let close = match (line.get(at), line.get(at + 1)) {
    (Some('\\'), Some('[')) => Some("\\]")
    (Some('\\'), Some('(')) => Some("\\)")
    (Some('$'), Some('$')) => Some("$$")
    (Some('$'), _) => Some("$")
    _ => None
  }
  if close is Some(seq) {
    self.phase = Math(close)
    return (pos + seq.length(), Some("keyword"))
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match line.get(pos) {
    Some('%') => (line.length(), Some("comment"))
    Some('}' | ']') => {
      if self.stack.is_empty() {
        return (next, Some("error"))
      }
      self.phase = BeginParams
      (next, Some("bracket"))
    }
    Some('{' | '[') => {
      self.stack.push(Group(self.plugin()))
      (next, Some("bracket"))
    }
    Some('0'..<='9') =>
      (
        @lexer.take_while(line, next, c => {
          @lexer.ascii_word(c) || c is ('.' | '%')
        }),
        Some("atom"),
      )
    _ => {
      let end = if next >= 0 && next < line.length() {
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '-')
      } else {
        next
      }
      let style = match self.plugin() {
        Some(p) =>
          match p.styles.get(p.argument - 1) {
            Some(s) if !s.is_empty() => Some(s)
            _ => None
          }
        None => None
      }
      (end, style)
    }
  }
}

///|
fn State::math(
  self : State,
  line : String,
  pos : Int32,
  close : String?,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let at = slice_index(line, pos)
  if close is Some(stop) &&
    line.get(at) == Some(stop[0]) &&
    (stop.length() == 1 || line.get(at + 1) == Some(stop[1])) {
    self.phase = Normal
    return (pos + stop.length(), Some("keyword"))
  }
  let command = command_end(line, at)
  if command > at {
    return (pos + command - at, Some("tag"))
  }
  if line.get(at) is Some(c) && letter(c) {
    return (pos + @lexer.take_while(line, at, letter) - at, Some("variable-2"))
  }
  if control(line, at, math=true) {
    return (pos + 2, Some("tag"))
  }
  match line.get(at) {
    Some('^' | '_' | '&') => return (pos + 1, Some("tag"))
    Some(
      '+'
      | '-'
      | '<'
      | '>'
      | '|'
      | '='
      | ','
      | '/'
      | '@'
      | '!'
      | '*'
      | ':'
      | ';'
      | '\''
      | '"'
      | '\u0060'
      | '~'
      | '#'
      | '?',
    ) => return (pos + 1, None)
    _ => ()
  }
  let mut end = @lexer.take_while(line, at, digit)
  if line.get(end) == Some('.') &&
    (end > at || line.get(end + 1) is Some('0'..<='9')) {
    end = @lexer.take_while(line, end + 1, digit)
  }
  if end > at {
    return (pos + end - at, Some("number"))
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match line.get(pos) {
    Some('{' | '}' | '[' | ']' | '(' | ')') => (next, Some("bracket"))
    Some('%') => (line.length(), Some("comment"))
    _ => (next, Some("error"))
  }
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  match self.phase {
    Normal => self.normal(line, pos, start)
    Math(close) => self.math(line, pos, close)
    BeginParams =>
      match line.get(pos) {
        Some('{' | '[') => {
          if self.stack.last() is Some(Command(p)) {
            p.argument += 1
          }
          self.phase = Normal
          (pos + 1, Some("bracket"))
        }
        Some(' ' | '\t' | '\r') => (pos + 1, None)
        _ => {
          self.phase = Normal
          ignore(self.stack.pop())
          self.normal(line, pos, start)
        }
      }
  }
}

///|
/// Apply the blank-line transition.
pub fn State::blank(self : State) -> Unit {
  self.phase = Normal
  self.stack.clear()
}

///|
/// Highlight one TeX line. A blank line clears open commands and math mode.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    self.blank()
  }
  @lexer.spans_from_code_units(line, self.line_reader(line))
}

///|
/// Read one raw UTF-16 token at a given offset on an immutable line.
/// Embedded modes may stop between tokens and resume the same TeX state later.
pub fn State::line_reader(
  self : State,
  line : String,
) -> (Int32) -> (Int32, String?) {
  pos => self.read_code_unit(line, pos, pos)
}

///|
/// Highlight a TeX document with line-relative UTF-16 offsets.
pub fn tokenize(
  text : String,
  in_math_mode~ : Bool = false,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(in_math_mode~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the editor's frame stack. Existing command and group frames share
/// their command plugin's current argument counter.
pub fn State::copy_for_editor(self : State) -> State {
  { stack: self.stack.copy(), phase: self.phase, }
}
