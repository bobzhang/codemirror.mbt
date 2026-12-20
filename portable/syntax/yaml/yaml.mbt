///|
/// YAML as a `Mode[State]`.
///
/// Keys are properties and values are typed by their plain-scalar form:
/// numbers, booleans and null are told apart from strings, as in the YAML
/// 1.2 core schema plus the YAML 1.1 `yes`, `no`, `on` and `off`. Anchors,
/// aliases and tags, flow collections, comments and document markers are
/// recognized too.
///
/// Three things span lines, and the state records them: a block scalar
/// (`|` or `>`) continues while lines are indented past its parent node, a
/// quoted scalar continues to its closing quote, and flow collections
/// (`[...]`, `{...}`) continue to their closing brackets.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("yaml", initial={ block: Plain, flow: 0, }, tokenize_line~).with_folding([
      Indentation,
      LineComments("#", docs=None),
      Regions(prefix="#", start="region", end="endregion"),
    ],
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  block : Block
  /// How many flow collections are open.
  flow : Int32
}

///|
#derive(Eq, Hash, Debug)
priv enum Block {
  Plain
  /// A block scalar whose content is indented more than this column.
  Scalar(Int32)
  /// A quoted scalar left open, by its quote.
  Quoted(UInt16)
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let anchor : @syntax.Tag = @syntax.Tag::new(Variable).add(Declaration)

///|
let alias_tag : @syntax.Tag = @syntax.Tag::new(Variable)

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn is_flow_indicator(c : UInt16) -> Bool {
  c is (',' | '[' | ']' | '{' | '}')
}

///|
/// The mutable cursor over one line.
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  mut pos : Int32
  mut flow : Int32
  /// The column of the node that owns a block scalar started here.
  mut parent : Int32
}

///|
fn Line::at_end(self : Line) -> Bool {
  self.pos >= self.text.length()
}

///|
fn Line::peek(self : Line) -> UInt16 {
  self.text[self.pos]
}

///|
fn Line::char_at(self : Line, i : Int32) -> UInt16? {
  if i >= 0 && i < self.text.length() {
    Some(self.text[i])
  } else {
    None
  }
}

///|
fn Line::skip_spaces(self : Line) -> Unit {
  while !self.at_end() && is_space(self.peek()) {
    self.pos += 1
  }
}

///|
/// Whether the character at `i` ends a token: a space, the end of the
/// line, or in flow context a flow indicator.
fn Line::boundary(self : Line, i : Int32) -> Bool {
  match self.char_at(i) {
    None => true
    Some(c) => is_space(c) || (self.flow > 0 && is_flow_indicator(c))
  }
}

///|
fn Line::push(
  self : Line,
  start : Int32,
  end : Int32,
  tag : @syntax.Tag,
) -> Unit {
  self.sink.push(start, end, tag)
  self.pos = end
}

///|
fn Line::state(self : Line, block : Block) -> State {
  { block, flow: self.flow, }
}

///|
fn leading_spaces(text : StringView) -> Int32 {
  let mut i = 0
  while i < text.length() && text[i] == ' ' {
    i += 1
  }
  i
}

///|
fn is_blank(text : StringView) -> Bool {
  for c in text.code_units() {
    if !is_space(c) {
      return false
    }
  }
  true
}

///|
/// `---` or `...` at the start of a line, alone or before a space.
fn document_marker(text : StringView) -> Bool {
  match text {
    ['-', '-', '-'] | ['.', '.', '.'] => true
    ['-', '-', '-', ' ' | '\t', ..] | ['.', '.', '.', ' ' | '\t', ..] => true
    _ => false
  }
}

///|
fn tokenize_line(
  text : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let indent = leading_spaces(text)
  let line = Line::{ text, sink, pos: 0, flow: state.flow, parent: indent - 1, }
  match state.block {
    Scalar(parent) => {
      if is_blank(text) {
        return state
      }
      if indent > parent && !document_marker(text) {
        sink.push(indent, text.length(), string)
        return state
      }
    }
    Quoted(quote) => {
      guard line.quoted_body(quote) else { return state }
      return line.after_value()
    }
    Plain => ()
  }
  if line.flow > 0 {
    return line.flow_items()
  }
  line.pos = indent
  guard !line.at_end() else { return line.state(Plain) }
  if indent == 0 && document_marker(text) {
    line.push(0, 3, meta)
    line.parent = -1
    return line.node()
  }
  if indent == 0 && text[0] == '%' {
    // A directive, such as `%YAML 1.2`.
    line.push(0, text.length(), meta)
    return line.state(Plain)
  }
  // Sequence entries, explicit keys and explicit values: `- `, `? `, `: `.
  while !line.at_end() &&
        line.peek() is ('-' | '?' | ':') &&
        line.boundary(line.pos + 1) {
    line.parent = line.pos
    line.push(line.pos, line.pos + 1, punctuation)
    line.skip_spaces()
  }
  line.node()
}

///|
/// Anchors, tags and comments that may come before or between nodes.
/// Returns false at a comment, which ends the line.
fn Line::properties(self : Line) -> Bool {
  while true {
    self.skip_spaces()
    guard !self.at_end() else { return false }
    match self.peek() {
      '#' if self.pos == 0 || is_space(self.text[self.pos - 1]) => {
        self.push(self.pos, self.text.length(), comment)
        return false
      }
      '&' | '!' as c => {
        let start = self.pos
        let mut end = start + 1
        while !self.boundary(end) {
          end += 1
        }
        self.push(start, end, if c == '&' { anchor } else { type_ })
      }
      _ => return true
    }
  }
  false
}

///|
/// A node in block context, from `pos`: a key and its value, a scalar, a
/// block scalar header or a flow collection.
fn Line::node(self : Line) -> State {
  while self.properties() {
    let start = self.pos
    match self.peek() {
      '|' | '>' => {
        let mut end = start + 1
        while self.char_at(end) is Some('0'..<='9' | '+' | '-') {
          end += 1
        }
        self.push(start, end, punctuation)
        self.rest()
        return self.state(Scalar(self.parent))
      }
      '[' | '{' => return self.flow_items()
      '*' => {
        let mut end = start + 1
        while !self.boundary(end) {
          end += 1
        }
        self.push(start, end, alias_tag)
      }
      '"' | '\'' as quote => {
        guard self.quoted(quote, start) else {
          return self.state(Quoted(quote))
        }
        if self.key_indicator(adjacent=self.flow > 0) {
          self.parent = start
          continue
        }
        return self.after_value()
      }
      _ => {
        let end = self.plain_end()
        let trimmed = trim_end(self.text, start, end)
        if trimmed == start {
          // A lone `:` that starts nothing: a value indicator.
          self.push(start, start + 1, punctuation)
          self.parent = start
          continue
        }
        if self.char_at(end) == Some(':') {
          self.push(start, trimmed, property)
          self.parent = start
          ignore(self.key_indicator())
          continue
        }
        self.push(start, trimmed, scalar_tag(self.text[start:trimmed]))
      }
    }
  }
  self.state(Plain)
}

///|
/// The end of a plain scalar from `pos`: before `: `, ` #`, the line end,
/// or in flow context a flow indicator.
fn Line::plain_end(self : Line) -> Int32 {
  let n = self.text.length()
  let mut i = self.pos
  while i < n {
    let c = self.text[i]
    if c == ':' && self.boundary(i + 1) {
      break
    }
    if c == '#' && i > 0 && is_space(self.text[i - 1]) {
      break
    }
    if self.flow > 0 && is_flow_indicator(c) {
      break
    }
    i += 1
  }
  i
}

///|
fn trim_end(text : StringView, start : Int32, end : Int32) -> Int32 {
  let mut end = end
  while end > start && is_space(text[end - 1]) {
    end -= 1
  }
  end
}

///|
/// After a key or a quoted scalar: if `:` follows, as a value indicator,
/// push it and return true. After a quoted scalar in a flow collection (a
/// JSON-like key), `:` needs no space after it: `{"a":1}`.
fn Line::key_indicator(self : Line, adjacent~ : Bool = false) -> Bool {
  let save = self.pos
  self.skip_spaces()
  if !self.at_end() &&
    self.peek() == ':' &&
    (adjacent || self.boundary(self.pos + 1)) {
    self.push(self.pos, self.pos + 1, punctuation)
    true
  } else {
    self.pos = save
    false
  }
}

///|
/// Where the quoted scalar whose body starts at `from` closes: just past
/// its closing quote, or `None` when it runs past the line end.
fn Line::closing(self : Line, quote : UInt16, from : Int32) -> Int32? {
  let text = self.text
  let n = text.length()
  let mut i = from
  while i < n {
    let c = text[i]
    if c == quote {
      if quote == '\'' && i + 1 < n && text[i + 1] == '\'' {
        i += 2
        continue
      }
      return Some(i + 1)
    }
    i += if c == '\\' && quote == '"' { 2 } else { 1 }
  }
  None
}

///|
/// Push `start..end` of a quoted scalar as a string with its escapes, and
/// move past it.
fn Line::push_string(
  self : Line,
  quote : UInt16,
  start : Int32,
  end : Int32,
  opening~ : Bool = true,
) -> Unit {
  let text = self.text
  let mut run = start
  // Skip the opening quote, which is never part of an escape.
  let mut i = if opening { start + 1 } else { start }
  while i < end {
    let c = text[i]
    let escape_end = if quote == '"' && c == '\\' {
      escape_end(text, i).min(end)
    } else if quote == '\'' && c == '\'' && i + 1 < end && text[i + 1] == '\'' {
      i + 2
    } else {
      i + 1
    }
    if escape_end > i + 1 {
      self.sink.push(run, i, string)
      self.sink.push(i, escape_end, escape)
      run = escape_end
    }
    i = escape_end
  }
  self.sink.push(run, end, string)
  self.pos = end
}

///|
/// A quoted scalar whose opening quote is at `start`. A key, when `:`
/// follows, is one property; a value is a string. Returns false when it
/// runs past the line end.
fn Line::quoted(self : Line, quote : UInt16, start : Int32) -> Bool {
  match self.closing(quote, start + 1) {
    None => {
      self.push_string(quote, start, self.text.length())
      false
    }
    Some(end) => {
      self.pos = end
      let save = self.pos
      self.skip_spaces()
      let key = !self.at_end() &&
        self.peek() == ':' &&
        (self.flow > 0 || self.boundary(self.pos + 1))
      self.pos = save
      if key {
        self.push(start, end, property)
      } else {
        self.push_string(quote, start, end)
      }
      true
    }
  }
}

///|
/// The rest of a quoted scalar continued from the line above.
fn Line::quoted_body(self : Line, quote : UInt16) -> Bool {
  self.skip_spaces()
  let start = self.pos
  match self.closing(quote, start) {
    None => {
      self.push_string(quote, start, self.text.length(), opening=false)
      false
    }
    Some(end) => {
      self.push_string(quote, start, end, opening=false)
      true
    }
  }
}

///|
/// The end of the escape sequence at `at`, which holds a backslash.
fn escape_end(text : StringView, at : Int32) -> Int32 {
  let n = text.length()
  guard at + 1 < n else { return n }
  let digits = match text[at + 1] {
    'x' => 2
    'u' => 4
    'U' => 8
    _ => return at + 2
  }
  let mut end = at + 2
  while end < n &&
        end < at + 2 + digits &&
        text[end] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
    end += 1
  }
  end
}

///|
/// What may follow a complete value: in flow context more items, else
/// spaces and a comment.
fn Line::after_value(self : Line) -> State {
  if self.flow > 0 {
    return self.flow_items()
  }
  self.rest()
  self.state(Plain)
}

///|
/// Spaces and an optional comment to the end of the line.
fn Line::rest(self : Line) -> Unit {
  self.skip_spaces()
  if !self.at_end() && self.peek() == '#' {
    self.push(self.pos, self.text.length(), comment)
  }
}

///|
/// Flow collection items from `pos` to the end of the line. When the
/// outermost collection closes, the rest of the line is block context.
fn Line::flow_items(self : Line) -> State {
  while true {
    guard self.properties() else { break }
    let start = self.pos
    match self.peek() {
      '[' | '{' => {
        self.flow += 1
        self.push(start, start + 1, punctuation)
      }
      ']' | '}' => {
        if self.flow > 0 {
          self.flow -= 1
        }
        self.push(start, start + 1, punctuation)
        if self.flow == 0 {
          self.rest()
          break
        }
      }
      ',' => self.push(start, start + 1, punctuation)
      ':' | '?' if self.boundary(start + 1) =>
        self.push(start, start + 1, punctuation)
      '*' => {
        let mut end = start + 1
        while !self.boundary(end) {
          end += 1
        }
        self.push(start, end, alias_tag)
      }
      '"' | '\'' as quote => {
        guard self.quoted(quote, start) else {
          return self.state(Quoted(quote))
        }
        ignore(self.key_indicator(adjacent=true))
      }
      _ => {
        let end = self.plain_end()
        let trimmed = trim_end(self.text, start, end)
        let tag = if self.char_at(end) == Some(':') {
          property
        } else {
          scalar_tag(self.text[start:trimmed])
        }
        self.push(start, trimmed, tag)
        self.pos = if end == start { start + 1 } else { end }
      }
    }
  }
  self.state(Plain)
}

///|
/// The tag of a plain scalar: a number, a boolean or null, or a string.
fn scalar_tag(word : StringView) -> @syntax.Tag {
  match word {
    "~"
    | "null"
    | "Null"
    | "NULL"
    | "true"
    | "True"
    | "TRUE"
    | "false"
    | "False"
    | "FALSE"
    | "yes"
    | "Yes"
    | "YES"
    | "no"
    | "No"
    | "NO"
    | "on"
    | "On"
    | "ON"
    | "off"
    | "Off"
    | "OFF" => keyword
    _ => if is_number(word) { number } else { string }
  }
}

///|
fn is_number(word : StringView) -> Bool {
  lexmatch word with longest {
    re"^[+\-]?[0-9][0-9_]*(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?$" => true
    re"^[+\-]?\.[0-9]+(?:[eE][+\-]?[0-9]+)?$" => true
    re"^0o[0-7]+$" => true
    re"^0x[0-9a-fA-F]+$" => true
    re"^[+\-]?\.(?:inf|Inf|INF)$" => true
    re"^\.(?:nan|NaN|NAN)$" => true
    _ => false
  }
}
