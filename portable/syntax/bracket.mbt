///|
/// Indentation by brackets alone, for languages whose CodeMirror 5
/// indenter is little more than that: one unit inside each open bracket,
/// a closer back at its opener's line, contents after an aligning opener
/// lined up after it.
///
/// Brackets count only in tokens of the `structural` types (punctuation by
/// default), never in strings, comments or embedded languages.
struct BracketRules {
  openers : Array[UInt16]
  closers : Array[UInt16]
  align : Array[UInt16]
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
///
/// Brackets are characters of the Basic Multilingual Plane, one code unit
/// each.
pub fn BracketRules::new(
  pairs~ : String = "()[]{}",
  align~ : String = "",
  outdent~ : Array[String] = [],
  continues? : (LineFacts) -> Bool,
  structural~ : Array[TokenType] = [Punctuation],
) -> BracketRules {
  let units = bmp_units(pairs)
  guard units.length() % 2 == 0 else {
    abort("bracket pairs must alternate opener and closer")
  }
  let openers = []
  let closers = []
  for i = 0; i < units.length(); i = i + 2 {
    guard units[i] != units[i + 1] else {
      abort("a bracket's opener and closer must differ")
    }
    openers.push(units[i])
    closers.push(units[i + 1])
  }
  {
    openers,
    closers,
    align: bmp_units(align),
    outdent: outdent.copy(),
    continues,
    structural: structural.copy(),
  }
}

///|
fn bmp_units(text : String) -> Array[UInt16] {
  let units = []
  for i in 0..<text.length() {
    let unit = text[i]
    guard !(unit.is_leading_surrogate() || unit.is_trailing_surrogate()) else {
      abort("brackets must be characters of the Basic Multilingual Plane")
    }
    units.push(unit)
  }
  units
}

///|
/// The state `BracketRules` keeps between lines: the open brackets, each
/// as its closer, and whether the last line left a statement unfinished.
#derive(Eq, Hash, Debug)
struct BracketState {
  frames : Frames[UInt16]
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
  let closers = StringBuilder()
  for unit in self.closers {
    closers.write_char(unit.unsafe_to_char())
  }
  Indenter::new(
    initial=_ => bracket_start,
    advance=(state, _, facts, _, _) => self.advance(state, facts),
    suggest=(state, _, target, config) => self.suggest(state, target, config),
    // One kind of trigger: closers anywhere, or, with outdent words, a
    // closer or an outdent word alone before the cursor.
    electric=if self.outdent.is_empty() {
      Electric::new(chars=closers.to_string())
    } else {
      Electric::new(
        words=self.closers.map(unit => unit.unsafe_to_char().to_string()) +
          self.outdent,
      )
    },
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
  // Columns count on from the last bracket, so a line is read once.
  let mut last = 0
  let mut column = 0
  // How many brackets of each kind are open, counted on the first closer.
  let mut open = None
  for unit in facts.structural(types=self.structural) {
    let (at, code) = unit
    if self.closers.search(code) is Some(k) {
      let counts = match open {
        Some(counts) => counts
        None => {
          let counts = self.count(frames)
          open = Some(counts)
          counts
        }
      }
      frames = self.close(frames, k, counts).0
    } else if self.openers.search(code) is Some(i) {
      if open is Some(counts) {
        counts[i] += 1
      }
      column = column_from(facts.text, last, column, at, facts.tab_size)
      last = at
      frames = frames.push(
        Frame::new(
          self.closers[i],
          base=facts.indent,
          column~,
          aligned=self.align.contains(code) && facts.code_from(at + 1),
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
/// How many frames of each kind `frames` holds, by closer index.
fn BracketRules::count(
  self : BracketRules,
  frames : Frames[UInt16],
) -> Array[Int32] {
  let counts = Array::make(self.closers.length(), 0)
  for frame in frames.iter() {
    if self.closers.search(frame.kind) is Some(k) {
      counts[k] += 1
    }
  }
  counts
}

///|
/// Close the nearest frame of closer `k`, dropping the frames above it,
/// and return the stack below it with the frame closed. A closer that
/// closes nothing leaves the stack as it is. `counts` says how many of each
/// kind are open and is kept up to date, so this takes constant time plus
/// one step per frame removed.
fn BracketRules::close(
  self : BracketRules,
  frames : Frames[UInt16],
  k : Int32,
  counts : Array[Int32],
) -> (Frames[UInt16], Frame[UInt16]?) {
  if counts[k] == 0 {
    return (frames, None)
  }
  let mut at = frames
  while at.top() is Some(frame) {
    at = at.pop()
    if self.closers.search(frame.kind) is Some(j) {
      counts[j] -= 1
    }
    if frame.kind == self.closers[k] {
      return (at, Some(frame))
    }
  }
  (at, None)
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
  // bracket they close was opened. As in `advance`, each closes the
  // nearest bracket of its kind, dropping any left open above it, and one
  // that closes nothing is passed over.
  let mut frames = state.frames
  let mut closed = None
  let mut i = 0
  let mut open = None
  while i < after.length() && self.closers.search(after[i]) is Some(k) {
    let counts = match open {
      Some(counts) => counts
      None => {
        let counts = self.count(frames)
        open = Some(counts)
        counts
      }
    }
    let (below, frame) = self.close(frames, k, counts)
    if frame is Some(_) {
      closed = frame
    }
    frames = below
    i += 1
    while i < after.length() && is_js_space(after[i]) {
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
