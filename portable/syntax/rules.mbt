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
///    outermost one's opener goes. Openers are matched by kind, so an
///    unfinished `foo(` does not catch a block's `}`.
/// 3. A line that `inside` places (a `case` label) goes that many levels
///    in from the line holding its innermost open bracket.
/// 4. Otherwise the reference line decides: the nearest line above with
///    code (not only a comment), or, for a line starting inside a literal,
///    with brackets after it. Its anchor is the line itself, or the line
///    holding the opener of a bracket it closes, or the line a literal it
///    starts in began on. The line goes:
///    - one level in from the anchor when the reference line leaves a
///      bracket open, or `indent_after` or `indent_next` says so (but a line
///      starting with `{` after an `indent_next` header stays at the
///      header's level, for braces on their own line, and a line after one
///      `flat` leaves open stays at its level);
///    - one level (or `hang`) in from where the anchor's statement started
///      when the reference line `continues` its statement, or the line
///      itself is `continued` or starts in a `continuing` state;
///    - else where the anchor's statement started.
///
/// Two refinements come before step 4: a line that `lines_up` says, right
/// after another, lines up with it (as does an empty line after one), and
/// a line ending a header continued over lines with a `{` (after a line
/// that `joins`, or `continued`) belongs, with its block, to where its
/// statement started.
///
/// A line `aside` sets aside (a preprocessor directive) goes to the
/// config's `base`, and the lines below look past it: it is never a
/// reference line, and its brackets never count. So are the lines that
/// continue it after a `\` ending a line, which keep their indentation.
///
/// No answer is less than the config's `base`.
///
/// A statement starts where the lines before it stop carrying it on: going
/// up from a line, a line that is `continued` (or starts in a `continuing`
/// state), or that follows an `indent_next` or `continues` line, belongs
/// to the statement above.
struct IndentRules[S] {
  openers : Array[UInt16]
  closers : Array[UInt16]
  structural : Array[TokenType]
  indent_after : (LineFacts) -> Bool
  indent_next : (LineFacts) -> Bool
  continues : (LineFacts) -> Bool
  continued : (LineFacts) -> Bool
  inside : (LineFacts) -> Int32?
  statement_blocks : Bool
  continuing : (S) -> Bool
  literal : (S) -> Indent?
  stars : (S) -> Bool
  joins : ((LineFacts) -> Bool)?
  lines_up : (LineFacts) -> Bool
  hang : (LineFacts, Int32) -> Int32
  assigns : (LineFacts) -> Bool
  aside : ((LineFacts) -> Bool)?
  header : (LineFacts) -> Bool
  flat : (LineFacts) -> Bool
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
/// - `statement_blocks`: a `{` left open on a line that carries on a
///   statement opens the statement's block, whose lines and `}` build on
///   where the statement started, not on the line: Go's `if a &&` / `b {`,
///   or CSS's `@media a and` / `(b) {`. Without it a block builds on its
///   line, as JavaScript's `.map(x => {` does in a chain.
/// - `continuing`: a line starting in this lexical state carries on the
///   statement above it, as `continued` says from its text: inside a CSS
///   property's value, say. A line starting with `{` or a closer does not,
///   so that an at-rule's prelude can end with its block on a line of its
///   own, and SCSS's `} @else {` can follow a value missing its `;`.
/// - `inside`: how many levels in from its innermost open bracket a line
///   goes, whatever the lines above say (`case` labels: 1).
/// - `literal`: the answer for a line starting in this lexical state, when
///   the state decides it: inside a block comment or a multi-line string,
///   usually `Pass` (keep the line; on Enter, take the previous line's
///   indentation). Such lines are never a reference line.
/// - `stars`: the lexical states inside a block comment where a line
///   starting with `*` lines up one column in from the line the comment
///   started on, as JSDoc's do.
/// - `joins`: the line ends a statement's line where the next one goes on
///   with the same header, as a condition does after `&&`. With it, a
///   line that leaves a `{` open, and no other bracket, after such a line
///   (`b {`, or `) {` after a call spanning lines), or on a `continued`
///   line (`.any(f) {`), ends the header: its block goes one level in from
///   where the statement started and its `}` there, as `moon fmt` lays out
///   `if a &&` then `b {`. On a `continued` line a `{` right after an
///   operator (`|> x => {`) opens a function's body instead, and keeps its
///   own line. Unlike `statement_blocks`, a line that leaves another
///   bracket open too (`.map(x => {`) keeps its block. Without either, a
///   block builds on its line.
/// - `lines_up`: the line lines up with the line right above it when that
///   one says so too, and belongs to its statement: a MoonBit `#|` string's
///   lines. An empty line after one lines up with it as well, since Enter
///   there most often continues the string.
/// - `hang`: how many columns past a statement's first line, given that
///   line and the indentation unit, the lines that continue the statement
///   go (the lines after one that `continues`, and the `continued` ones):
///   one unit by default. `moon fmt` hangs a bare expression's lines none,
///   and a `while` condition's up after the keyword.
/// - `assigns`: the line ends with an assignment's `=` (or a `match` arm's
///   `=>`), so the next line starts a value. The value's continued lines
///   go one unit in from the statement's first line (whatever `hang` says
///   of it) and hang from the value's own first line, and a header's `{`
///   that `joins` hands to its statement goes to the value's, though the
///   line after the value goes back to where the statement started.
/// - `aside`: a line the lines below look past, set at the top level's
///   column: a preprocessor directive. Lines continuing it after a final
///   `\` are set aside too, and kept as they are.
/// - `header`: the line carries on a declaration's header, as `continued`
///   does, and a `{` it leaves open belongs to the header's statement:
///   Java's `implements Runnable {` under its `class` line.
/// - `flat`: the brackets the line leaves open do not indent the lines
///   inside them: C++'s `namespace demo {`.
/// - `electric`: what typed text re-indents the line: by default, typing a
///   closer.
///
/// Brackets are characters of the Basic Multilingual Plane, one code unit
/// each.
#alias(new, pending_deprecated="Use `IndentRules(...)` instead")
pub fn[S] IndentRules::IndentRules(
  brackets~ : String = "()[]{}",
  structural~ : Array[TokenType] = [Punctuation],
  indent_after~ : (LineFacts) -> Bool = _ => false,
  indent_next~ : (LineFacts) -> Bool = _ => false,
  continues~ : (LineFacts) -> Bool = _ => false,
  continued~ : (LineFacts) -> Bool = _ => false,
  inside~ : (LineFacts) -> Int32? = _ => None,
  statement_blocks~ : Bool = false,
  continuing~ : (S) -> Bool = _ => false,
  literal~ : (S) -> Indent? = _ => None,
  stars~ : (S) -> Bool = _ => false,
  joins? : (LineFacts) -> Bool,
  lines_up~ : (LineFacts) -> Bool = _ => false,
  hang~ : (LineFacts, Int32) -> Int32 = (_, unit) => unit,
  assigns~ : (LineFacts) -> Bool = _ => false,
  aside? : (LineFacts) -> Bool,
  header~ : (LineFacts) -> Bool = _ => false,
  flat~ : (LineFacts) -> Bool = _ => false,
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
    statement_blocks,
    continuing,
    literal,
    stars,
    joins,
    lines_up,
    hang,
    assigns,
    aside,
    header,
    flat,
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
  let continuing = self.continuing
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
    statement_blocks: self.statement_blocks,
    continuing: state => continuing(lookup(state)),
    literal: state => literal(lookup(state)),
    stars: state => stars(lookup(state)),
    joins: self.joins,
    lines_up: self.lines_up,
    hang: self.hang,
    assigns: self.assigns,
    aside: self.aside,
    header: self.header,
    flat: self.flat,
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
/// Lines are tokenized as if nothing followed them.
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
      walk.outside(0) is Some(start) {
      return Some(Column(walk.indent_of(start) + 1))
    }
    return Some(answer)
  }
  let line = walk.read(target, 0, before)
  // A line continuing a directive after its final `\`, even one that
  // looks like a directive itself (a macro's `#x`).
  if walk.continues_aside(0) {
    return Some(Keep)
  }
  if line.aside {
    return Some(Column(config.base))
  }
  Some(walk.suggest(line))
}

///|
/// A line the rules read, with its brackets summed up. Brackets are
/// numbered by kind from 1, in the order of `IndentRules`'s pairs.
priv struct RuleLine {
  facts : LineFacts
  // The structural brackets in order: an opener's kind, or a closer's
  // kind negated.
  marks : Array[Int32]
  // The kinds of the closers that no opener on the line matches, in order,
  // so innermost first.
  closing : Array[Int32]
  // How many of `closing` come before any code: the line was placed for
  // them.
  leading : Int32
  // Openers that no closer on the line matches.
  open : Int32
  // Whether the line's code starts with `{`.
  brace_first : Bool
  // Whether the line starts in a lexical state `literal` answers for.
  literal : Bool
  // Whether the line carries on the statement above it: `continued`, or
  // `continuing` and not starting with `{` or a closer.
  continued : Bool
  // Whether the line leaves a `{` open.
  opens_brace : Bool
  // Whether the line leaves a `{` open, and no other bracket.
  only_brace : Bool
  // Whether that `{` comes right after an operator (`x => {`).
  brace_after_operator : Bool
  // Whether `lines_up` says so of the line.
  lines_up : Bool
  // Whether `aside` sets the line aside.
  aside : Bool
}

///|
/// Whether the line closes brackets only before its code, and opens new
/// ones: `} else {`, `}, {`.
fn RuleLine::reopens(self : RuleLine) -> Bool {
  self.closing.length() > 0 &&
  self.leading == self.closing.length() &&
  self.open > 0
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
  self.summarize(
    facts,
    literal=(self.rules.literal)(before) is Some(_),
    continuing=(self.rules.continuing)(before),
  )
}

///|
/// The kind of bracket `unit` is: its pair's number from 1, positive for an
/// opener and negative for a closer, or 0.
fn[S] IndentRules::kind(self : IndentRules[S], unit : UInt16) -> Int32 {
  for i, opener in self.openers {
    if unit == opener {
      return i + 1
    }
    if unit == self.closers[i] {
      return -(i + 1)
    }
  }
  0
}

///|
fn Walk::summarize(
  self : Walk,
  facts : LineFacts,
  literal~ : Bool,
  continuing~ : Bool,
) -> RuleLine {
  let rules = self.rules
  let text = facts.text
  let marks = []
  let closing = []
  let opened = []
  let mut leading = 0
  let mut brace_first = false
  // Whether code has come before: closers after it are not leading.
  let mut code = false
  // Whether the last code was an operator, and for each opener in
  // `opened`, whether it came right after one.
  let mut operator = false
  let after_operator = []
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
      operator = kind == Operator
      continue
    }
    for k in token.start..<token.end {
      let unit = text[k]
      let bracket = rules.kind(unit)
      if bracket != 0 || !is_js_space(unit) {
        // An operator ends at the next piece of code.
        let was = operator
        operator = false
        if bracket > 0 {
          after_operator.push(was)
        } else if bracket < 0 {
          ignore(after_operator.pop())
        }
      }
      if bracket > 0 {
        marks.push(bracket)
        opened.push(bracket)
        if !code && closing.is_empty() && unit == '{' {
          brace_first = true
        }
        code = true
      } else if bracket < 0 {
        marks.push(bracket)
        if opened.pop() is None {
          closing.push(-bracket)
          if !code {
            leading += 1
          }
        }
      } else if !is_js_space(unit) {
        code = true
      }
    }
  }
  let header = (rules.header)(facts)
  {
    facts,
    marks,
    closing,
    leading,
    open: opened.length(),
    brace_first,
    literal,
    // A closer or a `{` starting the line ends a value or a prelude.
    continued: (rules.continued)(facts) ||
    header ||
    (continuing && !brace_first && leading == 0),
    opens_brace: opened.contains(rules.kind('{')),
    only_brace: opened.length() == 1 && opened[0] == rules.kind('{'),
    brace_after_operator: after_operator is [true],
    lines_up: (rules.lines_up)(facts),
    aside: rules.aside is Some(aside) && aside(facts),
  }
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
/// The line holding the opener for closers of the kinds `closing`
/// (innermost first; kind 0 takes any opener), scanning lines `start`,
/// `start + 1` and so on up, each from its end. Brackets closed in between
/// are skipped, and so is an opener of another kind left open, as in an
/// unfinished `foo(` inside a block.
fn Walk::opener(
  self : Walk,
  start : Int32,
  closing : ArrayView[Int32],
) -> Int32? {
  guard closing.length() > 0 else { return None }
  let mut next = 0
  let inner = []
  let mut i = start
  while self.line(i) is Some(line) {
    if self.set_aside(i) {
      i += 1
      continue
    }
    for k = line.marks.length() - 1; k >= 0; k = k - 1 {
      let mark = line.marks[k]
      if mark < 0 {
        inner.push(-mark)
      } else if inner.last() is Some(kind) {
        if kind == mark {
          ignore(inner.pop())
        }
      } else if closing[next] == 0 || closing[next] == mark {
        next += 1
        if next == closing.length() {
          return Some(i)
        }
      }
    }
    i += 1
  }
  None
}

///|
/// Line `i`'s anchor, the line whose indentation it builds on: the line
/// itself, or, when it closes brackets opened above it, the anchor of the
/// line holding the outermost one's opener, or, when it starts inside a
/// literal, the anchor of the line the literal started on. A line that
/// only closes brackets before its code and opens new ones (`} else {`,
/// `}, {`) is its own anchor: its placement is trusted.
fn Walk::anchor(self : Walk, i : Int32) -> Int32 {
  let mut i = i
  while self.line(i) is Some(line) {
    if line.closing.length() > 0 && !line.reopens() {
      match self.opener(i + 1, line.closing[:]) {
        Some(j) => i = j
        None => break
      }
    } else if line.literal && self.outside(i + 1) is Some(j) {
      i = j
    } else {
      break
    }
  }
  i
}

///|
/// The nearest line at or above line `i` that does not start in a literal
/// state and is not blank: where a literal running through line `i`
/// started.
fn Walk::outside(self : Walk, i : Int32) -> Int32? {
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
/// The nearest line at or above line `i` that can be a reference: one with
/// code of its own (not only a comment), or, starting inside a literal,
/// with brackets after it.
fn Walk::reference(self : Walk, i : Int32) -> Int32? {
  let mut i = i
  while self.line(i) is Some(line) {
    if self.set_aside(i) {
      ()
    } else if line.literal {
      if line.marks.length() > 0 {
        return Some(i)
      }
    } else if line.facts.code_from(0) {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
/// Whether line `i` is set aside: `aside` holds for it, or it continues a
/// line set aside.
fn Walk::set_aside(self : Walk, i : Int32) -> Bool {
  guard self.rules.aside is Some(_) && self.line(i) is Some(line) else {
    return false
  }
  line.aside || self.continues_aside(i + 1)
}

///|
/// Whether line `i` is set aside and ends with `\`, so that the line below
/// it continues it.
fn Walk::continues_aside(self : Walk, i : Int32) -> Bool {
  guard self.rules.aside is Some(_) && self.line(i) is Some(line) else {
    return false
  }
  let text = line.facts.text
  let mut end = text.length()
  while end > 0 && is_js_space(text[end - 1]) {
    end -= 1
  }
  end > 0 && text[end - 1] == '\\' && self.set_aside(i)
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
/// `continued`, or follows a line that carries it. With `values`, a value
/// after a line that `assigns` is a statement of its own.
fn Walk::statement(self : Walk, i : Int32, values~ : Bool = false) -> Int32 {
  let mut i = i
  while self.line(i) is Some(line) {
    // A line that only closes brackets before reopening (`} else {`,
    // `), f(`) is its own anchor, but belongs to its opener's statement.
    if line.reopens() && self.opener(i + 1, line.closing[:]) is Some(j) {
      i = self.anchor(j)
      continue
    }
    guard self.reference(i + 1) is Some(up) &&
      (
        line.continued ||
        self.carries(self.lines[up]) ||
        (line.lines_up && up == i + 1 && self.lines[up].lines_up)
      ) else {
      break
    }
    if values && !line.continued && (self.rules.assigns)(self.lines[up].facts) {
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
/// The column of the line holding the opener for closers of the kinds
/// `closing`, or the top level's.
fn Walk::opener_column(self : Walk, closing : ArrayView[Int32]) -> Int32 {
  match self.opener(0, closing) {
    Some(j) => self.indent_of(self.home(j))
    None => self.config.base
  }
}

///|
/// The line that the lines after line `i` build on: its anchor, or where
/// the anchor's statement started when the anchor ends a header (it says
/// `indent_after`, or leaves a `{` open under `statement_blocks` or as a
/// `header` line, or line `i` ends one with its block's `{` under `joins`),
/// so that a header continued over lines gives its body one level, not
/// two.
fn Walk::home(self : Walk, i : Int32) -> Int32 {
  let anchor = self.anchor(i)
  let line = self.lines[anchor]
  if (self.rules.indent_after)(line.facts) ||
    (
      line.opens_brace &&
      (self.rules.statement_blocks || (self.rules.header)(line.facts))
    ) {
    self.statement(anchor)
  } else if self.joined(i) {
    self.statement(anchor, values=true)
  } else {
    anchor
  }
}

///|
/// Whether line `i` ends a header continued over lines with its block's
/// `{` (see `joins`): it is `continued`, or follows a line that `joins`
/// (`if a &&` then `b {`). A line that closes brackets opened above it
/// (`) > 0 {`, `a)) {`) counts from the line holding their opener, and one
/// whose outermost closer ends a block (`} else {`) when that block's line
/// was joined.
fn Walk::joined(self : Walk, i : Int32) -> Bool {
  guard self.rules.joins is Some(joins) else { return false }
  let line = self.lines[i]
  guard line.only_brace else { return false }
  let mut j = i
  if line.closing.length() > 0 {
    guard self.opener(i + 1, line.closing[:]) is Some(k) else { return false }
    j = self.anchor(k)
    if line.closing.last() == Some(self.rules.kind('{')) {
      return j != i && self.joined(j)
    }
  }
  (self.lines[j].continued && !line.brace_after_operator) ||
  (self.reference(j + 1) is Some(up) && joins(self.lines[up].facts))
}

///|
fn Walk::suggest(self : Walk, target : RuleLine) -> Indent {
  let base = self.config.base
  let column = (n : Int32) => Column(if n < base { base } else { n })
  let rules = self.rules
  let unit = self.config.unit
  if target.leading > 0 {
    return column(self.opener_column(target.closing[:target.leading]))
  }
  if (rules.inside)(target.facts) is Some(levels) {
    return column(self.opener_column([0]) + levels * unit)
  }
  // A line after one it lines up with, or an empty one after it.
  if (target.lines_up || target.facts.blank) &&
    self.line(0) is Some(above) &&
    above.lines_up {
    return column(above.facts.indent)
  }
  guard self.reference(0) is Some(r) else { return Column(base) }
  let line = self.lines[r]
  let anchor = self.anchor(r)
  let header = (rules.indent_next)(line.facts)
  if line.open > 0 || header || (rules.indent_after)(line.facts) {
    // A brace starting a line after a header goes at the header's level.
    if header && line.open == 0 && target.brace_first {
      return column(self.indent_of(anchor))
    }
    // A line inside a block that does not indent (C++'s `namespace`).
    if line.open > 0 &&
      !header &&
      !(rules.indent_after)(line.facts) &&
      (rules.flat)(line.facts) {
      return column(self.indent_of(self.home(r)))
    }
    return column(self.indent_of(self.home(r)) + unit)
  }
  if (rules.assigns)(line.facts) {
    // A value on its own line.
    column(self.indent_of(self.statement(anchor, values=true)) + unit)
  } else if (rules.continues)(line.facts) || target.continued {
    let value = self.statement(anchor, values=true)
    column(self.indent_of(value) + (rules.hang)(self.lines[value].facts, unit))
  } else {
    column(self.indent_of(self.statement(anchor)))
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
/// already re-indented. A blank line loses its whitespace, and a line whose
/// answer is not a column (inside a block comment or a template string,
/// say) is kept as it is, blank or not. Indents with spaces; lines are joined with
/// `\n`. `text` unchanged when the tokenizer has no rules.
pub fn Tokenizer::reindent(
  self : Tokenizer,
  text : String,
  config : IndentConfig,
) -> String {
  guard self.rules is Some(_) else { return text }
  let done : Array[Above] = []
  let out = StringBuilder()
  let sink = TokenSink::new(Repair)
  let mut state = self.initial
  for i, line in lines(text) {
    let target = Target::new(line)
    let mut k = done.length()
    let above = Iter(() => {
      guard k > 0 else { return None }
      k -= 1
      Some(done[k])
    })
    let fixed = match self.indent(target.after, state, above, config) {
      Some(Column(_)) if target.after.length() == 0 => ""
      Some(Column(n)) => " ".repeat(n) + target.after.to_owned()
      None if target.after.length() == 0 => ""
      _ => line.to_owned()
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
