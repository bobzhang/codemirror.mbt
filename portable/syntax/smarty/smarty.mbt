///|
/// Smarty templates as a `Mode[State]`: `{tags}` over HTML.
///
/// Tags, `{* comments *}`, variables with their properties, modifiers and
/// attributes, and `{literal}` blocks, whose content is not parsed. `left`
/// and `right` change the delimiters. With `auto_literal`, as in Smarty 3,
/// a left delimiter followed by white space, the end of the line or the
/// right delimiter is literal text, so the braces of inline CSS and
/// JavaScript stay text.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
pub fn mode(
  left~ : String = "{",
  right~ : String = "}",
  auto_literal~ : Bool = true,
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  guard left != "" && right != "" else {
    abort("Smarty delimiters must not be empty")
  }
  let config = Config::{
    left,
    right,
    auto_literal,
    literal_end: left + "/literal" + right,
    comment_end: "*" + right,
    base: @template.Base::html(resolve),
  }
  @syntax.Mode::new("smarty", initial={ base: None, at: Text, }, tokenize_line=(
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
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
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
  /// Inside `{* ... *}`.
  Comment
  /// Inside a tag.
  Tag(Expr)
  /// Inside a `{literal}` block.
  Literal
}

///|
#derive(Eq, Hash, Debug)
priv struct Expr {
  /// The quote of the open string, or 0.
  quote : UInt16
  /// Delimiters opened inside the tag and not yet closed.
  depth : Int32
  /// No word has been read yet: the next is the tag's name.
  first : Bool
  /// What the next word follows: `.` for a property, `|` for a modifier,
  /// `$` for a variable (after which `@name` is a property), or 0.
  after : UInt16
  /// The tag is `{literal}`.
  literal : Bool
}

///|
let fresh : Expr = {
  quote: 0,
  depth: 0,
  first: true,
  after: 0,
  literal: false,
}

///|
priv struct Config {
  left : String
  right : String
  auto_literal : Bool
  literal_end : String
  comment_end : String
  base : @template.Base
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
let builtin_variable : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// Words that are operators: `{if $a eq $b}`, `{foreach $a as $b}`.
let word_operators : @syntax.WordSet = @syntax.WordSet::new([
  "eq", "ne", "neq", "gt", "lt", "gte", "ge", "lte", "le", "not", "mod", "and", "or",
  "xor", "is", "even", "odd", "div", "by", "as", "in", "instanceof",
])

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
fn Run::run(self : Run) -> State {
  let len = self.text.length()
  while true {
    match self.at {
      Text => self.text_part()
      Comment => self.comment_part()
      Tag(expr) => self.tag_part(expr)
      Literal => self.literal_part()
    }
    if self.pos >= len {
      break
    }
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
fn Run::at(self : Run, pos : Int32, s : String) -> Bool {
  self.text[pos:].has_prefix(s)
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\n' | '\u{c}')
}

///|
fn is_word_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0x80
}

///|
fn is_word(c : UInt16) -> Bool {
  is_word_start(c) || c is ('0'..<='9')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Run::word_end(self : Run, from : Int32) -> Int32 {
  let text = self.text
  let mut j = from
  while j < text.length() && is_word(text[j]) {
    j += 1
  }
  j
}

///|
/// A left delimiter at `i` opens a tag, unless auto-literal makes it text.
fn Run::opens(self : Run, i : Int32) -> Bool {
  guard self.at(i, self.config.left) else { return false }
  guard self.config.auto_literal else { return true }
  let after = i + self.config.left.length()
  after < self.text.length() &&
  !is_space(self.text[after]) &&
  !self.at(after, self.config.right)
}

///|
fn Run::text_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  let mut i = start
  while i < len && !self.opens(i) {
    i += 1
  }
  self.embed(start, i)
  if i >= len {
    self.pos = len
    return
  }
  let end = i + self.config.left.length()
  if end < len && text[end] == '*' {
    self.sink.push(i, end + 1, comment)
    self.pos = end + 1
    self.at = Comment
    return
  }
  self.sink.push(i, end, tag)
  self.pos = end
  self.at = Tag(fresh)
}

///|
fn Run::comment_part(self : Run) -> Unit {
  let text = self.text
  let start = self.pos
  let close = self.config.comment_end
  match text[start:].find(close) {
    Some(offset) => {
      let end = start + offset + close.length()
      self.sink.push(start, end, comment)
      self.pos = end
      self.at = Text
    }
    None => {
      self.sink.push(start, text.length(), comment)
      self.pos = text.length()
    }
  }
}

///|
fn Run::literal_part(self : Run) -> Unit {
  let text = self.text
  let start = self.pos
  let end = match text[start:].find(self.config.literal_end) {
    Some(offset) => start + offset
    None => text.length()
  }
  self.embed(start, end)
  self.pos = end
  if end < text.length() {
    self.at = Text
  }
}

///|
fn Run::tag_part(self : Run, expr : Expr) -> Unit {
  let text = self.text
  let len = text.length()
  let config = self.config
  let mut quote = expr.quote
  let mut depth = expr.depth
  let mut first = expr.first
  let mut after = expr.after
  let mut literal = expr.literal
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
    if self.at(pos, config.right) {
      let end = pos + config.right.length()
      self.sink.push(pos, end, tag)
      self.pos = end
      if depth > 0 {
        depth -= 1
        after = 0
        continue
      }
      self.at = if literal { Literal } else { Text }
      return
    }
    if self.at(pos, config.left) {
      let end = pos + config.left.length()
      self.sink.push(pos, end, tag)
      self.pos = end
      depth += 1
      first = true
      after = 0
      continue
    }
    if is_space(c) {
      self.pos = pos + 1
      continue
    }
    let was_first = first
    first = false
    let follows = after
    after = 0
    if c == '$' {
      let end = self.word_end(pos + 1)
      let token = if text[pos + 1:end] == "smarty" {
        builtin_variable
      } else {
        variable
      }
      self.sink.push(pos, end, token)
      self.pos = end
      after = '$'
      continue
    }
    // An array modifier, `{$items|@count}`.
    if c == '@' &&
      follows == '|' &&
      pos + 1 < len &&
      is_word_start(text[pos + 1]) {
      let end = self.word_end(pos + 1)
      self.sink.push(pos, end, function)
      self.pos = end
      continue
    }
    if c == '@' &&
      follows == '$' &&
      pos + 1 < len &&
      is_word_start(text[pos + 1]) {
      let end = self.word_end(pos + 1)
      self.sink.push(pos, end, property)
      self.pos = end
      after = '$'
      continue
    }
    if c == '#' {
      // A config variable, `#name#`.
      let end = self.word_end(pos + 1)
      if end > pos + 1 && end < len && text[end] == '#' {
        self.sink.push(pos, end + 1, variable)
        self.pos = end + 1
        continue
      }
    }
    if was_first && c == '/' && pos + 1 < len && is_word_start(text[pos + 1]) {
      let end = self.word_end(pos + 1)
      self.sink.push(pos, end, keyword)
      self.pos = end
      continue
    }
    if is_word_start(c) {
      let end = self.word_end(pos)
      let word = text[pos:end]
      let token = if follows == '.' {
        after = '$'
        property
      } else if follows == '|' {
        function
      } else if was_first {
        if depth == 0 {
          literal = word == "literal"
        }
        keyword
      } else if end < len && text[end] == '=' && !self.at(end, "==") {
        attribute
      } else if word_operators.contains(word) {
        keyword
      } else if word is ("true" | "false" | "null" | "TRUE" | "FALSE" | "NULL") {
        atom
      } else if end < len && text[end] == '(' {
        function
      } else {
        variable
      }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    if is_digit(c) {
      let mut j = pos + 1
      while j < len && is_digit(text[j]) {
        j += 1
      }
      if j + 1 < len && text[j] == '.' && is_digit(text[j + 1]) {
        j += 1
        while j < len && is_digit(text[j]) {
          j += 1
        }
      }
      self.sink.push(pos, j, number)
      self.pos = j
      continue
    }
    if self.at(pos, "->") {
      self.sink.push(pos, pos + 2, operator)
      self.pos = pos + 2
      after = '.'
      continue
    }
    let token = match c {
      '"' | '\'' => {
        quote = c
        Some(string)
      }
      '|' => {
        after = '|'
        Some(operator)
      }
      '.' => {
        after = '.'
        Some(punctuation)
      }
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
      | '&'
      | '^'
      | '~' => Some(operator)
      '[' | ']' | '(' | ')' | ',' | ':' | ';' | '{' | '}' => Some(punctuation)
      _ => None
    }
    if token is Some(token) {
      self.sink.push(pos, pos + 1, token)
    }
    self.pos = pos + 1
  }
  self.at = Tag({ quote, depth, first, after, literal, })
}
