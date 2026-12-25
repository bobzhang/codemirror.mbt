// The Rocq prover (formerly Coq): commands, terms, Ltac and ssreflect.
//
// Rocq reads one sentence at a time, up to a `.` before a blank, and its
// first word says what follows: a command (`Lemma`, `Check`) or a tactic.
// The scanner keeps the same distinction, since words such as `left`, `set`
// or `Field` are ordinary names elsewhere.

///|
/// The names expected after a declaring command.
#derive(Eq)
priv enum Names {
  NoName
  One
  Many
  /// Inside the type of a group, as in `Variables (A : Type) (x : A)`.
  Typed
}

///|
/// An open bracket or `match` of the current sentence.
priv struct Opener {
  close : UInt16
  /// Column of the line (or sentence) it is on.
  indent : Int32
  /// Whether its parts are tactics.
  tactics : Bool
}

///|
/// A bullet, or a `{` of a proof.
priv struct Focus {
  mark : String
  column : Int32
  body : Int32
}

///|
priv struct Proof {
  column : Int32
  body : Int32
}

///|
/// Position of a token, for indentation: its own column, and that of the
/// first character of its line.
struct Layout {
  column : () -> Int32
  indentation : () -> Int32
}

///|
#alias(new, pending_deprecated="Use `Layout(...)` instead")
pub fn Layout::Layout(
  column~ : () -> Int32,
  indentation~ : () -> Int32,
) -> Layout {
  { column, indentation, }
}

///|
/// The scanner's state between two tokens of a document.
struct State {
  indent_unit : Int32
  mut comment : Int32
  mut quoted : Bool
  /// Depth of brackets in an attribute, `#[…]`.
  mut attribute : Int32
  /// Only blanks, bullets and braces so far on this line.
  mut leading : Bool
  // The current sentence
  mut start : Bool
  mut begun : Bool
  mut column : Int32
  /// The last word of the command, and whether more of them can follow.
  mut command : String
  mut phrase : Bool
  mut from : Bool
  mut notation : Bool
  mut names : Names
  /// `with` introduces another name (`Inductive … with …`).
  mut mutual : Bool
  /// Whether the sentence contains tactics, and one can start here.
  mut tactics : Bool
  mut tactic : Bool
  mut arrow : Bool
  mut qualified : Bool
  openers : Array[Opener]
  // The proof
  mut proof : Proof?
  foci : Array[Focus]
}

///|
/// The state at the start of a document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    comment: 0,
    quoted: false,
    attribute: 0,
    leading: true,
    start: true,
    begun: false,
    column: 0,
    command: "",
    phrase: false,
    from: false,
    notation: false,
    names: NoName,
    mutual: false,
    tactics: false,
    tactic: false,
    arrow: false,
    qualified: false,
    openers: [],
    proof: None,
    foci: [],
  }
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, openers: self.openers.copy(), foci: self.foci.copy(), }
}

///|
fn blank(line : String, pos : Int32) -> Bool {
  line.get(pos) is (None | Some(' ' | '\t' | '\r' | '\n'))
}

///|
/// Read a string from `pos`, after its opening quote. `""` is a quote.
fn State::string(self : State, line : String, pos : Int32) -> Int32 {
  for i = pos; i < line.length(); {
    if line[i] != '"' {
      continue i + 1
    }
    if line.get(i + 1) == Some('"') {
      continue i + 2
    }
    self.quoted = false
    return i + 1
  }
  self.quoted = true
  line.length()
}

///|
/// Read a comment from `pos`, after its opening. Comments nest, and hold
/// strings, in which `*)` is text.
fn State::comment(self : State, line : String, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() {
    if self.quoted {
      i = self.string(line, i)
      continue
    }
    match (line[i], line.get(i + 1)) {
      ('"', _) => {
        self.quoted = true
        i += 1
      }
      ('(', Some('*')) => {
        self.comment += 1
        i += 2
      }
      ('*', Some(')')) => {
        self.comment -= 1
        i += 2
        if self.comment == 0 {
          return i
        }
      }
      _ => i += 1
    }
  }
  i
}

///|
fn decimal(c : UInt16) -> Bool {
  c is ('0'..<='9' | '_')
}

///|
fn hexadecimal(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F' | '_')
}

///|
/// End of digits from `pos`, with a fraction. The `.` that ends a sentence
/// has no digit after it.
fn digits_end(line : String, pos : Int32, digit : (UInt16) -> Bool) -> Int32 {
  let end = @lexer.take_while(line, pos, digit)
  if line.get(end) == Some('.') && line.get(end + 1) is Some(c) && digit(c) {
    @lexer.take_while(line, end + 1, digit)
  } else {
    end
  }
}

///|
/// End of a number, as interp/numTok.ml reads it.
fn number_end(line : String, pos : Int32) -> Int32 {
  let hex = line[pos] == '0' &&
    line.get(pos + 1) is Some('x' | 'X') &&
    line.get(pos + 2) is Some('0'..<='9' | 'a'..<='f' | 'A'..<='F')
  let end = if hex {
    digits_end(line, pos + 2, hexadecimal)
  } else {
    digits_end(line, pos, decimal)
  }
  let exponent = match line.get(end) {
    Some('p' | 'P') => hex
    Some('e' | 'E') => !hex
    _ => false
  }
  let first = if line.get(end + 1) is Some('+' | '-') {
    end + 2
  } else {
    end + 1
  }
  if exponent && line.get(first) is Some('0'..<='9') {
    @lexer.take_while(line, first, decimal)
  } else {
    end
  }
}

///|
/// End of a goal selector with its colon: `2:`, `1,3-5:`, `all:`, `[x]:`.
fn selector_end(line : String, pos : Int32) -> Int32? {
  let end = match line[pos] {
    '0'..<='9' =>
      @lexer.take_while(line, pos, c => c is ('0'..<='9' | ' ' | ',' | '-'))
    '!' => pos + 1
    '[' if word_start(line, pos + 1) => {
      let close = word_end(line, pos + 1)
      guard line.get(close) == Some(']') else { return None }
      close + 1
    }
    'a' | 'p' => {
      let end = word_end(line, pos)
      guard line[pos:end] is ("all" | "par") else { return None }
      end
    }
    _ => return None
  }
  let colon = @tokenizer.whitespace_end(line, end)
  if line.get(colon) == Some(':') && line.get(colon + 1) != Some('=') {
    Some(colon + 1)
  } else {
    None
  }
}

///|
/// The first token of a sentence sets the column that the rest refers to.
fn State::begin(self : State, layout : Layout) -> Unit {
  guard !self.begun else { return }
  self.begun = true
  self.column = if self.leading {
    (layout.column)()
  } else {
    match self.foci.last() {
      Some(focus) => focus.body
      None => (layout.indentation)()
    }
  }
}

///|
fn State::begin_tactic(self : State, layout : Layout) -> Unit {
  let previous = self.column
  let first = !self.begun
  self.begin(layout)
  self.start = false
  self.tactics = true
  self.tactic = true
  guard first && self.leading else { return }
  // Follow the indentation that the proof already has.
  match self.foci.last() {
    Some(focus) =>
      self.foci[self.foci.length() - 1] = { ..focus, body: self.column, }
    None => {
      let column = self.proof.map(p => p.column).unwrap_or(previous)
      self.proof = Some({ column, body: self.column, })
    }
  }
}

///|
fn State::end_sentence(self : State) -> Unit {
  self.start = true
  self.begun = false
  self.command = ""
  self.phrase = false
  self.from = false
  self.notation = false
  self.names = NoName
  self.mutual = false
  self.tactics = false
  self.tactic = false
  self.arrow = false
  self.openers.clear()
}

///|
/// Whether the part between the innermost brackets is made of tactics.
fn State::tactic_part(self : State) -> Bool {
  self.openers.last().map(o => o.tactics).unwrap_or(self.tactics)
}

///|
fn State::open(self : State, close : UInt16, layout : Layout) -> Unit {
  self.openers.push({
    close,
    indent: (layout.indentation)().max(self.column),
    tactics: self.tactic,
  })
}

///|
/// Close the innermost `close`, with what is still open inside it.
fn State::close(self : State, close : UInt16) -> Unit {
  let at = self.openers.search_by(o => o.close == close)
  guard at is Some(_) else { return }
  while self.openers.pop() is Some(opener) {
    if opener.close == close {
      break
    }
  }
  self.tactic = false
  if self.names == Typed && self.openers.is_empty() {
    self.names = Many
  }
}

///|
/// A bullet returns to its level if the proof has it, or opens a new one.
fn State::bullet(self : State, mark : String, column : Int32) -> Unit {
  let level = self.level(mark)
  self.foci.truncate(level.unwrap_or(self.foci.length()))
  self.foci.push({ mark, column, body: column + mark.length() + 1, })
}

///|
/// Index of a bullet among those since the last `{`.
fn State::level(self : State, mark : String) -> Int32? {
  for i = self.foci.length() - 1; i >= 0; i = i - 1 {
    if self.foci[i].mark == mark {
      return Some(i)
    }
    if self.foci[i].mark == "{" {
      break
    }
  }
  None
}

///|
fn State::brace(self : State) -> Int32? {
  for i = self.foci.length() - 1; i >= 0; i = i - 1 {
    if self.foci[i].mark == "{" {
      return Some(i)
    }
  }
  None
}

///|
/// A command word at the start of a sentence.
fn State::start_command(self : State, word : String, layout : Layout) -> Unit {
  self.begin(layout)
  if prefix_command(word) {
    return
  }
  self.start = false
  self.command = word
  self.phrase = !takes_term(word)
  self.names = declares(word)
  self.mutual = self.names != NoName && word != "Module"
  self.from = word == "From"
  self.notation = word is ("Notation" | "Infix")
  self.tactics = word is ("Ltac" | "Ltac2" | "Tactic" | "Obligation")
  if word is ("Proof" | "Next" | "Final") {
    self.foci.clear()
    self.proof = Some({
      column: self.column,
      body: self.column + self.indent_unit,
    })
  } else if ends_proof(word) || self.names != NoName {
    self.foci.clear()
    self.proof = None
  }
}

///|
fn State::word(
  self : State,
  line : String,
  pos : Int32,
  layout : Layout,
) -> (Int32, String) {
  let end = word_end(line, pos)
  let word = line.unsafe_view(start=pos, end~).to_owned()
  if line.get(end) == Some('.') && word_start(line, end + 1) {
    if self.start {
      self.begin_tactic(layout)
    }
    self.phrase = false
    self.qualified = true
    return (end + 1, "qualifier")
  }
  if self.qualified {
    self.qualified = false
    self.tactic = false
    return (end, "variable")
  }
  let mut declaring = false
  if self.start {
    if vernacular(word) {
      self.start_command(word, layout)
      return (end, "keyword")
    }
    self.begin_tactic(layout)
  } else if self.names is (One | Many) {
    if !before_name(self.command, word) {
      if self.names == One {
        self.names = NoName
      }
      self.phrase = false
      return (end, "def")
    }
    declaring = word
      is ("Fixpoint"
      | "CoFixpoint"
      | "Type"
      | "Import"
      | "Export"
      | "rec"
      | "mutable"
      | "Notation"
      | "Abbreviation")
    if !declaring {
      self.names = NoName
      self.tactic = self.tactics
    }
    self.command = word
    return (end, "keyword")
  }
  if self.phrase && vernacular(word) {
    if self.command
      is ("Canonical" | "Combined" | "Declare" | "Identity" | "Let") {
      self.names = declares(word)
    }
    if word is ("Notation" | "Infix") {
      self.notation = true
    }
    if word is ("Extern" | "Tactic") {
      self.tactics = true
    }
    self.command = word
    return (end, "keyword")
  }
  self.phrase = false
  if self.from && word is ("Require" | "Import" | "Export") {
    return (end, "keyword")
  }
  if word is ("Prop" | "SProp" | "Set" | "Type") {
    self.tactic = false
    return (end, "type")
  }
  if word == "ltac" && line.get(end) == Some(':') {
    self.tactic = true
    return (end, "keyword")
  }
  if word is ("lazymatch" | "multimatch") && self.tactic {
    self.open('m', layout)
    return (end, "keyword")
  }
  if gallina(word) {
    match word {
      "match" => self.open('m', layout)
      "end" => self.close('m')
      "with" if self.mutual && self.openers.is_empty() => self.names = One
      _ => ()
    }
    self.tactic = word is ("then" | "else" | "in") && self.tactic_part()
    return (end, "keyword")
  }
  if (self.tactics || self.tactic_part()) && in_tactic(word) {
    self.tactic = word == "by"
    return (end, "keyword")
  }
  if self.tactic && tactical(word) {
    return (end, "builtin")
  }
  if self.tactic && tactic(word) {
    self.tactic = false
    return (end, "builtin")
  }
  self.tactic = false
  if self.notation && !self.openers.is_empty() && notation_modifier(word) {
    return (end, "keyword")
  }
  (end, "variable")
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('='
  | '<'
  | '>'
  | '+'
  | '-'
  | '*'
  | '/'
  | '\\'
  | '|'
  | '&'
  | '~'
  | '^'
  | ':'
  | '!'
  | '%')
}

///|
/// A token at the start of a sentence that leaves the scanner there: a goal
/// selector, a bullet or a brace.
fn State::before_sentence(
  self : State,
  line : String,
  pos : Int32,
  layout : Layout,
) -> (Int32, String?)? {
  if selector_end(line, pos) is Some(end) {
    self.begin(layout)
    return Some((end, Some("attribute")))
  }
  match line[pos] {
    '-' | '+' | '*' as c => {
      let end = @lexer.take_while(line, pos, k => k == c)
      let mark = line.unsafe_view(start=pos, end~).to_owned()
      self.begin(layout)
      self.bullet(mark, self.column)
      self.begun = false
      Some((end, Some("keyword")))
    }
    '{' => {
      self.begin(layout)
      self.foci.push({
        mark: "{",
        column: self.column,
        body: self.column + self.indent_unit,
      })
      self.begun = false
      Some((pos + 1, Some("bracket")))
    }
    '}' => {
      if self.brace() is Some(i) {
        self.foci.truncate(i)
      }
      self.begun = false
      Some((pos + 1, Some("bracket")))
    }
    _ => None
  }
}

///|
fn State::punctuation(
  self : State,
  line : String,
  pos : Int32,
  layout : Layout,
) -> (Int32, String?) {
  let next = line.get(pos + 1)
  match line[pos] {
    '.' => {
      let end = @lexer.take_while(line, pos, c => c == '.').min(pos + 3)
      if end != pos + 2 && blank(line, end) {
        self.end_sentence()
        return (end, Some("punctuation"))
      }
      if end == pos + 2 {
        (end, Some("operator"))
      } else {
        (pos + 1, None)
      }
    }
    '(' => {
      if self.names == One {
        self.names = NoName
      }
      self.open(')', layout)
      (pos + 1, None)
    }
    '[' => {
      self.open(']', layout)
      (pos + 1, None)
    }
    '{' => {
      self.open('}', layout)
      (pos + 1, None)
    }
    ')' | ']' | '}' as c => {
      self.close(c)
      (pos + 1, None)
    }
    ';' => {
      self.tactic = self.tactic_part()
      (pos + 1, None)
    }
    '?' if word_start(line, pos + 1) =>
      (word_end(line, pos + 1), Some("variable-2"))
    '%' if word_start(line, pos + 1) => {
      self.tactic = false
      (word_end(line, pos + 1), Some("qualifier"))
    }
    '@' | '?' | '$' | '`' => (pos + 1, Some("operator"))
    ':' if self.names != NoName && next != Some('=') => {
      self.names = if self.names == Many && !self.openers.is_empty() {
        Typed
      } else if self.names == Typed {
        Typed
      } else {
        NoName
      }
      (pos + 1, Some("operator"))
    }
    c if operator(c) => {
      let end = @lexer.take_while(line, pos, operator)
      match (c, next) {
        (':', Some('=')) => {
          self.names = NoName
          self.tactic = self.tactic_part()
        }
        ('=', Some('>')) => {
          self.tactic = self.tactic_part()
          self.arrow = true
        }
        ('|', _) | ('>', _) => self.tactic = self.tactic_part()
        _ => ()
      }
      (end, Some("operator"))
    }
    c if c < 0x80 => (pos + 1, None)
    _ => {
      let (code, width) = scalar(line, pos)
      let style = match code {
        '∀' | '∃' => "keyword"
        _ => "operator"
      }
      (pos + width, Some(style))
    }
  }
}

///|
/// Read one token at `pos`, a UTF-16 offset, and return its end and its
/// CodeMirror style. `sol` marks the first token of a line.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  layout : Layout,
) -> (Int32, String?) {
  guard pos >= 0 && pos < line.length() else { return (pos + 1, None) }
  if sol {
    self.leading = true
  }
  if self.comment > 0 {
    return (self.comment(line, pos), Some("comment"))
  }
  if self.quoted {
    return (self.string(line, pos), Some("string"))
  }
  let c = line[pos]
  let next = line.get(pos + 1)
  if @tokenizer.is_space(c) {
    self.qualified = false
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if c == '(' && next == Some('*') {
    self.comment = 1
    return (self.comment(line, pos + 2), Some("comment"))
  }
  if self.attribute > 0 {
    if c == '"' {
      return (self.string(line, pos + 1), Some("string"))
    }
    if c == '[' {
      self.attribute += 1
    } else if c == ']' {
      self.attribute -= 1
    } else {
      let end = @lexer.take_while(line, pos + 1, c => {
        !(c is ('"' | '[' | ']' | '('))
      })
      return (end, Some("meta"))
    }
    return (pos + 1, Some("meta"))
  }
  let arrow = self.arrow
  self.arrow = false
  let (end, style) = if self.start && c == '#' && next == Some('[') {
    self.begin(layout)
    self.attribute = 1
    (pos + 2, Some("meta"))
  } else if self.start && self.before_sentence(line, pos, layout) is Some(token) {
    self.arrow = arrow
    return token
  } else if word_start(line, pos) {
    let (end, style) = self.word(line, pos, layout)
    (end, Some(style))
  } else if c is ('0'..<='9') {
    self.phrase = false
    (number_end(line, pos), Some("number"))
  } else {
    if self.start && c != '.' {
      self.begin_tactic(layout)
    }
    self.phrase = false
    if c == '"' {
      self.names = NoName
      (self.string(line, pos + 1), Some("string"))
    } else {
      self.punctuation(line, pos, layout)
    }
  }
  self.leading = false
  if style != Some("qualifier") {
    self.qualified = false
  }
  (end, style)
}

///|
/// An empty line has no token to start the next one.
pub fn State::blank_line(self : State) -> Unit {
  self.leading = true
}

///|
/// Whether the first word of `text` is `word`.
fn starts_with_word(text : String, word : String) -> Bool {
  text.has_prefix(word) && word_end(text, 0) == word.length()
}

///|
/// The column for a line whose text (without its leading blanks) is `after`.
/// `None` in comments and strings, whose lines keep their indentation.
pub fn State::indent(self : State, after : String) -> Int32? {
  guard self.comment == 0 && !self.quoted && self.attribute == 0 else {
    return None
  }
  let unit = self.indent_unit
  let first = after.get(0)
  if self.start {
    guard self.proof is Some(proof) else { return Some(self.column) }
    if word_start(after, 0) {
      let word = after.unsafe_view(start=0, end=word_end(after, 0)).to_owned()
      if word == "Proof" || ends_proof(word) {
        return Some(proof.column)
      }
    }
    let to = match first {
      Some('}') => self.brace()
      Some('-' | '+' | '*' as c) => {
        let end = @lexer.take_while(after, 0, k => k == c)
        self.level(after.unsafe_view(start=0, end~).to_owned())
      }
      _ => None
    }
    return Some(
      match (to, self.foci.last()) {
        (Some(i), _) => self.foci[i].column
        (None, Some(focus)) => focus.body
        (None, None) => proof.body
      },
    )
  }
  Some(
    match self.openers.last() {
      Some({ close: 'm', indent, .. }) =>
        if self.arrow {
          indent + 2 * unit
        } else if after == "" ||
          first == Some('|') ||
          starts_with_word(after, "end") {
          indent
        } else {
          indent + 2 * unit
        }
      Some({ close, indent, .. }) =>
        if first == Some(close) {
          indent
        } else {
          indent + unit
        }
      None =>
        if starts_with_word(after, "with") || starts_with_word(after, "where") {
          self.column
        } else {
          self.column + unit
        }
    },
  )
}

///|
/// Highlight a line. The state carries nested comments, strings, the current
/// sentence and the proof's bullets to the next line.
///
/// ```mbt check
/// test {
///   let state = @rocq.State::new()
///   assert_eq(state.tokenize_line("(* one (* two *)")[0].style, Some("comment"))
///   assert_eq(state.tokenize_line("three *) Qed.")[2].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  if line.is_empty() {
    self.blank_line()
  }
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(
      line,
      pos,
      pos == 0,
      Layout::new(column=() => source.column(pos), indentation=() => {
        source.indentation()
      }),
    )
  })
}

///|
/// Highlight a document: one array of UTF-16 spans per line.
///
/// ```mbt check
/// test {
///   let line = @rocq.tokenize("Check Nat.add.")[0]
///   assert_eq(line.map(s => s.style), [
///     Some("keyword"),
///     None,
///     Some("qualifier"),
///     Some("variable"),
///     Some("punctuation"),
///   ])
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
