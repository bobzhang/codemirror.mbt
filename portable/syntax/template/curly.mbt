///|
/// A dialect of the template family with `{{ expression }}`,
/// `{% statement %}` and `{# comment #}` tags: Django, Jinja2, Twig and
/// Tornado.
pub(all) struct Dialect {
  /// Words that are keywords inside a statement tag. A statement's first
  /// word, the tag's name, is a keyword whatever it is.
  keywords : ReadOnlyArray[String]
  /// Words that are keywords in any tag, such as `and` and `in`.
  operators : ReadOnlyArray[String]
  /// Constants, such as `true` and `none`.
  atoms : ReadOnlyArray[String]
  /// Constants of two words with white space between them, such as Twig's
  /// `same as`.
  atom_phrases : ReadOnlyArray[(String, String)]
  /// Characters that may follow an opening delimiter or come before a
  /// closing one to control whitespace, such as Jinja's `-` in `{%-`.
  trim : String
  /// Blocks whose content is not template syntax.
  blocks : ReadOnlyArray[Block]
  /// Jinja's line syntax: `#` and a space as a line's first non-blank
  /// characters open a statement that ends with the line, and `##` starts
  /// a comment that runs to the end of the line.
  line_syntax : Bool
  /// Tornado's escapes: `{{!`, `{%!` and `{#!` are literal text.
  escapes : Bool
  /// Statements whose name comments out the rest of the tag, as Tornado's
  /// `{% comment ... %}`.
  comment_statements : ReadOnlyArray[String]
}

///|
/// A block whose content is not template syntax: it starts after a
/// statement named `open` and ends at the statement named `close`. The
/// content is a comment, or raw text highlighted in the base language.
pub(all) struct Block {
  open : String
  close : String
  comment : Bool
}

///|
/// The state of a template of the `{{ }}`, `{% %}` and `{# #}` family
/// between two lines.
#derive(Eq, Hash, Debug)
struct Curly {
  /// The base language's state; `None` is its initial state.
  base : @syntax.TokenizerState?
  at : At
}

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
priv enum At {
  /// In the base language's text.
  Text
  /// Inside `{# ... #}`.
  Comment
  /// Inside a tag.
  Tag(kind~ : Kind, expr~ : Expr)
  /// Inside the block `blocks[index]` of the dialect.
  Block(Int32)
}

///|
#derive(Eq, Hash, Debug)
priv enum Kind {
  /// `{{ ... }}`.
  Expression
  /// `{% ... %}`.
  Statement
  /// `# ...` to the end of the line, or further while a bracket or a string
  /// is open.
  LineStatement
}

///|
/// What the expression inside a tag has open.
#derive(Eq, Hash, Debug)
priv struct Expr {
  /// The quote of the open string, or 0.
  quote : UInt16
  /// No word has been read yet in a statement: the next is its name.
  first : Bool
  /// `.` or `|` when the next word is a property or a filter, or 0.
  after : UInt16
  /// Open brackets, counted in line statements only.
  depth : Int32
  /// The block the statement opens when it closes, or -1.
  block : Int32
  /// The rest of the tag is a comment.
  comment : Bool
}

///|
priv struct Config {
  keywords : @syntax.WordSet
  operators : @syntax.WordSet
  atoms : @syntax.WordSet
  atom_phrases : ReadOnlyArray[(String, String)]
  trim : String
  blocks : ReadOnlyArray[Block]
  line_syntax : Bool
  escapes : Bool
  comment_statements : @syntax.WordSet
  base : Base
}

///|
/// A mode for a template of the `{{ }}`, `{% %}` and `{# #}` family, with
/// the text between tags highlighted as HTML through `resolve` (see
/// `Base::html`). Wrap it in a language package's own state type.
pub fn curly(
  name : String,
  dialect : Dialect,
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[Curly] {
  let config = Config::{
    keywords: @syntax.WordSet::new(dialect.keywords),
    operators: @syntax.WordSet::new(dialect.operators),
    atoms: @syntax.WordSet::new(dialect.atoms),
    atom_phrases: dialect.atom_phrases,
    trim: dialect.trim,
    blocks: dialect.blocks,
    line_syntax: dialect.line_syntax,
    escapes: dialect.escapes,
    comment_statements: @syntax.WordSet::new(dialect.comment_statements),
    base: Base::html(resolve),
  }
  @syntax.Mode::new(name, initial={ base: None, at: Text, }, tokenize_line=(
    line,
    state,
    sink,
  ) => {
    let run = Run::{
      text: line,
      sink,
      config,
      pos: 0,
      base: state.base,
      at: state.at,
    }
    run.run()
  })
}

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
priv struct Run {
  text : StringView
  sink : @syntax.TokenSink
  config : Config
  mut pos : Int32
  mut base : @syntax.TokenizerState?
  mut at : At
}

///|
fn Run::run(self : Run) -> Curly {
  let len = self.text.length()
  while true {
    match self.at {
      Text => self.text_part()
      Comment => self.comment_part()
      Tag(kind~, expr~) => self.tag_part(kind, expr)
      Block(index) => self.block_part(index)
    }
    if self.pos >= len {
      break
    }
  }
  // A line statement ends with its line unless a bracket or string is open.
  if self.at is Tag(kind=LineStatement, expr~) &&
    expr.quote == 0 &&
    expr.depth == 0 {
    self.at = Text
  }
  { base: self.base, at: self.at, }
}

///|
/// Run the base language over `[start, end)`. An empty stretch is skipped
/// unless it is the whole line, so the base sees every line that is all
/// text, blank ones included.
fn Run::embed(self : Run, start : Int32, end : Int32) -> Unit {
  if end > start || self.text.length() == 0 {
    self.base = self.config.base.embed(
      self.sink,
      self.text,
      start,
      end,
      self.base,
    )
  }
}

///|
fn is_blank(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\u{c}')
}

///|
fn is_word_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '0'..<='9')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Config::is_trim(self : Config, c : UInt16) -> Bool {
  for t in self.trim {
    if t.to_int() == c.to_int() {
      return true
    }
  }
  false
}

///|
fn fresh_expr(kind : Kind) -> Expr {
  {
    quote: 0,
    first: kind is (Statement | LineStatement),
    after: 0,
    depth: 0,
    block: -1,
    comment: false,
  }
}

///|
/// The end of a two-word constant whose first word, `word`, ends at `end`.
fn Run::phrase_end(self : Run, word : StringView, end : Int32) -> Int32? {
  let text = self.text
  for phrase in self.config.atom_phrases {
    let (first, second) = phrase
    guard word == first else { continue }
    let mut k = end
    while k < text.length() && text[k] is (' ' | '\t') {
      k += 1
    }
    let stop = k + second.length()
    if k > end &&
      text[k:].has_prefix(second) &&
      !(stop < text.length() && is_word(text[stop])) {
      return Some(stop)
    }
  }
  None
}

///|
fn Run::text_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  if start == 0 && self.config.line_syntax {
    let mut i = 0
    while i < len && is_blank(text[i]) {
      i += 1
    }
    if i + 1 < len && text[i] == '#' && text[i + 1] is (' ' | '\t') {
      self.embed(0, i)
      self.sink.push(i, i + 1, tag)
      self.pos = i + 1
      self.at = Tag(kind=LineStatement, expr=fresh_expr(LineStatement))
      return
    }
  }
  let mut i = start
  while i < len {
    let c = text[i]
    if c == '{' && i + 1 < len && text[i + 1] is ('{' | '%' | '#') {
      break
    }
    if c == '#' && self.config.line_syntax && i + 1 < len && text[i + 1] == '#' {
      break
    }
    i += 1
  }
  self.embed(start, i)
  if i >= len {
    self.pos = len
    return
  }
  if text[i] == '#' {
    self.sink.push(i, len, comment)
    self.pos = len
    return
  }
  if self.config.escapes && i + 2 < len && text[i + 2] == '!' {
    self.sink.push(i, i + 3, escape)
    self.pos = i + 3
    return
  }
  match text[i + 1] {
    '#' => {
      self.sink.push(i, i + 2, comment)
      self.pos = i + 2
      self.at = Comment
    }
    opener => {
      let kind = if opener == '{' { Expression } else { Statement }
      let mut end = i + 2
      if end < len && self.config.is_trim(text[end]) {
        end += 1
      }
      self.sink.push(i, end, tag)
      self.pos = end
      self.at = Tag(kind~, expr=fresh_expr(kind))
    }
  }
}

///|
fn Run::comment_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  match text[start:].find("#}") {
    Some(offset) => {
      self.sink.push(start, start + offset + 2, comment)
      self.pos = start + offset + 2
      self.at = Text
    }
    None => {
      self.sink.push(start, len, comment)
      self.pos = len
    }
  }
}

///|
/// Where the statement closing `block` starts at or after `from`, or the
/// line's length.
fn Run::block_end(self : Run, from : Int32, block : Block) -> Int32 {
  let text = self.text
  let len = text.length()
  for i = from; i + 1 < len; i = i + 1 {
    guard text[i] == '{' && text[i + 1] == '%' else { continue }
    let mut k = i + 2
    if k < len && self.config.is_trim(text[k]) {
      k += 1
    }
    while k < len && is_blank(text[k]) {
      k += 1
    }
    let after = k + block.close.length()
    if text[k:].has_prefix(block.close) &&
      !(after < len && is_word(text[after])) {
      return i
    }
  }
  len
}

///|
fn Run::block_part(self : Run, index : Int32) -> Unit {
  let block = self.config.blocks[index]
  let start = self.pos
  let end = self.block_end(start, block)
  if block.comment {
    self.sink.push(start, end, comment)
  } else {
    self.embed(start, end)
  }
  self.pos = end
  if end < self.text.length() {
    self.at = Text
  }
}

///|
/// The end of the closing delimiter of a `kind` tag at `pos`, or `None`.
fn Run::closer(self : Run, pos : Int32, kind : Kind) -> Int32? {
  let text = self.text
  let len = text.length()
  let close : UInt16 = match kind {
    Expression => '}'
    Statement => '%'
    LineStatement => return None
  }
  if pos + 1 < len && text[pos] == close && text[pos + 1] == '}' {
    Some(pos + 2)
  } else if pos + 2 < len &&
    self.config.is_trim(text[pos]) &&
    text[pos + 1] == close &&
    text[pos + 2] == '}' {
    Some(pos + 3)
  } else {
    None
  }
}

///|
fn Run::tag_part(self : Run, kind : Kind, expr : Expr) -> Unit {
  let text = self.text
  let len = text.length()
  let config = self.config
  let mut quote = expr.quote
  let mut first = expr.first
  let mut after = expr.after
  let mut depth = expr.depth
  let mut block = expr.block
  let mut in_comment = expr.comment
  while self.pos < len {
    let pos = self.pos
    let c = text[pos]
    if quote != 0 {
      let mut j = pos
      while j < len {
        if text[j] == '\\' {
          j = (j + 2).min(len)
        } else if text[j] == quote {
          j += 1
          quote = 0
          break
        } else {
          j += 1
        }
      }
      self.sink.push(pos, j, string)
      self.pos = j
      continue
    }
    if self.closer(pos, kind) is Some(end) {
      self.sink.push(pos, end, tag)
      self.pos = end
      self.at = if block >= 0 { Block(block) } else { Text }
      return
    }
    if in_comment {
      let mut j = pos + 1
      while j < len && self.closer(j, kind) is None {
        j += 1
      }
      self.sink.push(pos, j, comment)
      self.pos = j
      continue
    }
    if is_blank(c) {
      self.pos = pos + 1
      continue
    }
    if is_word_start(c) {
      let mut j = pos + 1
      while j < len && is_word(text[j]) {
        j += 1
      }
      let word = text[pos:j]
      if !first && after == 0 && self.phrase_end(word, j) is Some(end) {
        self.sink.push(pos, end, atom)
        self.pos = end
        continue
      }
      let token = if after == '.' {
        property
      } else if after == '|' {
        function
      } else if first {
        if kind is Statement {
          for i, b in config.blocks {
            if word == b.open {
              block = i
              break
            }
          }
        }
        in_comment = config.comment_statements.contains(word)
        keyword
      } else if kind is (Statement | LineStatement) &&
        config.keywords.contains(word) {
        keyword
      } else if config.operators.contains(word) {
        keyword
      } else if config.atoms.contains(word) {
        atom
      } else if j < len && text[j] == '(' {
        function
      } else {
        variable
      }
      self.sink.push(pos, j, token)
      self.pos = j
      first = false
      after = 0
      continue
    }
    first = false
    if is_digit(c) {
      let j = number_end(text, pos)
      self.sink.push(pos, j, number)
      self.pos = j
      after = 0
      continue
    }
    // The range operator, `1..n`: what follows is no property.
    if c == '.' && pos + 1 < len && text[pos + 1] == '.' {
      self.sink.push(pos, pos + 2, operator)
      self.pos = pos + 2
      after = 0
      continue
    }
    let (token, next_after) : (@syntax.Tag, UInt16) = match c {
      '\'' | '"' => {
        quote = c
        (string, 0)
      }
      '|' => (operator, '|')
      '+'
      | '-'
      | '*'
      | '/'
      | '%'
      | '='
      | '<'
      | '>'
      | '!'
      | '?'
      | '~'
      | '^'
      | '&' => (operator, 0)
      '.' => (punctuation, '.')
      '(' | '[' | '{' => {
        if kind is LineStatement {
          depth += 1
        }
        (punctuation, 0)
      }
      ')' | ']' | '}' => {
        if depth > 0 {
          depth -= 1
        }
        (punctuation, 0)
      }
      ',' | ':' | ';' => (punctuation, 0)
      _ => {
        self.pos = pos + 1
        after = 0
        continue
      }
    }
    self.sink.push(pos, pos + 1, token)
    self.pos = pos + 1
    after = next_after
  }
  self.at = Tag(kind~, expr={
    quote,
    first,
    after,
    depth,
    block,
    comment: in_comment,
  })
}

///|
/// The end of the number at `pos`: digits with `_`, a fraction and an
/// exponent. A `.` not followed by a digit, as in the range `1..10`, ends it.
fn number_end(text : StringView, pos : Int32) -> Int32 {
  let len = text.length()
  let digits = (from : Int32) => {
    let mut j = from
    while j < len && (is_digit(text[j]) || text[j] == '_') {
      j += 1
    }
    j
  }
  let mut j = digits(pos)
  if j + 1 < len && text[j] == '.' && is_digit(text[j + 1]) {
    j = digits(j + 1)
  }
  if j < len && text[j] is ('e' | 'E') {
    let mut k = j + 1
    if k < len && text[k] is ('+' | '-') {
      k += 1
    }
    if k < len && is_digit(text[k]) {
      j = digits(k)
    }
  }
  j
}
