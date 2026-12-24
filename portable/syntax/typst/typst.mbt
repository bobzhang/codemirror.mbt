///|
/// Typst as a `Mode[State]`.
///
/// A document is markup, and holds math between `$`s and code after `#`;
/// code holds markup between `[` and `]`, and so on, to any depth. The state
/// is that nesting, plus the comment, string or raw text a line ends in.
///
/// Code after `#` ends as the Typst parser ends it. `#let`, `#set`, `#show`,
/// `#import`, `#include` and `#return` run to the end of the line or a `;`.
/// `#if`, `#for` and `#while` run through their body, and `else`. Any other
/// expression is a name or a literal with the calls and fields attached to
/// it: in `#name.first, hi` the comma is text.
///
/// Raw text in three or more backticks embeds the language it names, when
/// `resolve` knows it. The mode declares one line of lookahead for that
/// language; Typst itself never looks ahead.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new(
    "typst",
    initial=State::{ frames: [plain_markup], block: Text, },
    lookahead=1,
    tokenize_line=(line, state, sink) => {
      let lexer = Lexer::{
        line,
        sink,
        languages,
        frames: state.frames.copy(),
        block: state.block,
        pos: 0,
        hash: -1,
        operand: false,
        operand_end: -1,
        declares: false,
        plain: None,
      }
      lexer.run()
      { frames: lexer.frames, block: lexer.block, }
    },
  ).with_folding([
    Headings(marker='=', underlined=false),
    Brackets("{}[]()"),
    BlockComments("/*", "*/", nested=true),
    LineComments("//", docs=None),
    Regions(prefix="//", start="#region", end="#endregion"),
  ])
}

///|
/// The state between two lines. `frames` is never changed once it is here.
#derive(Eq, Hash, Debug)
struct State {
  /// What the text is inside, innermost last. The first is the document's
  /// own markup and is never popped.
  frames : Array[Frame]
  block : Block
}

///|
#derive(Eq, Hash, Debug)
priv enum Frame {
  /// Markup: the document, or content between `[` and `]`. `strong` and
  /// `emph` are open; `nesting` counts the `[`s of its text still open.
  Markup(strong~ : Bool, emph~ : Bool, nesting~ : Int32)
  Math
  /// The expression after a `#`: a name or literal and what is attached.
  Atom
  /// A statement after a `#`, to the end of the line.
  Statement
  /// `if`, `for` or `while` after a `#`: before its body, or past it. Only
  /// the body of an `if` or `else if` may have an `else` after it.
  Control(past_body~ : Bool, conditional~ : Bool)
  Paren(Paren)
  Brace
}

///|
#derive(Eq, Hash, Debug)
priv enum Paren {
  Group
  /// The arguments of a call, or the parameters of a function.
  Arguments
  /// The names a `let` or `for` binds.
  Pattern
}

///|
/// What a line ends inside, over whatever the frames say.
#derive(Eq, Hash, Debug)
priv enum Block {
  Text
  /// How deep, and whether an operand of code comes before it.
  Comment(Int32, operand~ : Bool)
  Quoted
  Raw(Raw)
}

///|
#derive(Eq, Hash, Debug)
priv struct Raw {
  /// How many backticks close it.
  ticks : Int32
  /// The indentation its lines lose, that of the line it starts on.
  indent : Int32
  /// The embedded language's index and state.
  code : (Int32, @syntax.TokenizerState)?
}

///|
let plain_markup : Frame = Markup(strong=false, emph=false, nesting=0)

///|
/// Languages resolved so far, so a state only stores a small index.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
/// Such names are not remembered: a half-typed one would stay for good.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  guard (self.resolve)(name) is Some(tokenizer) else { return -1 }
  self.tokenizers.push(tokenizer)
  let index = self.tokenizers.length() - 1
  self.names[name] = index
  index
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let strong_text : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | 0xA0 | 0x3000 | 0x2000..<=0x200A)
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
/// Outside ASCII, every character but the ranges of spaces, punctuation and
/// symbols below counts as a letter, so that a name ends at `，` or `→`.
/// Characters outside the Basic Multilingual Plane are mostly emoji and count
/// as symbols, both halves alike.
fn is_letter(c : UInt16) -> Bool {
  match c {
    'a'..<='z' | 'A'..<='Z' => true
    0xAA | 0xB5 | 0xBA => true
    0..<=0xBF | 0xD7 | 0xF7 => false
    0x2000..<=0x206F | 0x20A0..<=0x20CF | 0x2190..<=0x2BFF => false
    0x2E00..<=0x2E7F | 0x3000..<=0x3004 | 0x3008..<=0x3020 | 0x3030 => false
    0x30FB | 0xD800..<=0xDFFF | 0xFE10..<=0xFE1F | 0xFE30..<=0xFE6F => false
    0xFEFF | 0xFF01..<=0xFF20 | 0xFF3B..<=0xFF40 | 0xFF5B..<=0xFF65 => false
    0xFFE0..<=0xFFFF => false
    _ => true
  }
}

///|
fn is_name_start(c : UInt16) -> Bool {
  is_letter(c) || c == '_'
}

///|
fn is_name_char(c : UInt16) -> Bool {
  is_letter(c) || is_digit(c) || c is ('_' | '-')
}

///|
/// Whether `c` makes a `*` or `_` beside it part of a word. Typst leaves out
/// the scripts that are written without spaces between words.
fn is_word(c : UInt16) -> Bool {
  (is_letter(c) || is_digit(c)) &&
  !(c
  is (0x1100..<=0x11FF
  | 0x2E80..<=0x9FFF
  | 0xAC00..<=0xD7AF
  | 0xF900..<=0xFAFF
  | 0xFF66..<=0xFFDC))
}

///|
/// The first offset from `from` on where `accept` is false, or the end.
fn skip(line : StringView, from : Int32, accept : (UInt16) -> Bool) -> Int32 {
  let mut end = from
  while end < line.length() && accept(line[end]) {
    end += 1
  }
  end
}

///|
/// The offset after the character at `at`. A slice must not start between
/// the halves of a surrogate pair.
fn after_character(line : StringView, at : Int32) -> Int32 {
  if line[at].is_leading_surrogate() && at + 1 < line.length() {
    at + 2
  } else {
    at + 1
  }
}

///|
/// Where `ticks` backticks start, from `from` on.
fn closing_ticks(line : StringView, from : Int32, ticks : Int32) -> Int32? {
  let mut at = from
  while at < line.length() {
    if line[at] == '`' {
      let end = skip(line, at, c => c == '`')
      if end - at >= ticks {
        return Some(at)
      }
      at = end
    } else {
      at += 1
    }
  }
  None
}

///|
/// How many leading spaces a line of raw text loses.
fn raw_strip(line : StringView, indent : Int32) -> Int32 {
  skip(line, 0, c => c == ' ').min(indent)
}

///|
fn is_blank(line : StringView) -> Bool {
  skip(line, 0, is_space) == line.length()
}

///|
priv struct Lexer {
  line : StringView
  sink : @syntax.TokenSink
  languages : Languages
  frames : Array[Frame]
  mut block : Block
  mut pos : Int32
  /// The `#` just read, which takes the tag of the token after it, or -1.
  mut hash : Int32
  /// The code just read is a whole operand, so what follows is attached to
  /// it, is an operator, or is a body.
  mut operand : Bool
  /// Where that operand ends, or -1 when nothing may attach to it.
  mut operand_end : Int32
  /// The next name is one that `let`, `for` or `as` binds.
  mut declares : Bool
  /// The tag of ordinary text in a heading or a described term, and how
  /// many frames it was opened under.
  mut plain : (@syntax.Tag, Int32)?
}

///|
fn Lexer::peek(self : Lexer, n : Int32) -> UInt16? {
  let at = self.pos + n
  if at < self.line.length() {
    Some(self.line[at])
  } else {
    None
  }
}

///|
/// Read up to `end` as one token.
fn Lexer::take(self : Lexer, end : Int32, tag : @syntax.Tag) -> Unit {
  if self.hash >= 0 {
    self.sink.push(self.hash, self.pos, tag)
    self.hash = -1
  }
  self.sink.push(self.pos, end, tag)
  self.pos = end
}

///|
fn Lexer::top(self : Lexer) -> Frame {
  self.frames[self.frames.length() - 1]
}

///|
fn Lexer::set_top(self : Lexer, frame : Frame) -> Unit {
  self.frames[self.frames.length() - 1] = frame
}

///|
/// Drop the frames from `depth` on.
fn Lexer::pop_to(self : Lexer, depth : Int32) -> Unit {
  self.frames.truncate(depth)
  if self.plain is Some((_, under)) && depth < under {
    self.plain = None
  }
}

///|
fn Lexer::pop(self : Lexer) -> Unit {
  self.pop_to(self.frames.length() - 1)
}

///|
/// The text up to `pos` is a whole operand.
fn Lexer::ends_operand(self : Lexer) -> Unit {
  self.operand = true
  self.operand_end = self.pos
}

///|
fn Lexer::run(self : Lexer) -> Unit {
  let line = self.line
  match self.block {
    Text =>
      if self.top() is Markup(nesting~, ..) {
        if is_blank(line) {
          // A paragraph's end closes what it left open.
          self.set_top(Markup(strong=false, emph=false, nesting~))
          return
        }
        self.markers()
      }
    Comment(_, operand~) => {
      self.operand = operand
      self.comment()
    }
    Quoted => self.quoted()
    Raw(raw) => self.raw(raw, raw_strip(line, raw.indent))
  }
  while self.pos < line.length() {
    match self.top() {
      Markup(strong~, emph~, nesting~) => self.markup(strong, emph, nesting)
      Math => self.math()
      _ => self.code()
    }
  }
  // Code after `#` ends with its line, but not at a line inside a comment.
  if self.block is Text && self.top() is (Atom | Statement | Control(_)) {
    self.pop()
  }
  // So does a heading, with the emphasis in it.
  if self.plain is Some((_, under)) &&
    under == self.frames.length() &&
    self.top() is Markup(nesting~, ..) {
    self.set_top(Markup(strong=false, emph=false, nesting~))
  }
}

///|
/// Block comments nest.
fn Lexer::comment(self : Lexer) -> Unit {
  guard self.block is Comment(depth, operand~) else { return }
  let line = self.line
  let mut depth = depth
  let mut at = self.pos
  while at < line.length() && depth > 0 {
    match line[at:] {
      ['*', '/', ..] => {
        depth -= 1
        at += 2
      }
      ['/', '*', ..] => {
        depth += 1
        at += 2
      }
      _ => at = after_character(line, at)
    }
  }
  self.take(at, comment)
  self.block = if depth > 0 { Comment(depth, operand~) } else { Text }
}

///|
/// Read a comment, if one starts here.
fn Lexer::comments(self : Lexer) -> Bool {
  match self.line[self.pos:] {
    ['/', '/', ..] => self.take(self.line.length(), comment)
    ['/', '*', ..] => {
      self.take(self.pos + 2, comment)
      self.block = Comment(1, operand=self.operand)
      self.comment()
    }
    _ => return false
  }
  true
}

///|
/// The end of the escape at the `\` at `at`: `\u{…}`, or one character.
fn Lexer::escape_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  match line[at + 1:] {
    ['u', '{', ..] => {
      let end = skip(line, at + 3, c => {
        c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
      })
      if end < line.length() && line[end] == '}' {
        end + 1
      } else {
        at + 2
      }
    }
    [] => at + 1
    [_, ..] => after_character(line, at + 1)
  }
}

///|
/// A string from `pos`, past its opening quote. It may span lines.
fn Lexer::quoted(self : Lexer) -> Unit {
  let line = self.line
  while self.pos < line.length() {
    match line[self.pos] {
      '"' => {
        self.take(self.pos + 1, string)
        self.block = Text
        self.ends_operand()
        return
      }
      '\\' => self.take(self.escape_end(self.pos), escape)
      _ => self.take(skip(line, self.pos, c => !(c is ('"' | '\\'))), string)
    }
  }
}

///|
fn Lexer::open_quoted(self : Lexer) -> Unit {
  self.take(self.pos + 1, string)
  self.block = Quoted
  self.quoted()
}

///|
/// Raw text at its opening backticks.
fn Lexer::open_raw(self : Lexer) -> Unit {
  let line = self.line
  let start = self.pos
  let text = skip(line, start, c => c == '`')
  let ticks = text - start
  if ticks == 2 {
    // Empty raw text.
    self.take(text, string)
    self.ends_operand()
    return
  }
  if ticks == 1 {
    self.take(text, string)
    self.raw({ ticks, indent: 0, code: None, }, text)
    return
  }
  let end = skip(line, text, c => !is_space(c) && c != '`')
  self.take(end, meta)
  let language = if end > text {
    self.languages.index(line[text:end].to_lower().to_owned())
  } else {
    -1
  }
  let raw = Raw::{
    ticks,
    indent: skip(line, 0, c => c == ' '),
    code: if language >= 0 {
      Some((language, self.languages.tokenizers[language].initial))
    } else {
      None
    },
  }
  if is_blank(line[end:]) {
    // The text starts on the next line.
    self.pos = line.length()
    self.block = Raw(raw)
  } else {
    self.raw(raw, end)
  }
}

///|
/// The part of raw text on this line, from `from`.
fn Lexer::raw(self : Lexer, raw : Raw, from : Int32) -> Unit {
  let line = self.line
  let close = closing_ticks(line, from, raw.ticks)
  let end = close.unwrap_or(line.length())
  let mut raw = raw
  // The closing backticks often have a line of their own, which is not part
  // of the text.
  if close is None || !is_blank(line[from:end]) {
    if raw.code is Some((language, state)) {
      let { ticks, indent, .. } = raw
      let next = self.sink.embed(
        from,
        self.languages.tokenizers[language],
        line[from:end],
        state,
        following=next => {
          if close is Some(_) {
            return None
          }
          let strip = raw_strip(next, indent)
          match closing_ticks(next, strip, ticks) {
            Some(end) if is_blank(next[strip:end]) => None
            Some(end) => Some(next[strip:end])
            None => Some(next[strip:])
          }
        },
      )
      raw = { ..raw, code: Some((language, next)), }
    } else {
      self.sink.push(from, end, string)
    }
  }
  self.pos = end
  if close is Some(_) {
    self.take(end + raw.ticks, if raw.ticks == 1 { string } else { meta })
    self.block = Text
    self.ends_operand()
  } else {
    self.block = Raw(raw)
  }
}

///|
/// The end of a label `<name>` that starts at `at`.
fn Lexer::label_end(self : Lexer, at : Int32) -> Int32? {
  let start = at + 1
  let end = skip(self.line, start, c => is_name_char(c) || c is (':' | '.'))
  if end > start && end < self.line.length() && self.line[end] == '>' {
    Some(end + 1)
  } else {
    None
  }
}

///|
/// The frame of the code that the keyword `word` starts after a `#`.
fn keyword_frame(word : StringView) -> Frame? {
  match word {
    "let" | "set" | "show" | "import" | "include" | "return" => Some(Statement)
    "if" => Some(Control(past_body=false, conditional=true))
    "for" | "while" => Some(Control(past_body=false, conditional=false))
    _ => None
  }
}

///|
/// Enter the code after a `#`, in markup or math, unless no expression
/// follows it.
fn Lexer::open_code(self : Lexer) -> Bool {
  let at = self.pos
  let start = at + 1
  let next = self.peek(1)
  let frame : Frame = match next {
    Some(c) if is_name_start(c) =>
      keyword_frame(self.line[start:skip(self.line, start, is_name_char)]).unwrap_or(
        Atom,
      )
    Some('0'..<='9' | '"' | '`' | '$' | '(' | '[' | '{') => Atom
    Some('<') if self.label_end(start) is Some(_) => Atom
    _ => return false
  }
  self.hash = at
  self.pos = start
  self.operand = false
  self.declares = false
  self.frames.push(frame)
  true
}

///|
/// What only the start of a line of markup can be: a heading, or the marker
/// of a list item or described term. An item may start with another marker.
fn Lexer::markers(self : Lexer) -> Unit {
  let line = self.line
  while true {
    let start = skip(line, self.pos, is_space)
    self.pos = start
    guard start < line.length() else { return }
    let end = match line[start] {
      '=' => skip(line, start, c => c == '=')
      '-' | '+' | '/' => start + 1
      '0'..<='9' => {
        let end = skip(line, start, is_digit)
        guard end < line.length() && line[end] == '.' else { return }
        end + 1
      }
      _ => return
    }
    guard end == line.length() || is_space(line[end]) else { return }
    match line[start] {
      '=' => {
        self.take(end, heading)
        self.plain = Some((heading, self.frames.length()))
        return
      }
      '/' => {
        self.take(end, punctuation)
        self.plain = Some((strong_text, self.frames.length()))
        return
      }
      _ => self.take(end, punctuation)
    }
  }
}

///|
/// Ordinary text up to `end`.
fn Lexer::text(self : Lexer, end : Int32) -> Unit {
  let tag = match self.top() {
    Markup(strong=true, ..) => Some(strong_text)
    Markup(emph=true, ..) => Some(emphasis)
    _ => self.plain.map(plain => plain.0)
  }
  if tag is Some(tag) {
    self.sink.push(self.pos, end, tag)
  }
  self.pos = end
}

///|
/// Whether the `*` or `_` here is inside a word, as in `snake_case`.
fn Lexer::in_word(self : Lexer) -> Bool {
  self.pos > 0 &&
  is_word(self.line[self.pos - 1]) &&
  self.peek(1) is Some(next) &&
  is_word(next)
}

///|
fn Lexer::markup(
  self : Lexer,
  strong : Bool,
  emph : Bool,
  nesting : Int32,
) -> Unit {
  let line = self.line
  let at = self.pos
  if self.comments() {
    return
  }
  match line[at:] {
    ['\\', ..] => self.escape()
    ['`', ..] => self.open_raw()
    ['$', ..] => {
      self.take(at + 1, keyword)
      self.frames.push(Math)
    }
    ['#', ..] => if !self.open_code() { self.text(at + 1) }
    ['<', ..] if self.label_end(at) is Some(end) => {
      self.take(end, link)
      // A label ends its heading.
      if self.plain is Some((tag, under)) &&
        tag == heading &&
        under == self.frames.length() {
        self.plain = None
      }
    }
    ['@', ..] => self.reference()
    ['*' | '_', ..] if self.in_word() => self.text(at + 1)
    ['*', ..] => {
      self.set_top(Markup(strong=!strong, emph~, nesting~))
      self.take(at + 1, strong_text)
    }
    ['_', ..] => {
      self.set_top(Markup(strong~, emph=!emph, nesting~))
      self.take(at + 1, if strong { strong_text } else { emphasis })
    }
    ['.', '.', '.', ..] | ['-', '-', '-', ..] => self.take(at + 3, escape)
    ['-', '-' | '?', ..] => self.take(at + 2, escape)
    ['~', ..] => self.take(at + 1, escape)
    [':', ..] if self.plain is Some((tag, under)) &&
      tag == strong_text &&
      under == self.frames.length() => {
      // The end of the term in `/ Term: description`.
      self.plain = None
      self.take(at + 1, punctuation)
    }
    ['[', ..] => {
      // The document's own brackets close nothing, so need no count.
      if self.frames.length() > 1 {
        self.set_top(Markup(strong~, emph~, nesting=nesting + 1))
      }
      self.text(at + 1)
    }
    [']', ..] if nesting > 0 => {
      self.set_top(Markup(strong~, emph~, nesting=nesting - 1))
      self.text(at + 1)
    }
    [']', ..] if self.frames.length() > 1 => self.close_content()
    ['h', 't', 't', 'p', ':', '/', '/', ..]
    | ['h', 't', 't', 'p', 's', ':', '/', '/', ..] =>
      self.take(self.url_end(), link)
    _ =>
      // Ordinary text up to the next character that may start syntax.
      self.text(
        skip(line, at + 1, c => {
          !(c
          is ('\\'
          | '`'
          | '$'
          | '#'
          | '<'
          | '@'
          | '*'
          | '_'
          | '.'
          | '-'
          | '~'
          | ':'
          | '['
          | ']'
          | '/'
          | 'h'))
        }),
      )
  }
}

///|
/// An escaped character, or a `\` alone, which breaks the line.
fn Lexer::escape(self : Lexer) -> Unit {
  let end = match self.peek(1) {
    Some(c) if !is_space(c) => self.escape_end(self.pos)
    _ => self.pos + 1
  }
  self.take(end, escape)
}

///|
/// `@name`, and the supplement in `@name[p. 7]`.
fn Lexer::reference(self : Lexer) -> Unit {
  let start = self.pos + 1
  let mut end = skip(self.line, start, c => is_name_char(c) || c is (':' | '.'))
  // Punctuation after the name ends the sentence, not the name.
  while end > start && self.line[end - 1] is (':' | '.') {
    end -= 1
  }
  if end == start {
    self.text(start)
    return
  }
  self.take(end, link)
  if self.peek(0) == Some('[') {
    self.open_content()
  }
}

///|
/// The end of the bare URL here. Brackets in it balance, and punctuation at
/// its end belongs to the sentence.
fn Lexer::url_end(self : Lexer) -> Int32 {
  let line = self.line
  let brackets : Array[UInt16] = []
  let mut end = self.pos
  while end < line.length() {
    match line[end] {
      '(' => brackets.push(')')
      '[' => brackets.push(']')
      ')' | ']' as c => if brackets.pop() != Some(c) { break }
      '0'..<='9'
      | 'a'..<='z'
      | 'A'..<='Z'
      | '!'
      | '#'
      | '$'
      | '%'
      | '&'
      | '*'
      | '+'
      | ','
      | '-'
      | '.'
      | '/'
      | ':'
      | ';'
      | '='
      | '?'
      | '@'
      | '_'
      | '~'
      | '\'' => ()
      _ => break
    }
    end += 1
  }
  while line[end - 1] is ('!' | ',' | '.' | ':' | ';' | '?' | '\'') {
    end -= 1
  }
  end
}

///|
fn Lexer::open_content(self : Lexer) -> Unit {
  self.take(self.pos + 1, punctuation)
  self.frames.push(plain_markup)
  self.markers()
}

///|
/// A `]` that closes the innermost content, with any code in it left open.
/// Without content to close, it is only punctuation.
fn Lexer::close_content(self : Lexer) -> Unit {
  self.take(self.pos + 1, punctuation)
  for depth = self.frames.length() - 1; depth > 0; depth = depth - 1 {
    match self.frames[depth] {
      Markup(_) => {
        self.pop_to(depth)
        break
      }
      Math => break
      _ => ()
    }
  }
  self.ends_operand()
}

///|
/// A `)` or `}`, which closes its opener with any code in it left open.
fn Lexer::close_bracket(self : Lexer) -> Unit {
  let round = self.line[self.pos] == ')'
  self.take(self.pos + 1, punctuation)
  for depth = self.frames.length() - 1; depth > 0; depth = depth - 1 {
    match self.frames[depth] {
      Markup(_) | Math => break
      Paren(_) if round => {
        self.pop_to(depth)
        break
      }
      Brace if !round => {
        self.pop_to(depth)
        break
      }
      _ => ()
    }
  }
  self.ends_operand()
}

///|
/// One token of math. Brackets, commas and symbols stay plain: brackets need
/// not match there, as in `$[0, 1)$`.
fn Lexer::math(self : Lexer) -> Unit {
  let line = self.line
  let at = self.pos
  if self.comments() {
    return
  }
  match line[at] {
    '$' => {
      self.take(at + 1, keyword)
      self.pop()
      self.ends_operand()
    }
    '\\' => self.escape()
    '"' => self.open_quoted()
    '#' => if !self.open_code() { self.pos = at + 1 }
    '0'..<='9' => {
      let mut end = skip(line, at, is_digit)
      if line[end:] is ['.', '0'..<='9', ..] {
        end = skip(line, end + 1, is_digit)
      }
      self.take(end, number)
    }
    '^'
    | '_'
    | '&'
    | '\''
    | '/'
    | '+'
    | '-'
    | '*'
    | '='
    | '<'
    | '>'
    | '!'
    | '|'
    | '~'
    | ':' => self.take(at + 1, operator)
    c if is_letter(c) => {
      let mut end = skip(line, at, c => is_letter(c) || is_digit(c))
      // Longer names may have variants: `arrow.r.long`.
      if end - at > 1 {
        while end + 1 < line.length() &&
              line[end] == '.' &&
              is_letter(line[end + 1]) {
          end = skip(line, end + 1, c => is_letter(c) || is_digit(c))
        }
      }
      let call = end - at > 1 && end < line.length() && line[end] == '('
      self.take(end, if call { function } else { variable })
    }
    _ => self.pos = after_character(line, at)
  }
}

///|
/// One token of code, or the end of the code after a `#`.
fn Lexer::code(self : Lexer) -> Unit {
  let at = self.pos
  let c = self.line[at]
  let frame = self.top()
  if frame is (Atom | Statement | Control(_)) && c == ';' {
    if self.operand || !(frame is Atom) {
      self.take(at + 1, punctuation)
    }
    self.pop()
    return
  }
  if c == '$' &&
    self.operand &&
    frame is (Statement | Control(past_body=false, ..)) &&
    self.frames[self.frames.length() - 2] is Math {
    // The end of the math around it, as in `$#let x = 1$`.
    self.pop()
    return
  }
  match frame {
    Atom => {
      let goes_on = if self.operand {
        c is ('(' | '[') ||
        (c == '.' && self.peek(1) is Some(next) && is_name_start(next))
      } else {
        // At its start, or after `context`.
        is_space(c) ||
        is_name_start(c) ||
        is_digit(c) ||
        c is ('"' | '`' | '$' | '(' | '[' | '{' | '<' | '/')
      }
      if !goes_on {
        self.pop()
        return
      }
      if !self.operand &&
        keyword_frame(self.line[at:skip(self.line, at, is_name_char)])
        is Some(frame) {
        self.set_top(frame)
      }
    }
    Statement =>
      if c == ']' {
        self.pop()
        return
      }
    Control(past_body=true, conditional~) => {
      let start = skip(self.line, at, is_space)
      let end = skip(self.line, start, is_name_char)
      if conditional && self.line[start:end] is "else" {
        self.pos = start
        self.take(end, keyword)
        // The last body comes next, unless an `if` does.
        self.set_top(Control(past_body=false, conditional=false))
        self.operand = true
        self.operand_end = -1
      } else if conditional && self.line[start:] is ['/', '/' | '*', ..] {
        // An `else` may follow a comment.
        self.pos = start
        ignore(self.comments())
      } else {
        self.pop()
      }
      return
    }
    Control(past_body=false, conditional~) =>
      if c is (']' | ')' | '}') {
        self.pop()
        return
      } else if self.operand &&
        (c == '{' || (c == '[' && self.operand_end != at)) {
        self.set_top(Control(past_body=true, conditional~))
      } else if self.line[at:skip(self.line, at, is_name_char)] is "if" {
        self.set_top(Control(past_body=false, conditional=true))
      }
    _ => ()
  }
  self.code_token()
}

///|
fn Lexer::code_token(self : Lexer) -> Unit {
  let line = self.line
  let at = self.pos
  if self.comments() {
    return
  }
  match line[at] {
    '"' => self.open_quoted()
    '`' => self.open_raw()
    '$' => {
      self.take(at + 1, keyword)
      self.frames.push(Math)
    }
    '[' => {
      self.declares = false
      self.open_content()
    }
    '(' | '{' as c => {
      let frame : Frame = if c == '{' {
        Brace
      } else if self.declares || self.top() is Paren(Pattern) {
        Paren(Pattern)
      } else if self.operand && self.operand_end == at {
        Paren(Arguments)
      } else {
        Paren(Group)
      }
      self.take(at + 1, punctuation)
      self.frames.push(frame)
      self.operand = false
      self.declares = false
    }
    ')' | '}' => self.close_bracket()
    ']' => self.close_content()
    '<' if self.label_end(at) is Some(end) => {
      self.take(end, link)
      self.ends_operand()
    }
    '.' if self.peek(1) is Some(next) && is_name_start(next) => {
      self.take(at + 1, punctuation)
      let end = skip(line, self.pos, is_name_char)
      self.take(end, if self.calls(end) { function } else { property })
      self.ends_operand()
    }
    '.' if self.peek(1) is Some('0'..<='9') => self.number()
    '.' if self.peek(1) == Some('.') => {
      self.take(at + 2, operator)
      self.operand = false
    }
    '0'..<='9' => self.number()
    ',' | ':' | ';' => {
      self.take(at + 1, punctuation)
      self.operand = false
      self.declares = false
    }
    '+' | '-' | '*' | '/' | '=' | '<' | '>' | '!' | '.' as c => {
      self.take(at + 1, operator)
      // The `*` of `import "a.typ": *` is an operand.
      self.operand = c == '*' && !self.operand
      self.declares = false
    }
    c if is_name_start(c) => self.name()
    _ => self.pos = after_character(line, at)
  }
}

///|
/// Whether a name that ends at `end` is called there.
fn Lexer::calls(self : Lexer, end : Int32) -> Bool {
  self.line[end:] is ['(' | '[', ..]
}

///|
/// A number with its unit: `0xff`, `1.5e-3`, `12pt`, `50%`.
fn Lexer::number(self : Lexer) -> Unit {
  let line = self.line
  let at = self.pos
  let mut end = at
  if !(line[at:] is ['0', 'x' | 'o' | 'b', ..]) {
    end = skip(line, at, is_digit)
    // `1.max(2)` calls a method, and `1..` ends in an operator.
    if line[end:] is ['.', .. rest] &&
      !(rest is [_, ..] && (rest[0] == '.' || is_name_start(rest[0]))) {
      end = skip(line, end + 1, is_digit)
    }
    if line[end:] is ['e' | 'E', '+' | '-', '0'..<='9', ..] {
      end = skip(line, end + 2, is_digit)
    }
  }
  end = skip(line, end, c => c is ('0'..<='9' | 'a'..<='z' | 'A'..<='Z' | '%'))
  self.take(end, number)
  self.ends_operand()
}

///|
fn Lexer::name(self : Lexer) -> Unit {
  let line = self.line
  let end = skip(line, self.pos, is_name_char)
  let frame = self.top()
  match line[self.pos:end] {
    "none" | "auto" | "true" | "false" => {
      self.take(end, constant)
      self.ends_operand()
      return
    }
    "let" | "for" | "as" => {
      self.take(end, keyword)
      self.operand = false
      self.declares = true
      return
    }
    "context" => {
      self.take(end, keyword)
      self.operand = false
      return
    }
    "and"
    | "or"
    | "not"
    | "in"
    | "if"
    | "else"
    | "while"
    | "break"
    | "continue"
    | "return"
    | "import"
    | "include"
    | "set"
    | "show" => {
      self.take(end, keyword)
      // `#break` is whole.
      self.operand = frame is Atom
      self.operand_end = -1
      return
    }
    _ => ()
  }
  let colon = skip(line, end, is_space)
  let tag = if frame is Paren(kind) && line[colon:] is [':', ..] {
    if kind is Arguments {
      attribute
    } else {
      property
    }
  } else if self.calls(end) {
    if self.declares {
      function.add(Declaration)
    } else {
      function
    }
  } else if self.declares || frame is Paren(Pattern) {
    variable.add(Declaration)
  } else {
    variable
  }
  self.take(end, tag)
  self.declares = false
  self.ends_operand()
}
