///|
/// A CSS dialect. SCSS adds `$variables`, `#{}` interpolation, `%placeholders`
/// and `//` comments; Less adds `@variables`, `@{}` interpolation, guards
/// and `//` comments. Both nest rules inside rules.
#derive(Eq, Debug)
pub(all) enum Dialect {
  Css
  Scss
  Less
}

///|
/// CSS, SCSS or Less as a `Mode[State]`.
///
/// The state is a stack of open contexts (blocks, property values, at-rule
/// preludes, parentheses and interpolations), plus a block comment or a
/// string continued by a trailing backslash. Whether a name in a block is a
/// property or the start of a nested selector is decided on its own line: a
/// name followed by `:` is a property unless its statement ends in `{` or
/// `,` on that line.
pub fn mode(dialect~ : Dialect = Css) -> @syntax.Mode[State] {
  let name = match dialect {
    Css => "css"
    Scss => "scss"
    Less => "less"
  }
  @syntax.Mode::new(
    name,
    initial={ comment: false, string: 0, stack: @list.List([]), opened: 0, },
    tokenize_line=(line, state, sink) => {
      let depth = state.stack.length()
      let lexer = Lexer::{
        dialect,
        line,
        sink,
        stack: state.stack,
        pos: 0,
        depth,
        low: depth,
      }
      lexer.run(state)
    },
  )
  .with_indenter(indenter())
  .with_folding(
    match dialect {
      Css =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=false),
          Regions(prefix="/*", start="#region", end="#endregion"),
        ]
      Scss | Less =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=false),
          Regions(prefix="/*", start="#region", end="#endregion"),
          LineComments("//", docs=None),
        ]
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// Inside a `/* */` comment.
  comment : Bool
  /// The quote of a string continued by a backslash at the line end, or 0.
  string : UInt16
  /// The open contexts, innermost first. Empty is the top level.
  stack : @list.List[Ctx]
  /// How many of the innermost contexts the line before opened: the rest
  /// were open before it. Indentation counts a context from the line that
  /// opened it.
  opened : Int32
}

///|
#derive(Eq, Hash, Debug)
priv enum Ctx {
  /// A `{}` block: declarations, or nested rules.
  Block
  /// A property's value, after its `:`.
  Value
  /// An at-rule's prelude, after its `@keyword`.
  Prelude
  /// Parentheses, in a selector or in a value.
  Parens(selector~ : Bool)
  /// An attribute selector's brackets.
  Attr
  /// `#{}` in SCSS or `@{}` in Less.
  Interp
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
/// A value keyword such as `solid`, `auto` or `red`, and a `#hex` color.
let atom : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
/// An element selector.
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
/// A class, id or placeholder selector, and a vendor prefix.
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
/// A pseudo-class or pseudo-element.
let pseudo : @syntax.Tag = @syntax.Tag::new(Type)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
priv struct Lexer {
  dialect : Dialect
  line : StringView
  sink : @syntax.TokenSink
  mut stack : @list.List[Ctx]
  mut pos : Int32
  /// The depth of `stack`.
  mut depth : Int32
  /// The least depth the line has reached.
  mut low : Int32
}

///|
fn is_ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '\\') || c >= 0x80
}

///|
fn is_ident_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-' | '\\') || c >= 0x80
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
/// The end of the identifier at `from`, or `from` when there is none. An
/// identifier may start with one or two dashes, and `\` escapes a unit.
fn ident_end(line : StringView, from : Int32) -> Int32 {
  let n = line.length()
  let mut i = from
  while i < n && i - from < 2 && line[i] == '-' {
    i += 1
  }
  guard i < n && (is_ident_start(line[i]) || i - from == 2) else { return from }
  while i < n && is_ident_char(line[i]) {
    i += if line[i] == '\\' && i + 1 < n { 2 } else { 1 }
  }
  i
}

///|
/// The end of a number with its unit at `from`, or `from`.
fn number_end(line : StringView, from : Int32) -> Int32 {
  let n = line.length()
  let mut i = from
  if i < n && line[i] is ('-' | '+') {
    i += 1
  }
  let digits = i
  while i < n && is_digit(line[i]) {
    i += 1
  }
  if i + 1 < n && line[i] == '.' && is_digit(line[i + 1]) {
    i += 1
    while i < n && is_digit(line[i]) {
      i += 1
    }
  }
  guard i > digits && is_digit(line[i - 1]) else { return from }
  if i + 1 < n &&
    line[i] is ('e' | 'E') &&
    (
      is_digit(line[i + 1]) ||
      (line[i + 1] is ('-' | '+') && i + 2 < n && is_digit(line[i + 2]))
    ) {
    i += 2
    while i < n && is_digit(line[i]) {
      i += 1
    }
  }
  if i < n && line[i] == '%' {
    return i + 1
  }
  while i < n && is_ident_char(line[i]) && line[i] != '\\' {
    i += 1
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && is_space(line[i]) {
    i += 1
  }
  i
}

///|
/// The end of a string whose opening quote is before `from`, and whether it
/// is left open by a backslash at the end of the line.
fn string_end(line : StringView, from : Int32, quote : UInt16) -> (Int32, Bool) {
  let n = line.length()
  let mut i = from
  while i < n {
    let c = line[i]
    if c == '\\' {
      if i + 1 == n {
        return (n, true)
      }
      i += 2
      continue
    }
    if c == quote {
      return (i + 1, false)
    }
    i += 1
  }
  (n, false)
}

///|
fn Lexer::top(self : Lexer) -> Ctx? {
  match self.stack {
    More(ctx, ..) => Some(ctx)
    Empty => None
  }
}

///|
fn Lexer::push(self : Lexer, ctx : Ctx) -> Unit {
  self.stack = self.stack.prepend(ctx)
  self.depth += 1
}

///|
fn Lexer::pop(self : Lexer) -> Unit {
  if self.stack is More(_, tail~) {
    self.stack = tail
    self.depth -= 1
    if self.depth < self.low {
      self.low = self.depth
    }
  }
}

///|
/// The state at the end of the line.
fn Lexer::finish(self : Lexer, comment~ : Bool, string~ : UInt16) -> State {
  { comment, string, stack: self.stack, opened: self.depth - self.low, }
}

///|
/// At the level of whole statements: the top level or a block.
fn Lexer::statement_level(self : Lexer) -> Bool {
  self.top() is (None | Some(Block))
}

///|
/// Where names are selectors: the top level, a block or parentheses in a
/// selector.
fn Lexer::selector_level(self : Lexer) -> Bool {
  self.top() is (None | Some(Block) | Some(Parens(selector=true)))
}

///|
/// Whether the statement at `from`, after a name and its `:`, opens a rule
/// on this line: a `{` comes before any `;` or `}`. Without either, a line
/// that ends with the `,` of a selector list opens one, unless a space
/// follows the `:`, as in a property whose value continues: `a:hover,`
/// against `box-shadow: 0 1px #000,`.
fn Lexer::opens_rule(self : Lexer, from : Int32, spaced : Bool) -> Bool {
  let line = self.line
  let n = line.length()
  let mut i = from
  let mut last : UInt16 = 0
  while i < n {
    let c = line[i]
    match c {
      '{' => return true
      ';' | '}' => return false
      '#' | '@' if i + 1 < n && line[i + 1] == '{' => {
        // An interpolation, not a block.
        let mut j = i + 2
        while j < n && line[j] != '}' {
          j += 1
        }
        i = j + 1
        last = '}'
        continue
      }
      '/' if i + 1 < n && line[i + 1] == '*' => {
        let mut j = i + 2
        while j + 1 < n && !(line[j] == '*' && line[j + 1] == '/') {
          j += 1
        }
        i = j + 2
        continue
      }
      '/' if i + 1 < n && line[i + 1] == '/' && self.dialect != Css => break
      '"' | '\'' => {
        i = string_end(line, i + 1, c).0
        last = c
        continue
      }
      _ => ()
    }
    if !is_space(c) {
      last = c
    }
    i += 1
  }
  last == ',' && !spaced
}

///|
fn Lexer::emit(self : Lexer, end : Int32, tag : @syntax.Tag) -> Unit {
  self.sink.push(self.pos, end, tag)
  self.pos = end
}

///|
/// Emit a name, splitting a vendor prefix such as `-webkit-` off as meta.
fn Lexer::emit_name(self : Lexer, end : Int32, tag : @syntax.Tag) -> Unit {
  let line = self.line
  if line[self.pos] == '-' && self.pos + 1 < end && line[self.pos + 1] != '-' {
    let mut i = self.pos + 1
    while i < end && line[i] is ('a'..<='z') {
      i += 1
    }
    if i > self.pos + 1 && i + 1 < end && line[i] == '-' {
      self.emit(i + 1, meta)
    }
  }
  self.emit(end, tag)
}

///|
fn Lexer::comment(self : Lexer, from : Int32) -> Bool {
  let line = self.line
  let n = line.length()
  let mut i = from
  while i + 1 < n {
    if line[i] == '*' && line[i + 1] == '/' {
      self.emit(i + 2, comment)
      return false
    }
    i += 1
  }
  self.emit(n, comment)
  true
}

///|
fn Lexer::string(self : Lexer, from : Int32, quote : UInt16) -> UInt16 {
  let (end, open) = string_end(self.line, from, quote)
  self.emit(end, string)
  if open {
    quote
  } else {
    0
  }
}

///|
fn Lexer::run(self : Lexer, state : State) -> State {
  let line = self.line
  let n = line.length()
  if state.comment && self.comment(0) {
    return self.finish(comment=true, string=0)
  }
  if state.string != 0 {
    let open = self.string(0, state.string)
    if open != 0 {
      return self.finish(comment=false, string=open)
    }
  }
  // The name just emitted takes a value after its `:`.
  let mut takes_value = false
  // The next name in this at-rule's prelude is being defined.
  let mut defines = false
  while self.pos < n {
    let at = self.pos
    let c = line[at]
    let next = if at + 1 < n { line[at + 1] } else { 0 }
    if is_space(c) {
      self.pos += 1
      continue
    }
    let value_takes = takes_value
    takes_value = false
    match c {
      '/' if next == '*' =>
        if self.comment(at + 2) {
          return self.finish(comment=true, string=0)
        }
      '/' if next == '/' && self.dialect != Css => self.emit(n, comment)
      '"' | '\'' => {
        let open = self.string(at + 1, c)
        if open != 0 {
          return self.finish(comment=false, string=open)
        }
      }
      '{' => {
        if self.top() is Some(Value | Prelude) {
          self.pop()
        }
        self.push(Block)
        self.emit(at + 1, punctuation)
      }
      '}' => {
        while self.top() is Some(top) {
          self.pop()
          if top is (Block | Interp) {
            break
          }
        }
        self.emit(at + 1, punctuation)
      }
      ';' => {
        while self.top() is Some(Value | Prelude) {
          self.pop()
        }
        self.emit(at + 1, punctuation)
      }
      '(' => {
        self.push(Parens(selector=self.selector_level()))
        self.emit(at + 1, punctuation)
      }
      ')' => {
        if self.top() is Some(Parens(_)) {
          self.pop()
        }
        self.emit(at + 1, punctuation)
      }
      '[' => {
        self.push(
          if self.selector_level() {
            Attr
          } else {
            Parens(selector=false)
          },
        )
        self.emit(at + 1, punctuation)
      }
      ']' => {
        if self.top() is Some(Attr | Parens(_)) {
          self.pop()
        }
        self.emit(at + 1, punctuation)
      }
      ':' => {
        if value_takes {
          self.push(Value)
        }
        self.emit(at + 1, punctuation)
      }
      ',' => self.emit(at + 1, punctuation)
      '#' if next == '{' && self.dialect == Scss => {
        self.push(Interp)
        self.emit(at + 2, punctuation)
      }
      '@' if next == '{' && self.dialect == Less => {
        self.push(Interp)
        self.emit(at + 2, punctuation)
      }
      '#' => {
        let mut end = at + 1
        while end < n && is_ident_char(line[end]) {
          end += 1
        }
        self.emit(end, if self.selector_level() { meta } else { atom })
      }
      '$' if self.dialect == Scss && ident_end(line, at + 1) > at + 1 => {
        let end = ident_end(line, at + 1)
        let defined = self.statement_level() &&
          line.get(skip_spaces(line, end)) == Some(':')
        self.emit(end, if defined { declaration } else { variable })
        takes_value = defined
      }
      '@' => {
        let start = if next == '@' { at + 2 } else { at + 1 }
        let end = ident_end(line, start)
        if end == start {
          self.emit(at + 1, operator)
          continue
        }
        let word = line[at + 1:end]
        let after = line.get(skip_spaces(line, end))
        if self.dialect == Less && !self.statement_level() {
          self.emit(end, variable)
        } else if self.dialect == Less && after == Some(':') {
          self.emit(end, declaration)
          takes_value = true
        } else if self.dialect == Less && line.get(end) == Some('(') {
          self.emit(end, function)
        } else {
          self.emit(end, keyword)
          if self.statement_level() {
            self.push(Prelude)
          }
          defines = word is ("mixin" | "function") ||
            word.has_suffix("keyframes")
        }
      }
      '%' if self.dialect == Scss && ident_end(line, at + 1) > at + 1 =>
        self.emit(ident_end(line, at + 1), meta)
      '!' if next != '=' => {
        let from = skip_spaces(line, at + 1)
        let end = ident_end(line, from)
        self.emit(if end > from { end } else { at + 1 }, keyword)
      }
      '.' if is_digit(next) => self.emit(number_end(line, at), number)
      '.' if ident_end(line, at + 1) > at + 1 && self.selector_level() =>
        self.emit(ident_end(line, at + 1), meta)
      '&' => self.emit(at + 1, atom)
      '*' if self.selector_level() => self.emit(at + 1, tag)
      '0'..<='9' => self.emit(number_end(line, at), number)
      '-' | '+' if number_end(line, at) > at =>
        self.emit(number_end(line, at), number)
      _ if ident_end(line, at) > at => {
        takes_value = self.word(ident_end(line, at), defines)
        defines = false
      }
      '~' if next == '"' || next == '\'' => self.emit(at + 1, operator)
      '>' | '+' | '~' | '*' | '/' | '=' | '<' | '|' | '^' | '$' | '-' | '%' => {
        let mut end = at + 1
        while end < n && line[end] is ('=' | '>' | '<') {
          end += 1
        }
        self.emit(end, operator)
      }
      '.' => self.emit(at + 1, punctuation)
      _ => self.pos += 1
    }
  }
  self.finish(comment=false, string=0)
}

///|
/// Emit the name ending at `end`. Returns whether it is a property, whose
/// `:` opens a value.
fn Lexer::word(self : Lexer, end : Int32, defines : Bool) -> Bool {
  let line = self.line
  let n = line.length()
  let at = self.pos
  let word = line[at:end]
  // A call, possibly through a module: `rgba(`, `math.div(`.
  let mut call = end
  while call < n && line[call] == '.' && ident_end(line, call + 1) > call + 1 {
    call = ident_end(line, call + 1)
  }
  if line.get(call) == Some('(') {
    self.emit_name(
      call,
      if defines {
        function.add(Declaration)
      } else {
        function
      },
    )
    if word.to_lower() is ("url" | "url-prefix" | "domain" | "regexp") {
      self.url()
    }
    return false
  }
  let after = skip_spaces(line, end)
  let colon = line.get(after) == Some(':') && line.get(after + 1) != Some(':')
  match self.top() {
    Some(Attr) => self.emit(end, attribute)
    Some(Block) if colon &&
      !self.opens_rule(end, line.get(after + 1) is (None | Some(' ' | '\t'))) => {
      self.emit_name(
        end,
        if word.has_prefix("--") {
          declaration
        } else {
          property
        },
      )
      return true
    }
    None | Some(Block) | Some(Parens(selector=true)) =>
      if at > 0 && line[at - 1] == ':' {
        self.emit_name(end, pseudo)
      } else if self.dialect == Less && word == "when" {
        self.emit(end, keyword)
      } else {
        self.emit(end, tag)
      }
    Some(top) =>
      if defines {
        self.emit(end, declaration)
      } else if colon && top is (Parens(_) | Prelude) {
        self.emit_name(end, property)
      } else if word is ("and" | "or" | "not" | "only") ||
        (
          self.dialect == Scss &&
          top is Prelude &&
          word is ("in" | "from" | "through" | "to" | "if")
        ) {
        self.emit(end, keyword)
      } else if word.has_prefix("--") {
        self.emit(end, variable)
      } else {
        self.emit_name(end, atom)
      }
  }
  false
}

///|
/// The unquoted argument of `url(`, as a string.
fn Lexer::url(self : Lexer) -> Unit {
  let line = self.line
  let n = line.length()
  let open = self.pos
  let start = skip_spaces(line, open + 1)
  if line.get(start) is Some('"' | '\'' | ')') || start == n {
    return
  }
  self.emit(open + 1, punctuation)
  self.pos = start
  let mut close = start
  while close < n && line[close] != ')' {
    close += 1
  }
  self.emit(close, string)
  if close < n {
    self.emit(close + 1, punctuation)
  }
}
