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
/// spaces and tabs, where the answer often looks (`}`, `else`).
pub struct Target {
  text : StringView
  after : StringView
}

///|
pub fn Target::new(text : StringView) -> Target {
  let (_, length) = leading_whitespace(text)
  { text, after: text[length:], }
}

///|
/// One finished line, as an indenter's `advance` reads it.
///
/// `tokens` are the line's own: every part of a token inside a range an
/// embedded language tokenized is removed, so an indenter never counts a
/// foreign language's brackets. `indent` is the visual width of the line's
/// leading whitespace; `blank` says the line has nothing else.
pub struct LineFacts {
  text : StringView
  tokens : ArrayView[Token]
  indent : Int32
  tab_size : Int32
  blank : Bool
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
  let (indent, length) = leading_whitespace(text, tab_size~)
  {
    text,
    tokens: clip(tokens, embedded)[:],
    indent,
    tab_size,
    blank: length == text.length(),
  }
}

///|
/// `tokens` without the parts inside `ranges`.
fn clip(
  tokens : ArrayView[Token],
  ranges : ArrayView[(Int32, Int32)],
) -> Array[Token] {
  if ranges.length() == 0 {
    return tokens.to_owned()
  }
  // Sorted and merged, so that one pass over each token is enough.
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
  let out = []
  for token in tokens {
    let mut from = token.start
    for range in merged {
      if range.1 <= from {
        continue
      }
      if range.0 >= token.end {
        break
      }
      if range.0 > from {
        out.push({ start: from, end: range.0, tag: token.tag, })
      }
      from = range.1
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
  let mut column = 0
  let end = if offset < text.length() { offset } else { text.length() }
  for i in 0..<end {
    if text[i] == '\t' {
      column += tab_size - column % tab_size
    } else if !text[i].is_trailing_surrogate() {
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
/// Whether offset `at` lies in a comment token of the line.
pub fn LineFacts::in_comment(self : LineFacts, at : Int32) -> Bool {
  for token in self.tokens {
    if token.start <= at && at < token.end {
      return token.tag.token_type() == Comment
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
