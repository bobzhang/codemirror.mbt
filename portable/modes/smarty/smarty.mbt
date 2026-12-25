///|
priv enum Phase {
  Top
  Template
  Quoted(UInt16)
  Comment
}

///|
priv enum Last {
  Other
  Variable
  Pipe
  Property
  Whitespace
}

///|
priv struct Config {
  left : String
  right : String
  stop_comment : String
  version : Int32
  mut last : Last
}

///|
fn Config::new(left : String, right : String, version : Int32) -> Config {
  let left = if left.is_empty() { "{" } else { left }
  let right = if right.is_empty() { "}" } else { right }
  { left, right, stop_comment: "*" + right, version, last: Other, }
}

///|
struct State {
  config : Config
  mut phase : Phase
  mut last : Last
  mut depth : Int32
}

///|
/// Start a Smarty template using its plain-text base mode.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  left_delimiter~ : String = "{",
  right_delimiter~ : String = "}",
  version~ : Int32 = 2,
) -> State {
  State::start(Config::new(left_delimiter, right_delimiter, version))
}

///|
fn State::start(config : Config) -> State {
  { config, phase: Top, last: Other, depth: 0, }
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn matches(line : String, pos : Int32, delim : String) -> Bool {
  let at = offset(line, pos)
  line.unsafe_view(start=at, end=line.length()).has_prefix(delim[:])
}

///|
fn State::left_boundary(self : State, line : String, pos : Int32) -> Int32 {
  let conf = self.config
  let mut at = pos.max(0)
  while at <= line.length() {
    guard line.unsafe_view(start=at, end=line.length()).find(conf.left[:])
      is Some(delta) else {
      break
    }
    let found = at + delta
    at = found + conf.left.length()
    if conf.version != 3 ||
      conf.left != "{" ||
      (at < line.length() && !@tokenizer.is_space(line[at])) {
      return found
    }
  }
  -1
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let close = self.config.stop_comment
  // A signed StringStream literal match uses substr; a failed match advances
  // one raw unit, including before the start of the string.
  if pos < 0 {
    for at = pos
        at < 0
        at = (if at < -line.length() { -line.length() } else { at + 1 }) {
      if matches(line, at, close) {
        self.phase = Top
        return (at + close.length(), Some("comment"))
      }
    }
  }
  let at = pos.clamp(min=0, max=line.length())
  if line.unsafe_view(start=at, end=line.length()).find(close[:]) is Some(delta) {
    self.phase = Top
    return (at + delta + close.length(), Some("comment"))
  }
  (pos.max(line.length()), Some("comment"))
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '%' | '=' | '<' | '>' | '!' | '?')
}

///|
fn State::template(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let conf = self.config
  if matches(line, pos, conf.right) {
    if conf.version == 3 {
      self.depth -= 1
      if self.depth <= 0 {
        self.phase = Top
      }
    } else {
      self.phase = Top
    }
    conf.last = Other
    return (pos + conf.right.length(), Some("tag"))
  }
  if matches(line, pos, conf.left) {
    self.depth += 1
    conf.last = Other
    return (pos + conf.left.length(), Some("tag"))
  }
  let ch = line.get(pos)
  let next = if pos < line.length() { pos + 1 } else { pos }
  let ident = () => {
    if next >= 0 && next < line.length() {
      @lexer.take_while(line, next, @lexer.ascii_word)
    } else {
      next
    }
  }
  conf.last = Other
  match ch {
    Some('$') => {
      conf.last = Variable
      return (ident(), Some("variable-2"))
    }
    Some('|') => {
      conf.last = Pipe
      return (next, Some("operator"))
    }
    Some('.') => {
      conf.last = Property
      return (next, Some("operator"))
    }
    Some('"' | '\'' as q) => {
      self.phase = Quoted(q)
      return (next, Some("string"))
    }
    Some(c) if operator(c) =>
      return (@lexer.take_while(line, next, operator), Some("operator"))
    Some('[' | ']' | '(' | ')') => return (next, Some("bracket"))
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => c is ('0'..<='9')),
        Some("number"),
      )
    _ => ()
  }
  match self.last {
    Variable if ch == Some('@') => {
      conf.last = Property
      return (ident(), Some("property"))
    }
    Pipe => return (ident(), Some("qualifier"))
    Whitespace => return (ident(), Some("attribute"))
    Property => return (ident(), Some("property"))
    _ => ()
  }
  if ch is Some(c) && @tokenizer.is_space(c) {
    conf.last = Whitespace
    return (next, None)
  }
  let end = ident()
  let from = if ch == Some('/') || ch is None { next } else { pos }
  if from >= 0 &&
    end <= line.length() &&
    end > from &&
    end - from <= 8 &&
    line.get(from) is Some('a'..<='z') {
    let word = line.unsafe_view(start=from, end~)
    if word is ("debug" | "extends" | "function" | "include" | "literal") {
      return (end, Some("keyword"))
    }
  }
  (end, Some("tag"))
}

///|
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  base : (Int32) -> (Int32, String?),
) -> (Int32, String?) {
  let result = match self.phase {
    Top => {
      let boundary = self.left_boundary(line, pos)
      if boundary == pos {
        let next = if matches(line, pos, self.config.left) {
          pos + self.config.left.length()
        } else {
          pos
        }
        if line.get(next) == Some('*') {
          self.phase = Comment
          self.comment(line, next + 1)
        } else {
          self.depth += 1
          self.phase = Template
          self.config.last = Other
          (next, Some("tag"))
        }
      } else {
        base(if boundary < 0 { line.length() } else { boundary })
      }
    }
    Template => self.template(line, pos)
    Comment => self.comment(line, pos)
    Quoted(q) => {
      let mut end = line.length().max(pos)
      for at in pos.max(0)..<line.length() {
        if line[at] == q && (at == pos || line.get(at - 1) != Some('\\')) {
          self.phase = Template
          end = at + 1
          break
        }
      }
      (end, Some("string"))
    }
  }
  self.last = self.config.last
  result
}

///|
/// Highlight a Smarty line, retaining open tags, strings and comments.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, limit => (limit, None))
  })
}

///|
/// Highlight a Smarty document with line-relative UTF-16 offsets.
pub fn tokenize(
  text : String,
  left_delimiter~ : String = "{",
  right_delimiter~ : String = "}",
  version~ : Int32 = 2,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(left_delimiter~, right_delimiter~, version~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the editor state, sharing its mode instance's last-token classification.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
pub fn State::in_base(self : State) -> Bool {
  self.phase is Top
}

///|
pub fn State::comment_delimiters(self : State) -> (String, String) {
  (self.config.left + "*", self.config.stop_comment)
}
