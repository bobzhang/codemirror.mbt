///|
priv struct Words {
  first : Map[UInt16, Array[String]]
}

///|
fn Words::new(terms : Array[String]) -> Words {
  let first : Map[UInt16, Array[String]] = Map([])
  for term in terms {
    match first.get(term[0]) {
      Some(group) => group.push(term)
      None => first[term[0]] = [term]
    }
  }
  { first, }
}

///|
fn Words::length_at(self : Words, line : String, pos : Int32) -> Int32? {
  guard line.get(pos) is Some(c) && self.first.get(c) is Some(group) else {
    return None
  }
  let rest = line[pos:]
  for term in group {
    if rest.has_prefix(term[:]) {
      return Some(term.length())
    }
  }
  None
}

///|
priv enum Argument {
  NoneAllowed
  Allowed
  DocString
  Table(header~ : Bool)
}

///|
struct State {
  mut argument : Argument
  mut keyword_line : Bool
  mut allow_background : Bool
  mut allow_scenario : Bool
  mut allow_steps : Bool
  mut allow_placeholders : Bool
}

///|
/// Begin a Gherkin document before its first feature.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    argument: NoneAllowed,
    keyword_line: false,
    allow_background: false,
    allow_scenario: false,
    allow_steps: false,
    allow_placeholders: false,
  }
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | '\u{2028}' | '\u{2029}'))
}

///|
fn suffix_start(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn State::keyword_length(self : State, line : String, pos : Int32) -> Int32? {
  if !self.keyword_line && feature_words.length_at(line, pos) is Some(n) {
    self.allow_scenario = true
    self.allow_background = true
    self.allow_steps = false
    self.allow_placeholders = false
    self.argument = NoneAllowed
    self.keyword_line = true
    return Some(n)
  }
  if !self.keyword_line &&
    self.allow_background &&
    background_words.length_at(line, pos) is Some(n) {
    self.allow_background = false
    self.allow_steps = true
    self.allow_placeholders = false
    self.argument = NoneAllowed
    self.keyword_line = true
    return Some(n)
  }
  if !self.keyword_line &&
    self.allow_scenario &&
    outline_words.length_at(line, pos) is Some(n) {
    self.allow_steps = true
    self.allow_placeholders = true
    self.argument = NoneAllowed
    self.keyword_line = true
    return Some(n)
  }
  if self.allow_scenario && examples_words.length_at(line, pos) is Some(n) {
    self.enable_examples()
    return Some(n)
  }
  if !self.keyword_line &&
    self.allow_scenario &&
    scenario_words.length_at(line, pos) is Some(n) {
    self.allow_background = false
    self.allow_steps = true
    self.allow_placeholders = false
    self.argument = NoneAllowed
    self.keyword_line = true
    return Some(n)
  }
  if !self.keyword_line &&
    self.allow_steps &&
    steps_words.length_at(line, pos) is Some(n) {
    self.allow_placeholders = true
    self.argument = Allowed
    self.keyword_line = true
    return Some(n)
  }
  if self.allow_scenario {
    let length = match rule_words.length_at(line, pos) {
      None => example_words.length_at(line, pos)
      found => found
    }
    if length is Some(n) {
      self.enable_examples()
      return Some(n)
    }
  }
  None
}

///|
fn State::enable_examples(self : State) -> Unit {
  self.allow_background = false
  self.allow_steps = true
  self.allow_placeholders = false
  self.argument = Allowed
}

///|
fn State::read_token(
  self : State,
  line : String,
  start : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if sol {
    self.keyword_line = false
    if self.argument is Table(_) {
      let first = @tokenizer.whitespace_end(line, suffix_start(line, start))
      self.argument = if line.get(first) == Some('|') {
        Table(header=false)
      } else {
        NoneAllowed
      }
    }
  }
  let pos = if start >= 0 && start < line.length() {
    @tokenizer.whitespace_end(line, start)
  } else {
    start
  }
  let from = suffix_start(line, pos)
  let c = line.get(from)
  match self.argument {
    DocString => {
      if c == Some('"') && line[from:].has_prefix("\"\"\"") {
        self.argument = NoneAllowed
        return (pos + 3, Some("string"))
      }
      return (pos + (@lexer.take_while(line, from, dot) - from), Some("string"))
    }
    Table(header~) => {
      if c == Some('|') {
        return (
          pos + (@tokenizer.whitespace_end(line, from + 1) - from),
          Some("bracket"),
        )
      }
      return (
        pos + (@lexer.take_while(line, from, c => c != '|') - from),
        Some(if header { "header" } else { "string" }),
      )
    }
    Allowed => {
      if c == Some('|') {
        self.argument = Table(header=true)
        return (pos + 1, Some("bracket"))
      }
      if c == Some('"') && line[from:].has_prefix("\"\"\"") {
        self.argument = DocString
        return (pos + 3, Some("string"))
      }
    }
    NoneAllowed => ()
  }
  if c == Some('#') {
    return (
      pos + (@lexer.take_while(line, from + 1, dot) - from),
      Some("comment"),
    )
  }
  if !self.keyword_line && c == Some('@') {
    let end = @lexer.take_while(line, from + 1, u => !@tokenizer.is_space(u))
    if end > from + 1 {
      return (pos + (end - from), Some("tag"))
    }
  }
  if self.keyword_length(line, from) is Some(length) {
    return (pos + length, Some("keyword"))
  }
  if c == Some('"') || (self.allow_placeholders && c == Some('<')) {
    let (close, style) : (UInt16, String) = if c == Some('"') {
      ('"', "string")
    } else {
      ('>', "variable")
    }
    let end = @lexer.take_while(line, from + 1, u => u != close)
    return (
      pos + (end - from) + (if end < line.length() { 1 } else { 0 }),
      Some(style),
    )
  }
  let next = match line.get(pos) {
    Some(c) => pos + width(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => !(c is ('@' | '"' | '<' | '#')))
  } else {
    next
  }
  (end, None)
}

///|
/// Highlight a feature file one line at a time. Tables and doc strings retain
/// their state across empty lines.
///
/// ```mbt check
/// test {
///   let s = @gherkin.State::new()
///   assert_eq(s.tokenize_line("Feature: demo")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Return line-relative UTF-16 spans for a Gherkin document.
///
/// ```mbt check
/// test {
///   assert_eq(@gherkin.tokenize("Feature: demo\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw UTF-16 token at the host cursor.
pub fn State::read_code_unit_token(
  self : State,
  line : String,
  pos : Int32,
  sol~ : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, sol, _ => 1)
}
