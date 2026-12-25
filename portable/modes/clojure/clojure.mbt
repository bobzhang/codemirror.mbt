///|
priv enum IndentTo {
  Null
  Next
  At(Int32)
}

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  prev : Ctx?
  start : Int32
  mut indent_to : IndentTo
}

///|
priv enum Tok {
  Base
  InString
  InComment
}

///|
struct State {
  indent_unit : Int32
  mut ctx : Ctx
  mut last_token : String?
  mut tokenize : Tok
}

///|
let atom_set : Map[String, Unit] = Map::from_array(atoms.map(w => (w, ())))

///|
let special_form_set : Map[String, Unit] = Map::from_array(
  special_forms.map(w => (w, ())),
)

///|
let core_symbol_set : Map[String, Unit] = Map::from_array(
  core_symbols.map(w => (w, ())),
)

///|
let body_parameter_set : Map[String, Unit] = Map::from_array(
  have_body_parameter.map(w => (w, ())),
)

///|
priv enum Kind {
  Space
  Open
  Close
  Symbol
  Other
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
fn State::quoted(
  self : State,
  line : String,
  from : Int32,
) -> (Int32, Kind, String?) {
  // A rewound StringStream.next() advances once and yields an empty string.
  if from < 0 {
    return (from + 1, Other, Some("string"))
  }
  let mut escaped = false
  for i in from..<line.length() {
    let c = line[i]
    if c == '"' && !escaped {
      self.tokenize = Base
      return (i + 1, Other, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  (line.length().max(from), Other, Some("string"))
}

///|
fn State::comment(
  self : State,
  line : String,
  from : Int32,
) -> (Int32, Kind, String?) {
  if from < 0 {
    return (from + 1, Space, Some("comment"))
  }
  let mut depth = 1
  for i in from..<line.length() {
    match line[i] {
      '(' => depth += 1
      ')' => {
        depth -= 1
        if depth == 0 {
          self.tokenize = Base
          return (i, Space, Some("comment"))
        }
      }
      _ => ()
    }
  }
  (line.length().max(from), Space, Some("comment"))
}

///|
fn State::base(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, Kind, String?) {
  let c = line.get(pos)
  if c is Some(ch) && @tokenizer.is_space(ch) {
    return (@tokenizer.whitespace_end(line, pos), Space, None)
  }
  if c == Some(',') {
    return (pos + 1, Space, None)
  }
  // StringStream.match runs on string.slice(pos), including a parent rewind.
  let from = slice_index(line, pos)
  if number_end(line, from) is Some(end) {
    return (pos + (end - from), Other, Some("number"))
  }
  if character_end(line, from) is Some(end) {
    return (pos + (end - from), Other, Some("string-2"))
  }
  match c {
    Some('"') => {
      self.tokenize = InString
      return self.quoted(line, pos + 1)
    }
    Some('(' | '[' | '{') => return (pos + 1, Open, Some("bracket"))
    Some(')' | ']' | '}') => return (pos + 1, Close, Some("bracket"))
    Some(';') => return (line.length(), Space, Some("comment"))
    Some('#' | '\'' | '@' | '^' | '\u0060' | '~') =>
      return (pos + 1, Other, Some("meta"))
    _ => ()
  }
  guard symbol_end(line, from) is Some(end) else {
    let after = if pos < line.length() { pos + 1 } else { pos }
    let end = if after >= 0 && after < line.length() {
      @lexer.take_while(line, after, c => !delimiter(c))
    } else {
      after
    }
    return (end, Other, Some("error"))
  }
  let word = line.unsafe_view(start=from, end~).to_owned()
  let next = pos + (end - from)
  if word == "comment" && self.last_token == Some("(") {
    self.tokenize = InComment
    return self.comment(line, next)
  }
  let style = if atom_set.contains(word) || line[from] == ':' {
    "atom"
  } else if special_form_set.contains(word) || core_symbol_set.contains(word) {
    "keyword"
  } else if self.last_token == Some("(") {
    "builtin"
  } else {
    "variable"
  }
  (next, Symbol, Some(style))
}

///|
/// Read a single token at the host cursor.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  column : () -> Int32,
) -> (Int32, String?) {
  if sol && !(self.ctx.indent_to is At(_)) {
    self.ctx.indent_to = At(self.ctx.start + 1)
  }
  let (end, kind, style) = match self.tokenize {
    Base => self.base(line, pos)
    InString => self.quoted(line, pos)
    InComment => self.comment(line, pos)
  }
  if !(kind is Space) {
    let from = slice_index(line, start)
    let current = line
      .unsafe_view(start=from, end=slice_index(line, end).max(from))
      .to_owned()
    if self.last_token == Some("(") && self.ctx.indent_to is Null {
      self.ctx.indent_to = if kind is Symbol &&
        body_parameter_set.contains(current) {
        At(self.ctx.start + self.indent_unit)
      } else {
        Next
      }
    } else if self.ctx.indent_to is Next {
      self.ctx.indent_to = At(column())
    }
    self.last_token = Some(current)
  }
  match kind {
    Open =>
      self.ctx = { prev: Some(self.ctx), start: column(), indent_to: Null, }
    Close => self.ctx = self.ctx.prev.unwrap_or(self.ctx)
    _ => ()
  }
  (end, style)
}

///|
/// Start an incremental Clojure, ClojureScript or EDN document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    ctx: { prev: None, start: 0, indent_to: At(0), },
    last_token: None,
    tokenize: Base,
  }
}

///|
/// Preview the indentation of the next line.
pub fn State::indentation(self : State) -> Int32 {
  match self.ctx.indent_to {
    At(n) => n
    _ => self.ctx.start + 1
  }
}

///|
/// Highlight a line and retain its bracket, string and comment state.
/// Offsets count UTF-16 code units and fall on Unicode scalar boundaries.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let tab = if tab_size == 0 { 8 } else { tab_size }
  let mut col = 0
  @tokenizer.spans(line, pos => {
    let column = () => col
    let (after, style) = self.read_token(line, pos, pos, pos == 0, column)
    // A closing parenthesis ends a (comment ...) and is then read as a bracket.
    let (end, style) = if after == pos {
      self.read_token(line, pos, pos, pos == 0, column)
    } else {
      (after, style)
    }
    for i in pos..<end {
      col += if line[i] == '\t' { tab - col % tab } else { 1 }
    }
    (end, style)
  }).collect()
}

///|
/// Highlight a complete document with line-relative UTF-16 token spans.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
