// Indentation by rules, the way Monaco (VS Code's editor) indents.

///|
/// A language's indentation as rules, the way Monaco (VS Code's editor)
/// indents: a line's indentation is worked out when it is asked for, from
/// the lines above it, and nothing is kept from line to line, so
/// highlighting does no indentation work. Like Monaco's, the answer is a
/// good guess, not a parse: rules look at a few nearby lines.
///
/// Unlike Monaco's regular expressions, the rules read tokens: brackets
/// and keywords inside strings, comments and embedded languages never
/// count.
///
/// A line is indented by the first of these that applies:
///
/// 1. A line starting in a lexical state that `literal` answers for (inside
///    a block comment or a multi-line string) gets that answer, except that
///    a comment's line starting with `*` lines up under the comment's
///    first line where `stars` says so.
/// 2. A line starting with closing brackets goes where the line holding the
///    outermost one's opener goes.
/// 3. A line that `inside` places (a `case` label) goes that many levels
///    in from the line holding its innermost open bracket.
/// 4. Otherwise the reference line decides: the nearest line above with
///    code that does not start in a literal state. Its anchor is the line
///    itself, or the line holding the opener of a bracket it closes. The
///    line goes:
///    - one level in from the anchor when the reference line leaves a
///      bracket open, or `indent_after` or `indent_next` says so (but a line
///      starting with `{` after an `indent_next` header stays at the
///      header's level, for braces on their own line);
///    - one level in from where the anchor's statement started when the
///      reference line `continues` its statement, or the line itself is
///      `continued`;
///    - else where the anchor's statement started.
///
/// A statement starts where the lines before it stop carrying it on: going
/// up from a line, a line that is `continued`, or that follows an
/// `indent_next` or `continues` line, belongs to the statement above.
struct IndentRules[S] {
  openers : Array[UInt16]
  closers : Array[UInt16]
  structural : Array[TokenType]
  indent_after : (LineFacts) -> Bool
  indent_next : (LineFacts) -> Bool
  continues : (LineFacts) -> Bool
  continued : (LineFacts) -> Bool
  inside : (LineFacts) -> Int32?
  literal : (S) -> Indent?
  stars : (S) -> Bool
  electric : Electric
}

///|
/// - `brackets`: opener and closer characters, alternating: `"()[]{}"`.
///   They count only in tokens of the `structural` types (punctuation by
///   default).
/// - `indent_after`: the line after this one goes one level in, beyond what
///   open brackets say (a `case 1:` label, Python's `if x:`).
/// - `indent_next`: only the next line goes one level in: a header whose
///   body is a single line, such as a brace-less `if (x)` or `else`.
/// - `continues`: the line leaves its statement unfinished (it ends with an
///   operator): the next line goes one level in from where the statement
///   started, and so do the statement's later lines.
/// - `continued`: the line carries on the statement above it (it starts with
///   `.` or an operator): one level in from where the statement started.
/// - `inside`: how many levels in from its innermost open bracket a line
///   goes, whatever the lines above say (`case` labels: 1).
/// - `literal`: the answer for a line starting in this lexical state, when
///   the state decides it: inside a block comment or a multi-line string,
///   usually `Pass` (keep the line; on Enter, take the previous line's
///   indentation). Such lines are never a reference line.
/// - `stars`: the lexical states inside a block comment where a line
///   starting with `*` lines up one column in from the line the comment
///   started on, as JSDoc's do.
/// - `electric`: what typed text re-indents the line: by default, typing a
///   closer.
///
/// Brackets are characters of the Basic Multilingual Plane, one code unit
/// each.
pub fn[S] IndentRules::new(
  brackets~ : String = "()[]{}",
  structural~ : Array[TokenType] = [Punctuation],
  indent_after~ : (LineFacts) -> Bool = _ => false,
  indent_next~ : (LineFacts) -> Bool = _ => false,
  continues~ : (LineFacts) -> Bool = _ => false,
  continued~ : (LineFacts) -> Bool = _ => false,
  inside~ : (LineFacts) -> Int32? = _ => None,
  literal~ : (S) -> Indent? = _ => None,
  stars~ : (S) -> Bool = _ => false,
  electric? : Electric,
) -> IndentRules[S] {
  let units = bmp_units(brackets)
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
  let electric = match electric {
    Some(electric) => electric
    None => {
      let chars = StringBuilder()
      for unit in closers {
        chars.write_char(unit.unsafe_to_char())
      }
      Electric::new(chars=chars.to_string())
    }
  }
  {
    openers,
    closers,
    structural: structural.copy(),
    indent_after,
    indent_next,
    continues,
    continued,
    inside,
    literal,
    stars,
    electric,
  }
}

///|
/// What typed text re-indents a line.
pub fn[S] IndentRules::electric(self : IndentRules[S]) -> Electric {
  self.electric
}

///|
/// The rules over another state type, read through `lookup`.
fn[S, T] IndentRules::map_state(
  self : IndentRules[S],
  lookup : (T) -> S,
) -> IndentRules[T] {
  let literal = self.literal
  let stars = self.stars
  {
    openers: self.openers,
    closers: self.closers,
    structural: self.structural,
    indent_after: self.indent_after,
    indent_next: self.indent_next,
    continues: self.continues,
    continued: self.continued,
    inside: self.inside,
    literal: state => literal(lookup(state)),
    stars: state => stars(lookup(state)),
    electric: self.electric,
  }
}

///|
/// A line above the one being indented, as an editor kept it: its whole
/// text, where this language's part of it starts (text before `from`
/// belongs to a host language), and the lexical state at that start.
pub(all) struct Above {
  text : StringView
  from : Int32
  before : TokenizerState
}

///|
/// The indentation of `target`, a line's text or the text after its leading
/// whitespace, which starts in lexical state `before`, by this tokenizer's
/// rules (`Mode::with_indent_rules`): `None` when it has none. `above` gives
/// the lines above the target, nearest first; only as many are read as the
/// rules need, usually a few. Its lines' states must be this tokenizer's.
pub fn Tokenizer::indent(
  self : Tokenizer,
  target : StringView,
  before : TokenizerState,
  above : Iter[Above],
  config : IndentConfig,
) -> Indent? {
  guard self.rules is Some(rules) else { return None }
  let walk : Walk = {
    tokenizer: self,
    rules,
    config,
    above,
    lines: [],
    more: true,
  }
  if (rules.literal)(before) is Some(answer) {
    // A `*` line of a block comment, under the comment's first line.
    if (rules.stars)(before) &&
      Target::new(target).after is ['*', ..] &&
      walk.reference(0) is Some(start) {
      return Some(Column(walk.indent_of(start) + 1))
    }
    return Some(answer)
  }
  Some(walk.suggest(walk.read(target, 0, before)))
}

///|
/// A line the rules read, with its brackets summed up.
priv struct RuleLine {
  facts : LineFacts
  // The structural brackets in order: true for an opener.
  marks : Array[Bool]
  // Closers before any code: the line was placed for them.
  leading : Int32
  // Closers after code that no opener on the line matches.
  unmatched : Int32
  // Openers that no closer on the line matches.
  open : Int32
  // Whether the line's code starts with `{`.
  brace_first : Bool
  // Whether the line starts in a lexical state `literal` answers for.
  literal : Bool
}

///|
/// One answer's walk up the lines above the target, reading each line once.
priv struct Walk {
  tokenizer : Tokenizer
  rules : IndentRules[TokenizerState]
  config : IndentConfig
  above : Iter[Above]
  // The lines read so far, nearest first.
  lines : Array[RuleLine]
  mut more : Bool
}

///|
/// Tokenize the part of `text` from `from` and sum up its brackets.
fn Walk::read(
  self : Walk,
  text : StringView,
  from : Int32,
  before : TokenizerState,
) -> RuleLine {
  let from = from.clamp(min=0, max=text.length())
  let sink = TokenSink::new(Repair)
  ignore(self.tokenizer.tokenize_line(text[from:], before, sink))
  let tab_size = self.config.tab_size
  let facts = if from == 0 {
    LineFacts::new(text, sink.tokens(), tab_size~, embedded=sink.embedded())
  } else {
    let tokens = sink
      .tokens()
      .map(token => {
        ..token,
        start: token.start + from,
        end: token.end + from,
      })
    let embedded = [(0, from)]
    for range in sink.embedded() {
      embedded.push((range.0 + from, range.1 + from))
    }
    LineFacts::new(text, tokens[:], tab_size~, embedded=embedded[:])
  }
  self.summarize(facts, (self.rules.literal)(before) is Some(_))
}

///|
fn Walk::summarize(self : Walk, facts : LineFacts, literal : Bool) -> RuleLine {
  let rules = self.rules
  let text = facts.text
  let marks = []
  let mut leading = 0
  let mut unmatched = 0
  let mut open = 0
  let mut brace_first = false
  // Whether code has come before: closers after it are not leading.
  let mut code = false
  let mut pos = 0
  for token in facts.tokens {
    if !code && facts.own_code(pos, token.start) {
      code = true
    }
    if token.end > pos {
      pos = token.end
    }
    let kind = token.tag.token_type()
    if kind == Comment {
      continue
    }
    if !rules.structural.contains(kind) {
      code = true
      continue
    }
    for k in token.start..<token.end {
      let unit = text[k]
      if rules.openers.contains(unit) {
        marks.push(true)
        open += 1
        if !code && leading == 0 && unit == '{' {
          brace_first = true
        }
        code = true
      } else if rules.closers.contains(unit) {
        marks.push(false)
        if open > 0 {
          open -= 1
        } else if code {
          unmatched += 1
        } else {
          leading += 1
        }
      } else if !is_js_space(unit) {
        code = true
      }
    }
  }
  { facts, marks, leading, unmatched, open, brace_first, literal, }
}

///|
/// The `i`th line above the target (0 is the nearest), reading lines as
/// far as that.
fn Walk::line(self : Walk, i : Int32) -> RuleLine? {
  while self.more && self.lines.length() <= i {
    match self.above.next() {
      Some(line) =>
        self.lines.push(self.read(line.text, line.from, line.before))
      None => self.more = false
    }
  }
  self.lines.get(i)
}

///|
/// The line holding the opener that the `need`th unmatched closer, counting
/// back from line `start` up, would close: scanning lines `start`, `start +
/// 1` and so on, each from its end.
fn Walk::opener(self : Walk, start : Int32, need : Int32) -> Int32? {
  let mut need = need
  let mut depth = 0
  let mut i = start
  while self.line(i) is Some(line) {
    for k = line.marks.length() - 1; k >= 0; k = k - 1 {
      if !line.marks[k] {
        depth += 1
      } else if depth > 0 {
        depth -= 1
      } else {
        need -= 1
        if need == 0 {
          return Some(i)
        }
      }
    }
    i += 1
  }
  None
}

///|
/// Line `i`'s anchor: the line itself, or, when it closes brackets opened
/// above it, the anchor of the line holding the outermost one's opener.
fn Walk::anchor(self : Walk, i : Int32) -> Int32 {
  let mut i = i
  while self.line(i) is Some(line) && line.leading + line.unmatched > 0 {
    match self.opener(i + 1, line.leading + line.unmatched) {
      Some(j) => i = j
      None => break
    }
  }
  i
}

///|
/// The nearest line at or above line `i` that can be a reference: one with
/// code, not starting in a literal state.
fn Walk::reference(self : Walk, i : Int32) -> Int32? {
  let mut i = i
  while self.line(i) is Some(line) {
    if !line.facts.blank && !line.literal {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
/// Whether a line indents only the line after it: a header or an
/// unfinished statement, with no bracket left open and no `indent_after`.
fn Walk::carries(self : Walk, line : RuleLine) -> Bool {
  line.open == 0 &&
  !(self.rules.indent_after)(line.facts) &&
  ((self.rules.indent_next)(line.facts) || (self.rules.continues)(line.facts))
}

///|
/// The line where line `i`'s statement starts: going up while a line is
/// `continued`, or follows a line that carries it.
fn Walk::statement(self : Walk, i : Int32) -> Int32 {
  let mut i = i
  while self.line(i) is Some(line) && self.reference(i + 1) is Some(up) {
    guard (self.rules.continued)(line.facts) || self.carries(self.lines[up]) else {
      break
    }
    i = self.anchor(up)
  }
  i
}

///|
fn Walk::indent_of(self : Walk, i : Int32) -> Int32 {
  self.lines[i].facts.indent
}

///|
/// The column of the line holding the `need`th open bracket above the
/// target, or the top level's.
fn Walk::opener_column(self : Walk, need : Int32) -> Int32 {
  match self.opener(0, need) {
    Some(j) => self.indent_of(self.anchor(j))
    None => self.config.base
  }
}

///|
fn Walk::suggest(self : Walk, target : RuleLine) -> Indent {
  let rules = self.rules
  let unit = self.config.unit
  if target.leading > 0 {
    return Column(self.opener_column(target.leading))
  }
  if (rules.inside)(target.facts) is Some(levels) {
    return Column(self.opener_column(1) + levels * unit)
  }
  guard self.reference(0) is Some(r) else { return Column(self.config.base) }
  let line = self.lines[r]
  let anchor = self.anchor(r)
  let header = (rules.indent_next)(line.facts)
  if line.open > 0 || header || (rules.indent_after)(line.facts) {
    // A brace starting a line after a header goes at the header's level.
    if header && line.open == 0 && target.brace_first {
      return Column(self.indent_of(anchor))
    }
    return Column(self.indent_of(anchor) + unit)
  }
  let start = self.indent_of(self.statement(anchor))
  if (rules.continues)(line.facts) || (rules.continued)(target.facts) {
    Column(start + unit)
  } else {
    Column(start)
  }
}

///|
/// Whether text in `[from, to)` is code of the line's own: not whitespace
/// or text an embedded language tokenized.
fn LineFacts::own_code(self : LineFacts, from : Int32, to : Int32) -> Bool {
  let text = self.text
  let to = if to < text.length() { to } else { text.length() }
  let mut i = from
  while i < to {
    if is_js_space(text[i]) {
      i += 1
      continue
    }
    match self.embedded_range(i) {
      Some((_, end)) => i = end
      None => return true
    }
  }
  false
}

///|
/// The embedded range holding offset `at`, if any.
fn LineFacts::embedded_range(self : LineFacts, at : Int32) -> (Int32, Int32)? {
  let found = self.embedded.binary_search_by(range => {
    if range.1 <= at {
      -1
    } else if range.0 > at {
      1
    } else {
      0
    }
  })
  match found {
    Ok(k) => Some(self.embedded[k])
    Err(_) => None
  }
}

///|
/// A piece of a line's own code, for indentation rules to read: a token
/// (each character of a punctuation token on its own), or a run of
/// untagged text up to whitespace. `kind` is the token's type, `None` for
/// untagged text.
#derive(Eq, Debug)
pub(all) struct Piece {
  start : Int32
  end : Int32
  kind : TokenType?
}

///|
/// The line's code in pieces, in order: comments, whitespace and text an
/// embedded language tokenized are left out.
pub fn LineFacts::pieces(self : LineFacts) -> Array[Piece] {
  let text = self.text
  let pieces = []
  let mut pos = 0
  fn untagged(from : Int32, to : Int32) {
    let mut i = from
    while i < to {
      if is_js_space(text[i]) {
        i += 1
        continue
      }
      if self.embedded_range(i) is Some((_, end)) {
        i = end
        continue
      }
      let start = i
      while i < to && !is_js_space(text[i]) && self.embedded_range(i) is None {
        i += 1
      }
      pieces.push({ start, end: i, kind: None, })
    }
  }

  for token in self.tokens {
    if token.start > pos {
      untagged(pos, token.start)
    }
    if token.end > pos {
      pos = token.end
    }
    let kind = token.tag.token_type()
    match kind {
      Comment => ()
      Punctuation =>
        for k in token.start..<token.end {
          if !is_js_space(text[k]) {
            pieces.push({ start: k, end: k + 1, kind: Some(kind), })
          }
        }
      _ =>
        pieces.push({ start: token.start, end: token.end, kind: Some(kind), })
    }
  }
  untagged(pos, text.length())
  pieces
}

///|
/// The text of `piece`.
pub fn LineFacts::piece_text(self : LineFacts, piece : Piece) -> StringView {
  self.text[piece.start:piece.end]
}

///|
/// `text` re-indented from the top by this tokenizer's rules, as an editor's
/// re-indent of every line does: each line reads the lines above it as
/// already re-indented. A line whose answer is not a column keeps its
/// whitespace; a blank line loses it. Indents with spaces. `text` unchanged
/// when the tokenizer has no rules.
pub fn Tokenizer::reindent(
  self : Tokenizer,
  text : String,
  config : IndentConfig,
) -> String {
  guard self.rules is Some(_) else { return text }
  let lines = lines(text)
  let done : Array[Above] = []
  let out = StringBuilder()
  let sink = TokenSink::new(Repair, next_line=_ => None)
  let mut state = self.initial
  for i, line in lines {
    let target = Target::new(line)
    let fixed = if target.after.length() == 0 {
      ""
    } else {
      let above = done.length()
      let mut k = above
      let iter = Iter(() => {
        guard k > 0 else { return None }
        k -= 1
        Some(done[k])
      })
      match self.indent(target.after, state, iter, config) {
        Some(Column(n)) => " ".repeat(n) + target.after.to_owned()
        _ => line.to_owned()
      }
    }
    if i > 0 {
      out.write_char('\n')
    }
    out.write_string(fixed)
    done.push({ text: fixed, from: 0, before: state, })
    state = self.tokenize_line(fixed, state, sink)
    sink.clear()
  }
  out.to_string()
}
