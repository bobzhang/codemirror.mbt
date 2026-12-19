///|
/// Textile as a `Mode[State]`.
///
/// A block starts with a signature such as `h1.`, `p(class).`, `bq.`,
/// `bc.`, `pre.`, `notextile.` or `fn1.`, and runs to the next blank line;
/// with `..` instead of `.` it is extended and runs to the next signature.
/// The state is the open block. Headings are headings, block quotes are
/// quotes, and code, preformatted and notextile blocks are strings. Outside
/// a signature, lines are list items, table rows, link definitions or
/// paragraph text.
///
/// Phrase modifiers close on the line they open on: `*strong*`,
/// `**bold**`, `_emphasis_`, `__italic__`, `??citation??`, `-deleted-`,
/// `+inserted+`, `@code@` and `==notextile==`. Links (`"text":url`),
/// images (`!src!`), footnote references (`[1]`), `(c)`-style symbols and
/// inline HTML tags are recognized too.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("textile", initial=Flow, tokenize_line~)
}

///|
/// The Textile mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The open block.
#derive(Eq, Hash, Debug)
enum State {
  /// Between blocks, or in a block that a line ends.
  Flow
  /// In a block started by a signature; `extended` (`..`) blocks run to
  /// the next signature, others to the next blank line.
  Block(Kind, extended~ : Bool)
}

///|
/// What a block signature starts.
#derive(Eq, Hash, Debug)
priv enum Kind {
  Paragraph
  Heading
  Quote
  Code
  Footnote
  /// A `table.` signature: the rows follow.
  Table
}

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let quote : @syntax.Tag = @syntax.Tag::new(Quote)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let strong : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
let deleted : @syntax.Tag = @syntax.Tag::new(Deleted)

///|
let inserted : @syntax.Tag = @syntax.Tag::new(Inserted)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let html_tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') || c >= 0x80
}

///|
fn trimmed_end(text : StringView) -> Int32 {
  let mut end = text.length()
  while end > 0 && is_space(text[end - 1]) {
    end -= 1
  }
  end
}

///|
/// The end of the bracketed group at `at` that `close` ends, or `None`.
fn group_end(text : StringView, at : Int32, close : UInt16) -> Int32? {
  let mut i = at + 1
  while i < text.length() {
    if text[i] == close {
      return Some(i + 1)
    }
    i += 1
  }
  None
}

///|
/// The end of block or cell attributes from `at`: `(class#id)`,
/// `{style}`, `[lang]` and the alignment marks `<`, `>`, `=`, `(`, `)`.
fn attributes_end(text : StringView, at : Int32) -> Int32 {
  let mut i = at
  while i < text.length() {
    let close : UInt16 = match text[i] {
      '(' => ')'
      '{' => '}'
      '[' => ']'
      '<' | '>' | '=' | ')' => {
        i += 1
        continue
      }
      _ => break
    }
    match group_end(text, i, close) {
      // `(` with no `)` is an indent mark.
      None if text[i] == '(' => i += 1
      None => break
      Some(end) => i = end
    }
  }
  i
}

///|
/// A block signature at the start of `text`: its kind, the end of its
/// name, the end of its attributes, and the end of its `.` or `..`.
fn signature(text : StringView) -> (Kind, Int32, Int32, Int32)? {
  let mut name = 0
  while name < text.length() && text[name] is ('a'..<='z' | '0'..<='9') {
    name += 1
  }
  let kind = match text[:name] {
    "h1" | "h2" | "h3" | "h4" | "h5" | "h6" => Heading
    "p" | "div" => Paragraph
    "table" => Table
    "bq" => Quote
    "bc" | "pre" | "notextile" => Code
    ['f', 'n', '0'..<='9', ..] as word => {
      for c in word[2:] {
        guard c is ('0'..<='9') else { return None }
      }
      Footnote
    }
    _ => return None
  }
  let attributes = attributes_end(text, name)
  guard attributes < text.length() && text[attributes] == '.' else {
    return None
  }
  let mut dot = attributes + 1
  if dot < text.length() && text[dot] == '.' {
    dot += 1
  }
  guard dot == text.length() || is_space(text[dot]) else { return None }
  Some((kind, name, attributes, dot))
}

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
}

///|
fn tokenize_line(
  text : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  Line::{ text, sink, }.tokenize(state)
}

///|
fn Line::tokenize(self : Line, state : State) -> State {
  let text = self.text
  let end = trimmed_end(text)
  if signature(text) is Some((kind, name, attributes, dot)) {
    let sink = self.sink
    let mark = if kind is Heading { heading } else { meta }
    sink.push(0, name, mark)
    sink.push(name, attributes, attribute)
    sink.push(attributes, dot, mark)
    let mut start = dot
    while start < end && is_space(text[start]) {
      start += 1
    }
    self.content(kind, start)
    return Block(kind, extended=dot - attributes == 2)
  }
  if end == 0 {
    return if state is Block(_, extended=true) { state } else { Flow }
  }
  if state is Block(kind, ..) {
    self.content(kind, 0)
    return state
  }
  self.flow()
  Flow
}

///|
/// A block's text from `start`.
fn Line::content(self : Line, kind : Kind, start : Int32) -> Unit {
  let end = trimmed_end(self.text)
  match kind {
    Heading => self.sink.push(start, end, heading)
    Code => self.sink.push(start, end, string)
    Quote => self.inline(start, end, Some(quote))
    Paragraph | Footnote => self.inline(start, end, None)
    Table if start < end && self.text[start] == '|' =>
      self.table_row(start, end)
    Table => self.inline(start, end, None)
  }
}

///|
/// A line outside any block: a list item, a table row, a link definition
/// or paragraph text.
fn Line::flow(self : Line) -> Unit {
  let text = self.text
  let sink = self.sink
  let end = trimmed_end(text)
  match text[0] {
    '*' | '#' => {
      let mut marker = 1
      while marker < end && text[marker] == text[0] {
        marker += 1
      }
      let attributes = attributes_end(text, marker)
      if attributes < end && is_space(text[attributes]) {
        sink.push(0, marker, punctuation)
        sink.push(marker, attributes, attribute)
        self.inline(attributes, end, None)
        return
      }
    }
    '|' => {
      self.table_row(0, end)
      return
    }
    '[' =>
      match group_end(text, 0, ']') {
        Some(close) if close > 2 &&
          close < end &&
          !text[1:close - 1].contains(" ") &&
          !is_space(text[close]) &&
          !(text[1] is ('0'..<='9')) => {
          sink.push(0, end, link)
          return
        }
        _ => ()
      }
    '-' if end > 1 && is_space(text[1]) =>
      // A definition list: `- term := definition`.
      match text[:end].find(":=") {
        Some(i) => {
          sink.push(0, 1, punctuation)
          self.inline(2, i, None)
          sink.push(i, i + 2, punctuation)
          self.inline(i + 2, end, None)
          return
        }
        None => ()
      }
    _ => ()
  }
  self.inline(0, end, None)
}

///|
/// `|_. heading | cell |`.
fn Line::table_row(self : Line, start : Int32, end : Int32) -> Unit {
  let text = self.text
  let sink = self.sink
  let mut at = start
  while at < end {
    // `at` is a `|`.
    sink.push(at, at + 1, punctuation)
    let mut cell = at + 1
    // Cell attributes: `_.`, `\2.`, `/3.`, `^.`, `~.`, `<.`, `(class).` ...
    let mut marks = cell
    while marks < end &&
          text[marks]
          is ('_' | '\\' | '/' | '^' | '~' | '<' | '>' | '=' | '0'..<='9') {
      marks += 1
    }
    let marks = attributes_end(text, marks)
    if marks > cell && marks < end && text[marks] == '.' {
      sink.push(cell, marks + 1, meta)
      cell = marks + 1
    }
    let mut stop = cell
    while stop < end && text[stop] != '|' {
      stop += 1
    }
    self.inline(cell, stop, None)
    at = stop
  }
}

///|
/// A phrase modifier's delimiter at `at`, its tag, and whether its text is
/// read for more markup.
fn phrase(
  text : StringView,
  at : Int32,
  to : Int32,
) -> (Int32, @syntax.Tag?, Bool)? {
  let c = text[at]
  let doubled = at + 1 < to && text[at + 1] == c
  match c {
    '*' => Some((if doubled { 2 } else { 1 }, Some(strong), true))
    '_' => Some((if doubled { 2 } else { 1 }, Some(emphasis), true))
    '?' if doubled => Some((2, Some(emphasis), true))
    '=' if doubled => Some((2, Some(string), false))
    '-' if !doubled => Some((1, Some(deleted), true))
    '+' => Some((1, Some(inserted), true))
    '@' => Some((1, Some(string), false))
    '^' | '~' | '%' => Some((1, None, true))
    _ => None
  }
}

///|
/// The start of the closing delimiter `text[at:at + size]` after
/// `from`, before `to`, or `None`.
fn phrase_close(
  text : StringView,
  at : Int32,
  size : Int32,
  from : Int32,
  to : Int32,
) -> Int32? {
  let delimiter = text[at:at + size]
  let mut j = from + 1
  while j + size <= to {
    if text[j:j + size] == delimiter &&
      !is_space(text[j - 1]) &&
      (j + size == to || !is_word(text[j + size])) &&
      (j + size == to || text[j + size] != text[at]) {
      return Some(j)
    }
    j += 1
  }
  None
}

///|
/// The end of a link target (a URL) at `at`, before `to`.
fn url_end(text : StringView, at : Int32, to : Int32) -> Int32 {
  let mut end = at
  while end < to && !is_space(text[end]) {
    end += 1
  }
  while end > at && text[end - 1] is ('.' | ',' | ';' | ':' | '!' | '?' | ')') {
    end -= 1
  }
  end
}

///|
/// Inline markup over `from..to`; ordinary text takes `plain`.
fn Line::inline(
  self : Line,
  from : Int32,
  to : Int32,
  plain : @syntax.Tag?,
) -> Unit {
  let text = self.text
  let sink = self.sink
  let mut i = from
  let mut run = from
  fn flush(end : Int32) {
    if plain is Some(tag) {
      sink.push(run, end, tag)
    }
  }

  while i < to {
    let c = text[i]
    let before_ok = i == from || !is_word(text[i - 1])
    let mut end = None
    // Phrase modifiers.
    if before_ok && phrase(text, i, to) is Some((size, tag, nested)) {
      let open_end = i + size
      if open_end < to &&
        !is_space(text[open_end]) &&
        phrase_close(text, i, size, open_end, to) is Some(close) {
        flush(i)
        let inner = match tag {
          Some(tag) => Some(tag)
          None => plain
        }
        if inner is Some(tag) {
          sink.push(i, open_end, tag)
        }
        if nested {
          self.inline(open_end, close, inner)
        } else if inner is Some(tag) {
          sink.push(open_end, close, tag)
        }
        if inner is Some(tag) {
          sink.push(close, close + size, tag)
        }
        end = Some(close + size)
      }
    }
    if end is None {
      end = match c {
        // `"text":url`
        '"' if before_ok =>
          match text[i + 1:to].find("\":") {
            Some(offset) if offset > 0 => {
              let target = i + 1 + offset + 2
              let stop = url_end(text, target, to)
              if stop > target {
                flush(i)
                sink.push(i, stop, link)
                Some(stop)
              } else {
                None
              }
            }
            _ => None
          }
        // `!image.png(alt)!` and `!image.png!:url`
        '!' if before_ok && i + 1 < to && !is_space(text[i + 1]) =>
          match text[i + 1:to].find("!") {
            Some(offset) if offset > 0 &&
              !text[i + 1:i + 1 + offset].contains(" ") => {
              let mut stop = i + 1 + offset + 1
              if stop < to && text[stop] == ':' {
                stop = url_end(text, stop + 1, to)
              }
              flush(i)
              sink.push(i, stop, link)
              Some(stop)
            }
            _ => None
          }
        // `[1]` footnote references.
        '[' =>
          match group_end(text[:to], i, ']') {
            Some(close) if close > i + 2 &&
              text[i + 1:close - 1].iter().all(d => d is ('0'..<='9')) => {
              flush(i)
              sink.push(i, close, link)
              Some(close)
            }
            _ => None
          }
        // `(c)`, `(r)` and `(tm)`.
        '(' => {
          let rest = text[i:to].to_lower()
          let size = if rest.has_prefix("(c)") || rest.has_prefix("(r)") {
            3
          } else if rest.has_prefix("(tm)") {
            4
          } else {
            0
          }
          if size > 0 {
            flush(i)
            sink.push(i, i + size, escape)
            Some(i + size)
          } else {
            None
          }
        }
        '<' if i + 1 < to &&
          text[i + 1] is ('a'..<='z' | 'A'..<='Z' | '/' | '!') =>
          match group_end(text[:to], i, '>') {
            Some(close) => {
              flush(i)
              sink.push(i, close, html_tag)
              Some(close)
            }
            None => None
          }
        _ => None
      }
    }
    match end {
      Some(end) => {
        i = end
        run = end
      }
      None => i += 1
    }
  }
  flush(to)
}
