///|
/// Gherkin feature files as a `Mode[State]`, in every dialect CodeMirror
/// knows.
///
/// A line is a tag line, a comment, a keyword line (`Feature:`,
/// `Scenario:`, `Given `, ...), a table row, a doc string delimiter, or
/// free description text. The state carries an open doc string, whether
/// the scenario is an outline (where `<name>` is a placeholder), and
/// whether the next table row is the header of an `Examples:` table.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "gherkin",
    initial={ doc: 0, steps: false, outline: false, header: false, },
    tokenize_line~,
  )
}

///|
/// The Gherkin mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
#derive(Eq, Hash, Debug)
struct State {
  /// The delimiter (`"` or `` ` ``) of the open doc string, or 0.
  doc : UInt16
  /// Inside a scenario or background, where lines may be steps. Outside
  /// one, a line such as `I want a refund` is description text, though
  /// Croatian spells a step `I `.
  steps : Bool
  /// Inside a `Scenario Outline:` and its examples.
  outline : Bool
  /// The next table row heads an `Examples:` table.
  header : Bool
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn skip_spaces(text : StringView, at : Int32) -> Int32 {
  let mut at = at
  while at < text.length() && text[at] is (' ' | '\t') {
    at += 1
  }
  at
}

///|
/// The end of `text` without trailing spaces and tabs, but not before `at`.
fn trimmed_end(text : StringView, at : Int32) -> Int32 {
  let mut end = text.length()
  while end > at && text[end - 1] is (' ' | '\t') {
    end -= 1
  }
  end
}

///|
/// The keyword at `at`, and its length.
fn keyword_at(text : StringView, at : Int32) -> (Kind, Int32)? {
  guard keywords.get(text[at]) is Some(group) else { return None }
  let rest = text[at:]
  for entry in group {
    let (word, kind) = entry
    if rest.has_prefix(word) {
      return Some((kind, word.length()))
    }
  }
  None
}

///|
/// Text from `at` to `end` that may hold `<placeholders>`: the text takes
/// `tag`, or is a gap when `tag` is `None`.
fn text(
  sink : @syntax.TokenSink,
  line : StringView,
  at : Int32,
  end : Int32,
  tag : @syntax.Tag?,
  outline : Bool,
  quotes : Bool,
) -> Unit {
  fn plain(from : Int32, to : Int32) {
    if tag is Some(tag) {
      sink.push(from, to, tag)
    }
  }

  let mut from = at
  let mut i = at
  while i < end {
    let c = line[i]
    let close : UInt16 = if c == '<' && outline {
      '>'
    } else if c == '"' && quotes {
      '"'
    } else {
      i += 1
      continue
    }
    let mut j = i + 1
    while j < end && line[j] != close {
      j += 1
    }
    // An opener without its closer is plain text.
    guard j < end else {
      i += 1
      continue
    }
    plain(from, i)
    sink.push(i, j + 1, if close == '>' { variable } else { string })
    i = j + 1
    from = i
  }
  plain(from, end)
}

///|
/// A table row from `at`: `|` separators and the cells between them.
fn row(
  sink : @syntax.TokenSink,
  line : StringView,
  at : Int32,
  state : State,
) -> Unit {
  let cell = if state.header { heading } else { string }
  let mut i = at
  let n = trimmed_end(line, at)
  while i < n {
    if line[i] == '|' {
      sink.push(i, i + 1, punctuation)
      i += 1
      continue
    }
    let start = skip_spaces(line, i)
    let mut end = start
    while end < n && line[end] != '|' {
      end += if line[end] == '\\' && end + 1 < n { 2 } else { 1 }
    }
    // The cell's text, its escapes and placeholders, without padding.
    let stop = trimmed_end(line[:end], start)
    let mut from = start
    let mut k = start
    while k < stop {
      if line[k] == '\\' && k + 1 < stop {
        text(sink, line, from, k, Some(cell), state.outline, false)
        sink.push(k, k + 2, escape)
        k += 2
        from = k
      } else {
        k += 1
      }
    }
    text(sink, line, from, stop, Some(cell), state.outline, false)
    i = end
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let at = skip_spaces(line, 0)
  let end = trimmed_end(line, at)
  if at == end {
    return state
  }
  let rest = line[at:end]
  let delimiter : UInt16 = match rest {
    ['"', '"', '"', ..] => '"'
    ['`', '`', '`', ..] => '`'
    _ => 0
  }
  if state.doc != 0 {
    if delimiter == state.doc {
      sink.push(at, at + 3, string)
      return { ..state, doc: 0, }
    }
    sink.push(at, end, string)
    return state
  }
  if delimiter != 0 {
    // An opening delimiter may name the content type: `"""json`.
    sink.push(at, at + 3, string)
    sink.push(skip_spaces(line, at + 3), end, meta)
    return { ..state, doc: delimiter, }
  }
  match rest {
    ['#', ..] => {
      lexmatch rest {
        (re"^#[ \t]*language[ \t]*:", after=_) => sink.push(at, end, meta)
        _ => sink.push(at, end, comment)
      }
      return state
    }
    ['@', ..] => {
      // Tags, then perhaps a comment.
      let mut i = at
      while i < end {
        if line[i] == '#' {
          sink.push(i, end, comment)
          break
        }
        let mut j = i
        while j < end && !(line[j] is (' ' | '\t')) {
          j += 1
        }
        if line[i] == '@' {
          sink.push(i, j, meta)
        }
        i = skip_spaces(line, j)
      }
      return state
    }
    ['|', ..] => {
      row(sink, line, at, state)
      return { ..state, header: false, }
    }
    _ => ()
  }
  guard keyword_at(line, at) is Some((kind, length)) &&
    (state.steps || !(kind is Step)) else {
    // Free description text.
    return state
  }
  let after = at + length
  // Step keywords end in the space their dialect requires.
  sink.push(at, trimmed_end(line[:after], at), keyword)
  let title = skip_spaces(line, after)
  match kind {
    Step => {
      text(sink, line, title, end, None, state.outline, true)
      state
    }
    _ => {
      let outline = match kind {
        Outline => true
        Examples | Step => state.outline
        Feature | Background | Rule | Scenario => false
      }
      text(sink, line, title, end, Some(heading), outline, false)
      let steps = !(kind is (Feature | Rule))
      { doc: 0, steps, outline, header: kind is Examples, }
    }
  }
}
