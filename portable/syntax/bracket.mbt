///|
/// Indentation by brackets alone, for languages whose CodeMirror 5
/// indenter is little more than that: one unit inside each open bracket,
/// a closer back at its opener's line, contents after an aligning opener
/// lined up after it.
///
/// Brackets count only in tokens of the `structural` types (punctuation by
/// default), never in strings, comments or embedded languages.
struct BracketRules {
  openers : String
  closers : String
  align : String
  outdent : Array[String]
  continues : ((LineFacts) -> Bool)?
  structural : Array[TokenType]
}

///|
/// - `pairs`: opener and closer characters, alternating: `"()[]{}"`.
/// - `align`: the openers whose contents line up after them when code
///   follows them on their line, as `foo(a,` puts the next line under `a`'s
///   column.
/// - `outdent`: words that, starting a line, take one unit off it (`else`).
/// - `continues`: whether a line leaves a statement unfinished, so that the
///   next line is indented one unit more.
pub fn BracketRules::new(
  pairs~ : String = "()[]{}",
  align~ : String = "",
  outdent~ : Array[String] = [],
  continues? : (LineFacts) -> Bool,
  structural~ : Array[TokenType] = [Punctuation],
) -> BracketRules {
  let openers = StringBuilder()
  let closers = StringBuilder()
  let units = pairs.to_array()
  guard units.length() % 2 == 0 else {
    abort("bracket pairs must alternate opener and closer")
  }
  for i = 0; i < units.length(); i = i + 2 {
    guard units[i] != units[i + 1] else {
      abort("a bracket's opener and closer must differ")
    }
    openers.write_char(units[i])
    closers.write_char(units[i + 1])
  }
  {
    openers: openers.to_string(),
    closers: closers.to_string(),
    align,
    outdent: outdent.copy(),
    continues,
    structural: structural.copy(),
  }
}

///|
/// The state `BracketRules` keeps between lines: the open brackets, each
/// as its closer, and whether the last line left a statement unfinished.
#derive(Eq, Hash, Debug)
struct BracketState {
  frames : Frames[Char]
  continued : Bool
}

///|
let bracket_start : BracketState = {
  frames: Frames::empty(),
  continued: false,
}

///|
/// These rules as an indenter, over any lexical state.
pub fn[S] BracketRules::indenter(
  self : BracketRules,
) -> Indenter[S, BracketState] {
  Indenter::new(
    initial=_ => bracket_start,
    advance=(state, _, facts, _, _) => self.advance(state, facts),
    suggest=(state, _, target, config) => self.suggest(state, target, config),
    electric=Electric::new(chars=self.closers, words=self.outdent),
  )
}

///|
fn BracketRules::advance(
  self : BracketRules,
  state : BracketState,
  facts : LineFacts,
) -> BracketState {
  if facts.blank {
    return state
  }
  let mut frames = state.frames
  for unit in facts.structural(types=self.structural) {
    let (at, code) = unit
    guard code.to_char() is Some(c) else { continue }
    if self.closers.contains_char(c) {
      frames = frames.pop_to(closer => closer == c)
    } else if self.openers.find(c.to_string()) is Some(i) {
      let closer = self.closers.get_char(i).unwrap()
      frames = frames.push(
        Frame::new(
          closer,
          base=facts.indent,
          column=facts.column(at),
          aligned=self.align.contains_char(c) && code_follows(facts, at + 1),
        ),
      )
    }
  }
  let continued = match self.continues {
    Some(continues) => continues(facts)
    None => false
  }
  if physical_equal(frames, state.frames) && continued == state.continued {
    state
  } else {
    { frames, continued, }
  }
}

///|
/// Whether code, not a comment or the end of the line, follows offset
/// `from` after spaces and tabs.
fn code_follows(facts : LineFacts, from : Int32) -> Bool {
  let text = facts.text
  let mut i = from
  while i < text.length() && text[i] is (' ' | '\t') {
    i += 1
  }
  i < text.length() && !facts.in_comment(i)
}

///|
fn BracketRules::suggest(
  self : BracketRules,
  state : BracketState,
  target : Target,
  config : IndentConfig,
) -> Indent {
  let after = target.after
  // Closers at the start of the line: the line goes where the outermost
  // bracket they close was opened. Each closes the nearest bracket of its
  // kind, as in `advance`, dropping any left open above it.
  let mut frames = state.frames
  let mut closed = None
  let mut i = 0
  while i < after.length() {
    guard after[i].to_char() is Some(c) && self.closers.contains_char(c) else {
      break
    }
    guard frames.iter().find_first(frame => frame.kind == c) is Some(frame) else {
      break
    }
    closed = Some(frame)
    frames = frames.pop_to(kind => kind == c)
    i += 1
    while i < after.length() && after[i] is (' ' | '\t') {
      i += 1
    }
  }
  if closed is Some(frame) {
    return Column(if frame.aligned { frame.column } else { frame.base })
  }
  let (column, floor) = match state.frames.top() {
    None => (config.base, config.base)
    Some(frame) if frame.aligned => (frame.column + 1, frame.column + 1)
    Some(frame) => (frame.base + config.unit, frame.base)
  }
  let column = if state.continued { column + config.unit } else { column }
  if starts_with_word(after, self.outdent) && column - config.unit >= floor {
    Column(column - config.unit)
  } else {
    Column(column)
  }
}

///|
/// Whether `text` starts with one of `words`, as a whole word.
fn starts_with_word(text : StringView, words : Array[String]) -> Bool {
  for word in words {
    if text.has_prefix(word) {
      match text.get(word.length()) {
        Some(c) if c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') => ()
        _ => return true
      }
    }
  }
  false
}
