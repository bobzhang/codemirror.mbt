///|
/// Handlebars (and Mustache) templates as a `Mode[State]`: `{{ }}` tags over
/// HTML.
///
/// Mustaches `{{ }}`, unescaped `{{{ }}}`, comments `{{! }}` and
/// `{{!-- --}}`, whitespace control with `~`, and raw blocks
/// `{{{{name}}}} ... {{{{/name}}}}`, whose content is not parsed. A `\{{`
/// is literal text.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let base = @template.Base::html(resolve)
  @syntax.Mode::new("handlebars", initial={ base: None, at: Text, }, tokenize_line=(
    line,
    state,
    sink,
  ) => {
    let run = Run::{
      text: line,
      sink,
      base_language: base,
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
  /// Inside `{{! ... }}`, or `{{!-- ... --}}` when `dash`.
  Comment(dash~ : Bool)
  /// Inside a mustache closed by `close` braces: 2, 3 for `{{{`, or 4 for
  /// the opening tag of a raw block.
  Mustache(close~ : Int32, expr~ : Expr)
  /// The content of the raw block `name`.
  Raw(String)
}

///|
#derive(Eq, Hash, Debug)
priv struct Expr {
  /// The quote of the open string, or 0.
  quote : UInt16
  /// Nothing has been read in the mustache yet.
  first : Bool
  /// The mustache closes a block: `{{/name}}`.
  closing : Bool
  /// The name a raw block's opening tag gives it, or "".
  name : String
}

///|
let fresh : Expr = { quote: 0, first: true, closing: false, name: "", }

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let data : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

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
priv struct Run {
  text : StringView
  sink : @syntax.TokenSink
  base_language : @template.Base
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
      Comment(dash~) => self.comment_part(dash)
      Mustache(close~, expr~) => self.mustache_part(close, expr)
      Raw(name) => self.raw_part(name)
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
    self.base = self.base_language.embed(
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
fn Run::text_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  let mut i = start
  while i + 1 < len {
    if text[i] == '{' && text[i + 1] == '{' {
      // `\{{` is literal; `\\{{` is a backslash and a mustache.
      let escaped = i > 0 &&
        text[i - 1] == '\\' &&
        !(i > 1 && text[i - 2] == '\\')
      if !escaped {
        break
      }
      i += 2
      continue
    }
    i += 1
  }
  if i + 1 >= len {
    self.embed(start, len)
    self.pos = len
    return
  }
  self.embed(start, i)
  let mut end = i + 2
  let close = if self.at(end, "{{") {
    end += 2
    4
  } else if self.at(end, "{") {
    end += 1
    3
  } else {
    2
  }
  if close == 2 && end < len && text[end] == '~' {
    end += 1
  }
  if close == 2 && self.at(end, "!") {
    let dash = self.at(end, "!--")
    end += if dash { 3 } else { 1 }
    self.sink.push(i, end, comment)
    self.pos = end
    self.at = Comment(dash~)
    return
  }
  self.sink.push(i, end, tag)
  self.pos = end
  self.at = Mustache(close~, expr=fresh)
}

///|
fn Run::comment_part(self : Run, dash : Bool) -> Unit {
  let text = self.text
  let start = self.pos
  let close = if dash { "--}}" } else { "}}" }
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
/// The end of a raw block's content: where `{{{{/name}}}}` starts, or the
/// line's length.
fn Run::raw_end(self : Run, name : String) -> Int32 {
  let text = self.text
  let mut from = self.pos
  while text[from:].find("{{{{/") is Some(offset) {
    let at = from + offset
    let after = at + 5 + name.length()
    if text[at + 5:].has_prefix(name) && text[after:].has_prefix("}}}}") {
      return at
    }
    from = at + 1
  }
  text.length()
}

///|
/// A raw block's content, up to its end tag, which a backslash does not
/// escape: Handlebars reads raw content verbatim.
fn Run::raw_part(self : Run, name : String) -> Unit {
  let start = self.pos
  let end = self.raw_end(name)
  self.embed(start, end)
  self.pos = end
  if end < self.text.length() {
    self.sink.push(end, end + 4, tag)
    self.pos = end + 4
    self.at = Mustache(close=4, expr=fresh)
  }
}

///|
/// The end of the closing delimiter at `pos` of a mustache closed by
/// `close` braces, or `None`.
fn Run::closer(self : Run, pos : Int32, close : Int32) -> Int32? {
  let braces = match close {
    2 => "}}"
    3 => "}}}"
    _ => "}}}}"
  }
  if self.at(pos, braces) {
    Some(pos + braces.length())
  } else if close < 4 && self.at(pos, "~") && self.at(pos + 1, braces) {
    Some(pos + 1 + braces.length())
  } else {
    None
  }
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\n' | '\u{c}')
}

///|
/// A character of a Handlebars identifier: anything but white space and
/// the punctuation Handlebars reserves. `-`, `$`, `:` and `?` are allowed.
fn is_id(c : UInt16) -> Bool {
  !is_space(c) &&
  !(c
  is ('!'
  | '"'
  | '#'
  | '%'
  | '&'
  | '\''
  | '('
  | ')'
  | '*'
  | '+'
  | ','
  | '.'
  | '/'
  | ';'
  | '<'
  | '='
  | '>'
  | '@'
  | '['
  | '\\'
  | ']'
  | '^'
  | '`'
  | '{'
  | '|'
  | '}'
  | '~'))
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Run::id_end(self : Run, from : Int32) -> Int32 {
  let text = self.text
  let mut j = from
  while j < text.length() && is_id(text[j]) {
    j += 1
  }
  j
}

///|
/// The end of a path at `from`: `../` and `./` steps, then identifiers and
/// `[literal]` segments joined by `.` or `/`. `from` itself when there is
/// none.
fn Run::path_end(self : Run, from : Int32) -> Int32 {
  let text = self.text
  let len = text.length()
  let mut j = from
  while true {
    if self.at(j, "../") {
      j += 3
    } else if self.at(j, "./") {
      j += 2
    } else {
      break
    }
  }
  let mut segments = 0
  while j < len {
    let segment = if text[j] == '[' {
      match text[j:].find("]") {
        Some(offset) => j + offset + 1
        None => j
      }
    } else {
      self.id_end(j)
    }
    if segment == j {
      break
    }
    segments += 1
    j = segment
    if j + 1 < len &&
      text[j] is ('.' | '/') &&
      (is_id(text[j + 1]) || text[j + 1] == '[') {
      j += 1
    } else {
      break
    }
  }
  if segments == 0 {
    from
  } else {
    j
  }
}

///|
fn Run::mustache_part(self : Run, close : Int32, expr : Expr) -> Unit {
  let text = self.text
  let len = text.length()
  let mut quote = expr.quote
  let mut first = expr.first
  let mut closing = expr.closing
  let mut name = expr.name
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
    if self.closer(pos, close) is Some(end) {
      self.sink.push(pos, end, tag)
      self.pos = end
      self.at = if close == 4 && !closing && name != "" {
        Raw(name)
      } else {
        Text
      }
      return
    }
    if is_space(c) {
      self.pos = pos + 1
      continue
    }
    let was_first = first
    first = false
    // A block's opening or closing helper, an inverse, a partial, a
    // decorator or an unescaped mustache: `#each`, `/each`, `^`, `>`,
    // `#>`, `#*inline`, `&`.
    if was_first && c is ('#' | '/' | '^' | '>' | '&' | '*') {
      let mut j = pos + 1
      if c == '#' && j < len && text[j] is ('>' | '*') {
        j += 1
      }
      closing = c == '/'
      let word = self.id_end(j)
      if c is ('#' | '/') && close == 4 && word > j {
        name = if closing { "" } else { text[j:word].to_owned() }
      }
      let end = if c is ('#' | '/' | '^' | '*') { word } else { j }
      self.sink.push(pos, end, keyword)
      self.pos = end
      continue
    }
    if c is ('"' | '\'') {
      quote = c
      self.sink.push(pos, pos + 1, string)
      self.pos = pos + 1
      continue
    }
    if is_digit(c) || (c == '-' && pos + 1 < len && is_digit(text[pos + 1])) {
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
    if c == '@' {
      let end = self.path_end(pos + 1)
      self.sink.push(pos, end.max(pos + 1), data)
      self.pos = end.max(pos + 1)
      continue
    }
    let end = self.path_end(pos)
    if end > pos {
      let word = text[pos:end]
      let token = if word is ("else" | "this") {
        keyword
      } else if word is ("true" | "false" | "null" | "undefined") {
        atom
      } else if word == "as" && self.next_is(end, '|') {
        keyword
      } else if end < len && text[end] == '=' {
        attribute
      } else {
        variable
      }
      if close == 4 && was_first && name == "" {
        name = word.to_owned()
      }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    let token = match c {
      '=' => Some(operator)
      '(' | ')' | '|' | '.' | '/' => Some(punctuation)
      _ => None
    }
    if token is Some(token) {
      self.sink.push(pos, pos + 1, token)
    }
    self.pos = pos + 1
  }
  self.at = Mustache(close~, expr={ quote, first, closing, name, })
}

///|
/// The next character after `pos` that is not white space is `c`.
fn Run::next_is(self : Run, pos : Int32, c : UInt16) -> Bool {
  let text = self.text
  let mut j = pos
  while j < text.length() && is_space(text[j]) {
    j += 1
  }
  j < text.length() && text[j] == c
}
