///|
priv enum Phase {
  Start
  From
  Arguments
  ArrayForm
  Expose
  Quoted(UInt16)
}

///|
struct State {
  mut phase : Phase
  // Capture groups are emitted separately, including on a copied editor
  // state. Keep lengths because a client can replace the line between calls.
  pending : Array[(Int32, String?)]
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Start, pending: [], }
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\n' | '\r' | 0x2028 | 0x2029))
}

///|
fn comment_at(line : String, at : Int32) -> Bool {
  line.get(at) == Some('#') &&
  @lexer.take_while(line, at + 1, dot) == line.length()
}

///|
fn ascii_letter(c : UInt16) -> Bool {
  c is ('A'..<='Z' | 'a'..<='z')
}

///|
fn instruction(word : String) -> Bool {
  word
  is ("arg"
  | "from"
  | "maintainer"
  | "label"
  | "env"
  | "add"
  | "copy"
  | "volume"
  | "user"
  | "workdir"
  | "onbuild"
  | "stopsignal"
  | "healthcheck"
  | "shell"
  | "expose"
  | "run"
  | "cmd"
  | "entrypoint")
}

///|
fn State::queue(self : State, length : Int32, style : String?) -> Unit {
  if length > 0 {
    self.pending.push((length, style))
  }
}

///|
fn State::directive(
  self : State,
  line : String,
  from : Int32,
) -> (Int32, String?) {
  let begin = @tokenizer.whitespace_end(line, from)
  if comment_at(line, begin) {
    return (line.length(), Some("comment"))
  }
  let end = @lexer.take_while(line, begin, ascii_letter)
  if end == begin || end - begin > 11 {
    return (from + 1, None)
  }
  let word = line.unsafe_view(start=begin, end~).to_owned().to_lower()
  if !instruction(word) {
    return (from + 1, None)
  }
  let ws = @tokenizer.whitespace_end(line, end)
  if word == "from" && !(line.get(end) is Some(c) && @lexer.ascii_word(c)) {
    self.phase = From
    self.queue(end - begin, Some("keyword"))
  } else if ws == line.length() || comment_at(line, ws) {
    self.queue(end - begin, Some("keyword"))
    self.queue(ws - end, None)
    self.queue(line.length() - ws, Some("error"))
  } else if ws > end {
    self.queue(end - begin, Some("keyword"))
    if word is ("run" | "cmd" | "entrypoint" | "shell") &&
      line.get(ws) == Some('[') {
      self.phase = ArrayForm
      self.queue(ws + 1 - end, None)
    } else {
      self.phase = if word == "expose" { Expose } else { Arguments }
      self.queue(ws - end, None)
    }
  } else {
    return (from + 1, None)
  }
  (begin, None)
}

///|
fn State::from_image(
  self : State,
  line : String,
  from : Int32,
) -> (Int32, String?) {
  self.phase = Start
  let image = @tokenizer.whitespace_end(line, from)
  if image == line.length() {
    return (image, None)
  }
  if comment_at(line, image) {
    self.queue(line.length() - image, Some("error"))
    return (image, None)
  }
  let end = @lexer.take_while(line, image, c => !@tokenizer.is_space(c))
  let word = @tokenizer.whitespace_end(line, end)
  if word > end &&
    line.get(word) is Some('a' | 'A') &&
    line.get(word + 1) is Some('s' | 'S') {
    self.queue(2, Some("keyword"))
    return (word, None)
  }
  // The final empty rule changes state; the next callback handles the image.
  (from, None)
}

///|
fn string_end(line : String, from : Int32, quote : UInt16) -> Int32 {
  for i = from + 1; i < line.length(); {
    let c = line[i]
    if c == quote {
      return i + 1
    }
    if c == '\\' {
      guard line.get(i + 1) is Some(next) && dot(next) else { return i }
      continue i + 2
    }
    continue i + 1
  } nobreak {
    line.length()
  }
}

///|
fn State::arguments(
  self : State,
  line : String,
  from : Int32,
  sol : Bool,
) -> (Int32, String?) {
  if sol && comment_at(line, @tokenizer.whitespace_end(line, from)) {
    return (line.length(), Some("comment"))
  }
  if line.get(from) is Some('\'' | '"' as quote) {
    if string_end(line, from, quote) == line.length() {
      self.phase = Start
      return (line.length(), Some("string"))
    }
    self.phase = Quoted(quote)
    return (from + 1, Some("string"))
  }
  let end = @lexer.take_while(line, from, c => !(c is ('#' | '"' | '\'')))
  if end == line.length() || end == from {
    let continued = end - from >= 2 && line[end - 1] is ('\\' | '`')
    if !continued {
      self.phase = Start
    }
  }
  (end, None)
}

///|
/// Read a single token at the host cursor.
pub fn State::read(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  if !self.pending.is_empty() {
    let (len, style) = self.pending.remove(0)
    return (pos + len, style)
  }
  // StringStream.match operates on String.slice(pos); its fallback next()
  // advances a single original code unit, even before a sliced buffer.
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  if pos >= line.length() && self.phase is (Start | ArrayForm | Quoted(_)) {
    return (pos, None)
  }
  let (end, style) = match self.phase {
    Start => if sol { self.directive(line, from) } else { (from + 1, None) }
    From => self.from_image(line, from)
    Arguments => self.arguments(line, from, sol)
    ArrayForm =>
      match line.get(from) {
        Some(']') => {
          self.phase = Start
          (from + 1, None)
        }
        Some('"') => (string_end(line, from, '"'), Some("string"))
        _ => (from + 1, None)
      }
    Expose => {
      let digit = (c : UInt16) => c is ('0'..<='9')
      let number = line.get(from) is Some(c) && digit(c)
      let end = @lexer.take_while(line, from, c => digit(c) == number)
      if end == line.length() {
        self.phase = Start
      }
      (end, if number { Some("number") } else { None })
    }
    Quoted(quote) =>
      match line.get(from) {
        Some(c) if c == quote => {
          self.phase = Arguments
          (from + 1, Some("string"))
        }
        Some('\\') if line.get(from + 1) is Some(c) && dot(c) =>
          (from + 2, Some("string"))
        Some('\\') | None => (from + 1, None)
        _ => (from + 1, Some("string"))
      }
  }
  (pos + (end - from), style)
}

///|
/// Highlight one physical line, retaining continuation, array and quote state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    for _ in 0..<10 {
      let token = self.read(line, pos, pos == 0)
      if token.0 > pos {
        break token
      }
    } nobreak {
      abort("Dockerfile mode did not advance")
    }
  })
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
