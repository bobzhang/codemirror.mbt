///|
let keywords : Array[StringView] = keywords_str.split(" ").collect()

///|
let functions : Array[StringView] = functions_str.split(" ").collect()

///|
let specials : Array[StringView] = specials_str.split(" ").collect()

///|
priv enum Context {
  Text
  Quoted(UInt16)
  Comment
  Unparsed
}

///|
struct State {
  mut context : Context
  mut before_params : Bool
  mut in_params : Bool
  mut in_string : Bool
  mut last_builtin : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    context: Text,
    before_params: false,
    in_params: false,
    in_string: false,
    last_builtin: false,
  }
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('+'
  | '-'
  | '*'
  | '&'
  | '%'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | ':'
  | '/'
  | '|')
}

///|
fn slice_index(line : String, index : Int32) -> Int32 {
  if index < 0 {
    (line.length() + index).max(0)
  } else {
    index.min(line.length())
  }
}

///|
fn directive(line : String, start : Int32, end : Int32) -> Bool {
  let from = start + (if line.get(start + 1) == Some('@') { 2 } else { 1 })
  let mut i = from
  while i < end && @lexer.ascii_word(line[i]) {
    i += 1
  }
  guard i > from else { return false }
  while i < end && line[i] == ' ' {
    i += 1
  }
  i == end
}

///|
fn unparsed_start(line : String, pos : Int32) -> Int32? {
  let first = @lexer.take_while(line, pos, c => c == ' ')
  guard line.get(first) == Some('[') else { return None }
  let second = @lexer.take_while(line, first + 1, c => c == ' ')
  if line.get(second) == Some('[') {
    Some(second + 1)
  } else {
    None
  }
}

///|
fn State::read_context(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let mut i = pos.max(-1)
  match self.context {
    Text => abort("expected a Velocity string, comment or unparsed block")
    Quoted(quote) => {
      let mut escaped = false
      while i < line.length() {
        let ch = line.get(i)
        i += 1
        if ch == Some(quote) && !escaped {
          self.context = Text
          break
        }
        if quote == '"' && line.get(i) == Some('$') && !escaped {
          self.in_string = true
          self.context = Text
          break
        }
        escaped = !escaped && ch == Some('\\')
      }
      (i, Some("string"))
    }
    Comment => {
      let mut star = false
      while i < line.length() {
        let ch = line.get(i)
        i += 1
        if ch == Some('#') && star {
          self.context = Text
          break
        }
        star = ch == Some('*')
      }
      (i, Some("comment"))
    }
    Unparsed => {
      let mut brackets = 0
      while i < line.length() {
        let ch = line.get(i)
        i += 1
        match ch {
          Some('#') if brackets == 2 => {
            self.context = Text
            break
          }
          Some(']') => brackets += 1
          Some(' ') => ()
          _ => brackets = 0
        }
      }
      (i, Some("meta"))
    }
  }
}

///|
/// Read a single token at the host cursor.
pub fn State::read(
  self : State,
  line : String,
  pos : Int32,
  token_start : Int32,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  guard self.context is Text else { return self.read_context(line, pos) }
  let before = self.before_params
  self.before_params = false
  let first = line.get(pos)
  let mut end = if pos < line.length() { pos + 1 } else { pos }
  match first {
    Some('\'') if self.in_params && !self.in_string => {
      self.last_builtin = false
      self.context = Quoted('\'')
      return self.read_context(line, end)
    }
    Some('"') => {
      self.last_builtin = false
      if self.in_string {
        self.in_string = false
        return (end, Some("string"))
      }
      if self.in_params {
        self.context = Quoted('"')
        return self.read_context(line, end)
      }
      return (end, None)
    }
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | '.') => {
      if first == Some('(') && before {
        self.in_params = true
      }
      if first == Some(')') {
        self.in_params = false
        self.last_builtin = true
      }
      return (end, None)
    }
    Some('0'..<='9') => {
      self.last_builtin = false
      return (
        @lexer.take_while(line, end, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    }
    Some('#') if line.get(end) == Some('*') => {
      self.last_builtin = false
      self.context = Comment
      return self.read_context(line, end + 1)
    }
    Some('#') if unparsed_start(line, end) is Some(after) => {
      self.last_builtin = false
      self.context = Unparsed
      return self.read_context(line, after)
    }
    Some('#') if line.get(end) == Some('#') => {
      self.last_builtin = false
      return (line.length(), Some("comment"))
    }
    Some('$') => {
      if line.get(end) == Some('!') {
        end += 1
      }
      end = @lexer.take_while(line, end, c => {
        @lexer.ascii_word(c) || c is ('$' | '.' | '{' | '}' | '-')
      })
      let from = slice_index(line, token_start)
      if from < end && line[from] == '$' && specials.contains(line[from:end]) {
        return (end, Some("keyword"))
      }
      self.last_builtin = true
      self.before_params = true
      return (end, Some("builtin"))
    }
    Some(c) if operator(c) => {
      self.last_builtin = false
      return (@lexer.take_while(line, end, operator), Some("operator"))
    }
    _ => ()
  }
  if end >= 0 && end < line.length() {
    end = @lexer.take_while(line, end, c => {
      @lexer.ascii_word(c) || c is ('$' | '{' | '}' | '@')
    })
  }
  let from = slice_index(line, token_start)
  let until = slice_index(line, end)
  if from < until &&
    line[from] == '#' &&
    !line[until - 1].is_leading_surrogate() {
    let word = line[from:until]
    if keywords.contains(word) {
      return (end, Some("keyword"))
    }
    if functions.contains(word) ||
      (
        line.get(end) == Some('(') &&
        directive(line, from, until) &&
        !functions.any(f => f.equal_ignore_ascii_case(word))
      ) {
      self.before_params = true
      self.last_builtin = false
      return (end, Some("keyword"))
    }
  }
  if self.in_string {
    self.last_builtin = false
    return (end, Some("string"))
  }
  let word_length = (until - from).max(0)
  if self.last_builtin &&
    end > word_length &&
    line.get(end - word_length - 1) == Some('.') {
    return (end, Some("builtin"))
  }
  self.last_builtin = false
  (end, None)
}

///|
/// Tokenize a template line, retaining comments, literal blocks and directive context.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, pos))
}

///|
/// Return line-relative UTF-16 spans for a Velocity template.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
