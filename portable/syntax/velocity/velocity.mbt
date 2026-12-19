///|
/// Velocity templates as a `Mode[State]`: directives and references over
/// HTML.
///
/// Directives (`#if(...)`, `#{else}`, `#@block(...)` and macro calls
/// `#name(...)`), references (`$name`, `$!name`, `${name}` with property,
/// method and index chains), comments `##` and `#* *#`, and unparsed
/// blocks `#[[ ... ]]#`, whose content is not parsed. A backslash before
/// `$` or `#` makes it literal text, and a `$` or `#` that starts no
/// construct is text.
///
/// The text around them is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let base = @template.Base::html(resolve)
  @syntax.Mode::new("velocity", initial={ base: None, at: Text, }, tokenize_line=(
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
  /// Inside `#* ... *#`, which goes back to text, or to the brackets it
  /// interrupted.
  Comment(Expr?)
  /// Inside `#[[ ... ]]#`.
  Unparsed
  /// Inside the brackets of a directive's parameters, a method's arguments
  /// or an index.
  Expr(Expr)
}

///|
#derive(Eq, Hash, Debug)
priv struct Expr {
  /// Brackets open, at least 1.
  depth : Int32
  /// The quote of the open string, or 0.
  quote : UInt16
  /// The brackets belong to a reference, whose chain may go on after them.
  reference : Bool
  /// That reference is braced, `${...}`, and ends at a `}`.
  braced : Bool
  /// The next word follows a `.`.
  dot : Bool
}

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
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
/// Directives, which are keywords with or without parameters.
let directives : @syntax.WordSet = @syntax.WordSet::new([
  "if", "elseif", "else", "end", "foreach", "set", "include", "parse", "macro", "define",
  "evaluate", "break", "stop",
])

///|
/// Directives that take no parameters: a `(` after them is text.
let bare_directives : @syntax.WordSet = @syntax.WordSet::new([
  "else", "end", "break", "stop",
])

///|
/// References Velocity defines itself.
let builtins : @syntax.WordSet = @syntax.WordSet::new([
  "foreach", "velocityCount", "velocityHasNext", "bodyContent",
])

///|
/// What starts at a `#` or `$` in text.
priv enum Construct {
  Reference
  LineComment
  BlockComment
  Unparsed
  /// A directive whose keyword ends at `end`, and whether a `(` after it
  /// opens its parameters.
  Directive(end~ : Int32, params~ : Bool)
}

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
      Comment(back) => self.comment_part(back)
      Unparsed => self.unparsed_part()
      Expr(expr) => self.expr_part(expr)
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
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\n' | '\u{c}')
}

///|
fn is_ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn is_ident(c : UInt16) -> Bool {
  is_ident_start(c) || c is ('0'..<='9')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Run::ident_end(self : Run, from : Int32) -> Int32 {
  let text = self.text
  let mut j = from
  while j < text.length() && is_ident(text[j]) {
    j += 1
  }
  j
}

///|
fn Run::char_at(self : Run, pos : Int32) -> UInt16 {
  if pos >= 0 && pos < self.text.length() {
    self.text[pos]
  } else {
    0
  }
}

///|
/// The directive at `i`, a `#`, or `None` when `#` starts no directive
/// there: a known directive, a braced one (`#{else}`), or a macro call
/// `#name(...)` or `#@name(...)`.
fn Run::directive(self : Run, i : Int32) -> Construct? {
  let mut j = i + 1
  let braced = self.char_at(j) == '{'
  if braced {
    j += 1
  }
  let block = self.char_at(j) == '@'
  if block {
    j += 1
  }
  guard is_ident_start(self.char_at(j)) else { return None }
  let name_start = j
  let end = self.ident_end(j)
  let name = self.text[name_start:end]
  if braced {
    guard self.char_at(end) == '}' else { return None }
    return Some(Directive(end=end + 1, params=!bare_directives.contains(name)))
  }
  if !block && directives.contains(name) {
    return Some(Directive(end~, params=!bare_directives.contains(name)))
  }
  // A macro call needs its parameters.
  let mut k = end
  while is_space(self.char_at(k)) {
    k += 1
  }
  if self.char_at(k) == '(' {
    Some(Directive(end~, params=true))
  } else {
    None
  }
}

///|
/// A reference starts at `i`, a `$`.
fn Run::reference_at(self : Run, i : Int32) -> Bool {
  let mut j = i + 1
  if self.char_at(j) == '!' {
    j += 1
  }
  if self.char_at(j) == '{' {
    j += 1
  }
  is_ident_start(self.char_at(j))
}

///|
/// The construct that starts at `i`, if any.
fn Run::construct(self : Run, i : Int32) -> Construct? {
  let c = self.text[i]
  guard c is ('#' | '$') else { return None }
  // `\$name` and `\#if` are literal.
  if self.char_at(i - 1) == '\\' {
    return None
  }
  if c == '$' {
    return if self.reference_at(i) { Some(Reference) } else { None }
  }
  match self.char_at(i + 1) {
    '#' => Some(LineComment)
    '*' => Some(BlockComment)
    '[' if self.char_at(i + 2) == '[' => Some(Unparsed)
    _ => self.directive(i)
  }
}

///|
fn Run::text_part(self : Run) -> Unit {
  let text = self.text
  let len = text.length()
  let start = self.pos
  let mut i = start
  let mut found = None
  while i < len {
    found = self.construct(i)
    if found is Some(_) {
      break
    }
    i += 1
  }
  self.embed(start, i)
  guard found is Some(construct) else {
    self.pos = len
    return
  }
  match construct {
    Reference => {
      self.pos = i
      self.reference()
    }
    LineComment => {
      self.sink.push(i, len, comment)
      self.pos = len
    }
    BlockComment => {
      self.sink.push(i, i + 2, comment)
      self.pos = i + 2
      self.at = Comment(None)
    }
    Unparsed => {
      self.sink.push(i, i + 3, meta)
      self.pos = i + 3
      self.at = Unparsed
    }
    Directive(end~, params~) => {
      self.sink.push(i, end, keyword)
      self.pos = end
      guard params else { return }
      let mut k = end
      while k < len && is_space(text[k]) {
        k += 1
      }
      if k < len && text[k] == '(' {
        self.sink.push(k, k + 1, punctuation)
        self.pos = k + 1
        self.at = Expr({
          depth: 1,
          quote: 0,
          reference: false,
          braced: false,
          dot: false,
        })
      }
    }
  }
}

///|
fn Run::comment_part(self : Run, back : Expr?) -> Unit {
  let text = self.text
  let start = self.pos
  match text[start:].find("*#") {
    Some(offset) => {
      self.sink.push(start, start + offset + 2, comment)
      self.pos = start + offset + 2
      self.at = match back {
        Some(expr) => Expr(expr)
        None => Text
      }
    }
    None => {
      self.sink.push(start, text.length(), comment)
      self.pos = text.length()
    }
  }
}

///|
fn Run::unparsed_part(self : Run) -> Unit {
  let text = self.text
  let start = self.pos
  match text[start:].find("]]#") {
    Some(offset) => {
      self.embed(start, start + offset)
      self.sink.push(start + offset, start + offset + 3, meta)
      self.pos = start + offset + 3
      self.at = Text
    }
    None => {
      self.embed(start, text.length())
      self.pos = text.length()
    }
  }
}

///|
/// The head of a reference at `pos`: `$`, `$!`, `${` or `$!{` and its name.
/// Returns its end and whether it is braced.
fn Run::head(self : Run, pos : Int32) -> (Int32, Bool) {
  let mut j = pos + 1
  if self.char_at(j) == '!' {
    j += 1
  }
  let braced = self.char_at(j) == '{'
  if braced {
    j += 1
  }
  let name_start = j
  let end = self.ident_end(j)
  let token = if builtins.contains(self.text[name_start:end]) {
    builtin_variable
  } else {
    variable
  }
  self.sink.push(pos, end, token)
  (end, braced)
}

///|
/// A reference in text at `self.pos`, with its chain.
fn Run::reference(self : Run) -> Unit {
  let (end, braced) = self.head(self.pos)
  self.pos = end
  self.chain(braced)
}

///|
/// The rest of a reference's chain at `self.pos`: `.property`,
/// `.method(...)` and `[index]`, then the `}` of a braced reference.
/// Brackets switch to `Expr`, which comes back here once they close.
fn Run::chain(self : Run, braced : Bool) -> Unit {
  let text = self.text
  let len = text.length()
  self.at = Text
  while true {
    let p = self.pos
    if self.char_at(p) == '.' && is_ident_start(self.char_at(p + 1)) {
      let j = self.ident_end(p + 1)
      self.sink.push(p, p + 1, punctuation)
      if self.char_at(j) == '(' {
        self.sink.push(p + 1, j, function)
        self.sink.push(j, j + 1, punctuation)
        self.pos = j + 1
        self.at = Expr({
          depth: 1,
          quote: 0,
          reference: true,
          braced,
          dot: false,
        })
        return
      }
      self.sink.push(p + 1, j, property)
      self.pos = j
      continue
    }
    if self.char_at(p) == '[' {
      self.sink.push(p, p + 1, punctuation)
      self.pos = p + 1
      self.at = Expr({
        depth: 1,
        quote: 0,
        reference: true,
        braced,
        dot: false,
      })
      return
    }
    break
  }
  if braced && self.pos < len && text[self.pos] == '}' {
    self.sink.push(self.pos, self.pos + 1, variable)
    self.pos += 1
  }
}

///|
/// A string's content from `pos` up to its closing `quote` or the end of
/// the line. Double-quoted strings interpolate references. Returns the end
/// and whether the string closed.
fn Run::string_part(self : Run, pos : Int32, quote : UInt16) -> (Int32, Bool) {
  let text = self.text
  let len = text.length()
  let mut start = pos
  let mut j = pos
  while j < len {
    let c = text[j]
    if c == '\\' {
      j = (j + 2).min(len)
      continue
    }
    if c == quote {
      self.sink.push(start, j + 1, string)
      return (j + 1, true)
    }
    if quote == '"' && c == '$' && self.reference_at(j) {
      self.sink.push(start, j, string)
      let (end, braced) = self.head(j)
      let mut k = end
      while self.char_at(k) == '.' && is_ident_start(self.char_at(k + 1)) {
        let e = self.ident_end(k + 1)
        self.sink.push(k, k + 1, punctuation)
        self.sink.push(k + 1, e, property)
        k = e
      }
      if braced && self.char_at(k) == '}' {
        self.sink.push(k, k + 1, variable)
        k += 1
      }
      start = k
      j = k
      continue
    }
    j += 1
  }
  self.sink.push(start, len, string)
  (len, false)
}

///|
fn Run::expr_part(self : Run, expr : Expr) -> Unit {
  let text = self.text
  let len = text.length()
  let mut depth = expr.depth
  let mut quote = expr.quote
  let mut dot = expr.dot
  while self.pos < len {
    let pos = self.pos
    let c = text[pos]
    if quote != 0 {
      let (end, closed) = self.string_part(pos, quote)
      if closed {
        quote = 0
      }
      self.pos = end
      continue
    }
    if is_space(c) {
      self.pos = pos + 1
      continue
    }
    // Comments may sit between parameters.
    if c == '#' && self.char_at(pos + 1) == '#' {
      self.sink.push(pos, len, comment)
      self.pos = len
      break
    }
    if c == '#' && self.char_at(pos + 1) == '*' {
      match text[pos + 2:].find("*#") {
        Some(offset) => {
          self.sink.push(pos, pos + 2 + offset + 2, comment)
          self.pos = pos + 2 + offset + 2
          continue
        }
        None => {
          self.sink.push(pos, len, comment)
          self.pos = len
          self.at = Comment(Some({ ..expr, depth, quote, dot, }))
          return
        }
      }
    }
    let follows_dot = dot
    dot = false
    if c == '$' && self.reference_at(pos) {
      let (end, braced) = self.head(pos)
      let mut k = end
      if braced {
        // `${a.b}`: its properties, then the `}` that closes it. With a
        // method or index in it, its `{` counts as one more bracket open.
        while self.char_at(k) == '.' && is_ident_start(self.char_at(k + 1)) {
          let e = self.ident_end(k + 1)
          if self.char_at(e) is ('(' | '[') {
            break
          }
          self.sink.push(k, k + 1, punctuation)
          self.sink.push(k + 1, e, property)
          k = e
        }
        if self.char_at(k) == '}' {
          self.sink.push(k, k + 1, variable)
          k += 1
        } else {
          depth += 1
        }
      }
      self.pos = k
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
    if is_ident_start(c) {
      let end = self.ident_end(pos)
      let word = text[pos:end]
      let token = if follows_dot {
        if self.char_at(end) == '(' {
          function
        } else {
          property
        }
      } else if word
        is ("and"
        | "or"
        | "not"
        | "eq"
        | "ne"
        | "gt"
        | "lt"
        | "ge"
        | "le"
        | "in") {
        keyword
      } else if word is ("true" | "false" | "null") {
        atom
      } else {
        variable
      }
      self.sink.push(pos, end, token)
      self.pos = end
      continue
    }
    match c {
      '"' | '\'' => {
        quote = c
        self.sink.push(pos, pos + 1, string)
        self.pos = pos + 1
        continue
      }
      '(' | '[' | '{' => {
        depth += 1
        self.sink.push(pos, pos + 1, punctuation)
      }
      ')' | ']' | '}' => {
        depth -= 1
        self.sink.push(pos, pos + 1, punctuation)
        if depth <= 0 {
          self.pos = pos + 1
          if expr.reference {
            self.chain(expr.braced)
          } else {
            self.at = Text
          }
          return
        }
      }
      '.' =>
        if self.char_at(pos + 1) == '.' {
          self.sink.push(pos, pos + 2, operator)
          self.pos = pos + 2
          continue
        } else {
          dot = true
          self.sink.push(pos, pos + 1, punctuation)
        }
      '=' | '!' | '<' | '>' | '&' | '|' | '+' | '-' | '*' | '/' | '%' =>
        self.sink.push(pos, pos + 1, operator)
      ',' | ':' | ';' => self.sink.push(pos, pos + 1, punctuation)
      _ => ()
    }
    self.pos = pos + 1
  }
  self.at = Expr({ ..expr, depth, quote, dot, })
}
