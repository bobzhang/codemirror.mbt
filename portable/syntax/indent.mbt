///|
/// What a line's indentation should be, as a language answers.
#derive(Eq, Hash, Debug)
pub(all) enum Indent {
  /// This visual column.
  Column(Int32)
  /// No opinion: the editor's fallback, the previous line's indentation.
  Default
  /// Leave the line's whitespace as it is, even when re-indenting.
  Keep
  /// CodeMirror's `Pass`: keep an ordinary line as it is, clear a blank
  /// line, and use the previous line's indentation when re-indenting on
  /// purpose.
  Pass
}

///|
/// What indentation depends on besides the text: the indent unit, the tab
/// size, and the column a document's top level starts at. A change of any
/// of them invalidates every saved indentation state.
#derive(Eq, Hash, Debug)
pub struct IndentConfig {
  unit : Int32
  tab_size : Int32
  base : Int32
}

///|
pub fn IndentConfig::new(
  unit~ : Int32 = 2,
  tab_size~ : Int32 = 4,
  base~ : Int32 = 0,
) -> IndentConfig {
  guard unit > 0 && tab_size > 0 && base >= 0 else {
    abort("indent unit and tab size must be positive, base not negative")
  }
  { unit, tab_size, base, }
}

///|
/// The line being indented: its text, and the text after its leading
/// whitespace, where the answer often looks (`}`, `else`). Whitespace is
/// JavaScript's `\s`, as CodeMirror's `/^\s*/`.
pub struct Target {
  text : StringView
  after : StringView
}

///|
pub fn Target::new(text : StringView) -> Target {
  { text, after: text[leading_length(text):], }
}

///|
/// How many code units of whitespace start `text`.
fn leading_length(text : StringView) -> Int32 {
  let mut i = 0
  while i < text.length() && is_js_space(text[i]) {
    i += 1
  }
  i
}

///|
/// One finished line, as an indenter's `advance` reads it.
///
/// `tokens` are the line's own: every part of a token inside a range an
/// embedded language tokenized is removed, so an indenter never counts a
/// foreign language's brackets. `indent` is the visual width of the line's
/// leading whitespace (JavaScript's `\s`); `blank` says the line has
/// nothing else. Columns count UTF-16 code units, with tab stops every
/// `tab_size` columns, as CodeMirror's `countColumn` does.
pub struct LineFacts {
  text : StringView
  tokens : ArrayView[Token]
  indent : Int32
  tab_size : Int32
  blank : Bool
  /// The embedded ranges, sorted and merged.
  priv embedded : Array[(Int32, Int32)]
}

///|
/// The facts of `text` with `tokens` written for it, leaving out what lies
/// inside `embedded` (as `TokenSink::embedded` gives it; any order and
/// overlap is accepted).
pub fn LineFacts::new(
  text : StringView,
  tokens : ArrayView[Token],
  tab_size~ : Int32 = 4,
  embedded~ : ArrayView[(Int32, Int32)] = [],
) -> LineFacts {
  guard tab_size > 0 else { abort("tab size must be positive") }
  let length = leading_length(text)
  let ranges = merge(embedded)
  {
    text,
    tokens: clip(tokens, ranges)[:],
    indent: column_of(text, length, tab_size),
    tab_size,
    blank: length == text.length(),
    embedded: ranges,
  }
}

///|
/// `ranges` sorted, without empty ones, overlapping and touching ones
/// merged.
fn merge(ranges : ArrayView[(Int32, Int32)]) -> Array[(Int32, Int32)] {
  let sorted = ranges.to_owned()
  sorted.sort_by((a, b) => a.0.compare(b.0))
  let merged : Array[(Int32, Int32)] = []
  for range in sorted {
    guard range.1 > range.0 else { continue }
    match merged.last() {
      Some((start, end)) if range.0 <= end =>
        merged[merged.length() - 1] = (
          start,
          if range.1 > end {
            range.1
          } else {
            end
          },
        )
      _ => merged.push(range)
    }
  }
  merged
}

///|
/// `tokens`, in order, without the parts inside `ranges`, which are sorted
/// and merged: one pass over both.
fn clip(
  tokens : ArrayView[Token],
  ranges : Array[(Int32, Int32)],
) -> Array[Token] {
  if ranges.length() == 0 {
    return tokens.to_owned()
  }
  let out = []
  let mut first = 0
  for token in tokens {
    // Ranges that end before this token end before every later one.
    while first < ranges.length() && ranges[first].1 <= token.start {
      first += 1
    }
    let mut from = token.start
    for k in first..<ranges.length() {
      let (start, end) = ranges[k]
      if start >= token.end {
        break
      }
      if start > from {
        out.push({ start: from, end: start, tag: token.tag, })
      }
      if end > from {
        from = end
      }
    }
    if from < token.end {
      out.push({ start: from, end: token.end, tag: token.tag, })
    }
  }
  out
}

///|
/// The visual column of `offset` in the line, with tab stops every
/// `tab_size` columns.
pub fn LineFacts::column(self : LineFacts, offset : Int32) -> Int32 {
  column_of(self.text, offset, self.tab_size)
}

///|
fn column_of(text : StringView, offset : Int32, tab_size : Int32) -> Int32 {
  column_from(text, 0, 0, offset, tab_size)
}

///|
/// The column of `offset`, counting on from column `column` at offset
/// `from`: for walking a line left to right without rescanning it.
fn column_from(
  text : StringView,
  from : Int32,
  column : Int32,
  offset : Int32,
  tab_size : Int32,
) -> Int32 {
  let mut column = column
  let end = if offset < text.length() { offset } else { text.length() }
  for i in from..<end {
    if text[i] == '\t' {
      column += tab_size - column % tab_size
    } else {
      column += 1
    }
  }
  column
}

///|
/// The code units of the line's tokens of the given types, with their
/// offsets: where an indenter counts brackets.
pub fn LineFacts::structural(
  self : LineFacts,
  types~ : ArrayView[TokenType] = [Punctuation],
) -> Iter[(Int32, UInt16)] {
  let tokens = self.tokens
  let text = self.text
  let mut k = 0
  let mut i = 0
  Iter(() => {
    while k < tokens.length() {
      let token = tokens[k]
      if types.contains(token.tag.token_type()) {
        if i < token.start {
          i = token.start
        }
        if i < token.end {
          let at = i
          i += 1
          return Some((at, text[at]))
        }
      }
      k += 1
    }
    None
  })
}

///|
/// The token containing offset `at`, by binary search.
fn LineFacts::token_at(self : LineFacts, at : Int32) -> Token? {
  let tokens = self.tokens
  let mut low = 0
  let mut high = tokens.length()
  while low < high {
    let mid = low + (high - low) / 2
    let token = tokens[mid]
    if token.end <= at {
      low = mid + 1
    } else if token.start > at {
      high = mid
    } else {
      return Some(token)
    }
  }
  None
}

///|
/// Whether offset `at` lies in a comment token of the line.
pub fn LineFacts::in_comment(self : LineFacts, at : Int32) -> Bool {
  self.token_at(at) is Some(token) && token.tag.token_type() == Comment
}

///|
/// Whether the line has code of its own at or after offset `from`: not
/// whitespace, a comment, or text an embedded language tokenized.
pub fn LineFacts::code_from(self : LineFacts, from : Int32) -> Bool {
  let text = self.text
  let mut i = from
  while i < text.length() {
    if is_js_space(text[i]) {
      i += 1
      continue
    }
    if self.token_at(i) is Some(token) {
      if token.tag.token_type() != Comment {
        return true
      }
      i = token.end
      continue
    }
    let inside = self.embedded.binary_search_by(range => {
      if range.1 <= i {
        -1
      } else if range.0 > i {
        1
      } else {
        0
      }
    })
    match inside {
      Ok(k) => i = self.embedded[k].1
      Err(_) => return true
    }
  }
  false
}

///|
/// A language's indentation, over its own immutable state `I`.
///
/// `I` must be immutable, compare and hash by value, and hold no line
/// numbers: equal `I` and equal lexical state at a line start mean every
/// later answer is equal. Each function sees the lexical states (`S`) of
/// its line, so "inside a comment or a string" is each language's own
/// decision.
pub struct Indenter[S, I] {
  /// The state at the start of a document.
  initial : (IndentConfig) -> I
  /// The state after a line, from the state before it, the lexical states
  /// before and after it, and its facts.
  advance : (I, S, LineFacts, S, IndentConfig) -> I
  /// The indentation of a line, from the state and lexical state at its
  /// start.
  suggest : (I, S, Target, IndentConfig) -> Indent
  /// What typed text re-indents the line.
  electric : Electric
}

///|
pub fn[S, I] Indenter::new(
  initial~ : (IndentConfig) -> I,
  advance~ : (I, S, LineFacts, S, IndentConfig) -> I,
  suggest~ : (I, S, Target, IndentConfig) -> Indent,
  electric~ : Electric = Electric::none(),
) -> Indenter[S, I] {
  { initial, advance, suggest, electric, }
}
