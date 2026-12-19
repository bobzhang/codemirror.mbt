///|
priv struct Lexer {
  dialect : Dialect
  line : StringView
  sink : @syntax.TokenSink
  mut pos : Int32
  mut stack : @list.List[Frame]
  mut prev : Prev
  mut decl : Decl
  mut typing : Bool
  mut ended : Bool
}

///|
/// Tokenize `line` from offset `from` in `state`, writing tokens at their
/// offsets in `line`. Runs to the end of the line, or stops before a JSX
/// element's `<` where an expression may start (only when `jsx` is set), or
/// before the delimiter that ends an `expression` or a `hole`. At the end of
/// the line the returned state is the next line's.
pub fn run(
  dialect : Dialect,
  line : StringView,
  from : Int32,
  state : State,
  sink : @syntax.TokenSink,
  jsx~ : Bool = false,
) -> (State, Stop) {
  let lexer : Lexer = {
    dialect,
    line,
    sink,
    pos: from,
    stack: state.stack,
    prev: state.prev,
    decl: state.decl,
    typing: state.typing,
    ended: state.ended,
  }
  lexer.run(state, jsx)
}

///|
fn is_ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '$') || (c >= 0x80 && !is_space(c))
}

///|
fn is_ident_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$') ||
  (c >= 0x80 && !is_space(c))
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\u{a0}' | '\u{feff}')
}

///|
fn ident_end(line : StringView, from : Int32) -> Int32 {
  let n = line.length()
  guard from < n && is_ident_start(line[from]) else { return from }
  let mut i = from + 1
  while i < n && is_ident_char(line[i]) {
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
/// The first character after `from` that is not a space, if any.
fn next_char(line : StringView, from : Int32) -> UInt16? {
  line.get(skip_spaces(line, from))
}

///|
fn Lexer::top(self : Lexer) -> Frame? {
  match self.stack {
    More(frame, ..) => Some(frame)
    Empty => None
  }
}

///|
fn Lexer::push(self : Lexer, frame : Frame) -> Unit {
  self.stack = self.stack.prepend(frame)
}

///|
fn Lexer::pop(self : Lexer) -> Unit {
  if self.stack is More(_, tail~) {
    self.stack = tail
  }
}

///|
fn Lexer::replace(self : Lexer, frame : Frame) -> Unit {
  self.pop()
  self.push(frame)
}

///|
fn Lexer::depth(self : Lexer) -> Int32 {
  self.stack.length()
}

///|
fn Lexer::emit(self : Lexer, end : Int32, tag : @syntax.Tag) -> Unit {
  self.sink.push(self.pos, end, tag)
  self.pos = end
}

///|
fn Lexer::typescript(self : Lexer) -> Bool {
  self.dialect == TypeScript
}

///|
fn Lexer::json(self : Lexer) -> Bool {
  self.dialect is (Json | JsonLd)
}

///|
/// Whether an expression may start here: a `/` is a regular expression and
/// a `<` may open a JSX element.
fn Lexer::expression_allowed(self : Lexer) -> Bool {
  self.prev is (Start | Expr | Arrow)
}

///|
/// Names here are being bound: a pattern, parameters, or a declaration
/// outside its initializer.
fn Lexer::binding(self : Lexer) -> Bool {
  match self.top() {
    Some(Pattern(init=false)) | Some(Params(init=false, ..)) => true
    _ =>
      match self.decl {
        Binding(d) => d == self.depth()
        Import => true
        _ => false
      }
  }
}

///|
fn Lexer::state(self : Lexer, comment : Comment, string : UInt16) -> State {
  {
    comment,
    string,
    stack: self.stack,
    prev: self.prev,
    decl: self.decl,
    typing: self.typing,
    ended: self.ended,
  }
}

///|
/// The state for the next line. A statement that ends the line with an
/// operand may have ended: the next line's first token decides.
fn Lexer::line_end(self : Lexer) -> State {
  if self.prev is (Operand | Close) {
    self.ended = true
  }
  self.state(NoComment, 0)
}

///|
/// Whether a line that starts with `c` continues the statement of the line
/// before: an operator, a closing bracket or a word such as `extends`.
fn continues(line : StringView, at : Int32) -> Bool {
  match line[at] {
    '|'
    | '&'
    | '{'
    | '.'
    | ','
    | '='
    | '?'
    | ':'
    | '+'
    | '-'
    | '*'
    | '%'
    | '<'
    | '>'
    | '^'
    | ')'
    | ']'
    | '}' => true
    '/' => true
    _ => {
      let word = line[at:ident_end(line, at)]
      word
      is ("extends"
      | "implements"
      | "as"
      | "satisfies"
      | "instanceof"
      | "in"
      | "of"
      | "is")
    }
  }
}

///|
/// The statement ended at the end of the line before: end its declaration
/// and type.
fn Lexer::end_statement(self : Lexer) -> Unit {
  match self.top() {
    None | Some(Block) => {
      self.decl = NoDecl
      self.typing = false
    }
    Some(ClassBody) => {
      self.typing = false
      self.prev = Start
    }
    Some(TypeLit(_)) => {
      self.typing = false
      self.prev = Key
    }
    _ => ()
  }
}

///|
/// A block comment from `self.pos`, whose opening is already consumed when
/// `from` is past it. Returns whether it is left open.
fn Lexer::block_comment(self : Lexer, from : Int32, tag : @syntax.Tag) -> Bool {
  let line = self.line
  let n = line.length()
  let mut i = from
  while i + 1 < n {
    if line[i] == '*' && line[i + 1] == '/' {
      self.emit(i + 2, tag)
      return false
    }
    i += 1
  }
  self.emit(n, tag)
  true
}

///|
/// The body of a string after its opening quote, with escapes. Returns
/// whether a backslash at the end of the line continues it.
fn Lexer::string_body(self : Lexer, quote : UInt16, tag : @syntax.Tag) -> Bool {
  let line = self.line
  let n = line.length()
  while self.pos < n {
    let i = self.pos
    let c = line[i]
    if c == '\\' {
      if i + 1 == n {
        self.emit(n, escape)
        return true
      }
      self.emit(escape_end(line, i), escape)
      continue
    }
    if c == quote {
      self.emit(i + 1, tag)
      return false
    }
    let mut j = i + 1
    while j < n && line[j] != quote && line[j] != '\\' {
      j += 1
    }
    self.emit(j, tag)
  }
  false
}

///|
/// The end of the escape sequence at `from`, a backslash.
fn escape_end(line : StringView, from : Int32) -> Int32 {
  let n = line.length()
  let hex = (end : Int32) => {
    let mut i = from + 2
    while i < n && i < end && line[i] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
      i += 1
    }
    if i == end {
      end
    } else {
      from + 2
    }
  }
  match line.get(from + 1) {
    Some('x') => hex(from + 4)
    Some('u') if line.get(from + 2) == Some('{') => {
      let mut i = from + 3
      while i < n && line[i] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
        i += 1
      }
      if i > from + 3 && i < n && line[i] == '}' {
        i + 1
      } else {
        from + 2
      }
    }
    Some('u') => hex(from + 6)
    Some(c) if c >= 0xD800 && c < 0xDC00 =>
      if line.get(from + 2) is Some(d) && d >= 0xDC00 && d < 0xE000 {
        from + 3
      } else {
        from + 2
      }
    Some(_) => from + 2
    None => from + 1
  }
}

///|
/// The text of a template string, up to its end, a `${` or the line end.
fn Lexer::template(self : Lexer) -> Unit {
  let line = self.line
  let n = line.length()
  while self.pos < n {
    let i = self.pos
    match line[i] {
      '`' => {
        self.emit(i + 1, string)
        self.pop()
        self.prev = Operand
        return
      }
      '$' if line.get(i + 1) == Some('{') => {
        self.emit(i + 2, punctuation)
        self.push(Interp)
        self.prev = Expr
        return
      }
      '\\' => self.emit(escape_end(line, i), escape)
      _ => {
        let mut j = i + 1
        while j < n &&
              !(line[j] is ('`' | '\\')) &&
              !(line[j] == '$' && line.get(j + 1) == Some('{')) {
          j += 1
        }
        self.emit(j, string)
      }
    }
  }
}

///|
/// The end of a regular expression literal at `from`, or `None` when it
/// does not end on this line.
fn regexp_end(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut i = from + 1
  let mut class = false
  while i < n {
    match line[i] {
      '\\' => i += 2
      '[' => {
        class = true
        i += 1
      }
      ']' => {
        class = false
        i += 1
      }
      '/' if !class => {
        i += 1
        while i < n && is_ident_char(line[i]) {
          i += 1
        }
        return Some(i)
      }
      _ => i += 1
    }
  }
  None
}

///|
fn number_end(line : StringView, from : Int32) -> Int32 {
  lexmatch line[from:] {
    (
      re"^(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9][0-9_]*)?)n?" as s,
      after=_,
    ) => from + s.length()
    _ => from + 1
  }
}

///|
/// Whether the `(` at `from` opens an arrow function's parameters: its
/// `)` is on this line and is followed by `=>`, after a return type when
/// `typed`. The return type ends at a bracket it did not open.
fn arrow_follows(line : StringView, from : Int32, typed : Bool) -> Bool {
  let n = line.length()
  let mut depth = 0
  let mut i = from
  while i < n {
    match line[i] {
      '(' | '[' | '{' => depth += 1
      ')' | ']' | '}' => {
        depth -= 1
        if depth == 0 {
          break
        }
      }
      '"' | '\'' | '`' => {
        let q = line[i]
        i += 1
        while i < n && line[i] != q {
          i += if line[i] == '\\' { 2 } else { 1 }
        }
      }
      _ => ()
    }
    i += 1
  }
  guard i < n else { return false }
  let mut j = skip_spaces(line, i + 1)
  if typed && line.get(j) == Some(':') {
    // A return type: skip to the arrow, if nothing ends the statement.
    let mut depth = 0
    while j + 1 < n && !(depth == 0 && line[j] == '=' && line[j + 1] == '>') {
      match line[j] {
        '(' | '[' | '{' => depth += 1
        ')' | ']' | '}' => {
          if depth == 0 {
            return false
          }
          depth -= 1
        }
        ';' => return false
        '=' if line[j + 1] == '>' => j += 1
        '=' => return false
        _ => ()
      }
      j += 1
    }
  }
  j + 1 < n && line[j] == '=' && line[j + 1] == '>'
}

///|
/// The end of the type arguments at `from`, a `<`: just past their `>`,
/// or the end of the line when they run on, or `None` when what follows
/// cannot be a type.
fn type_arguments_end(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut depth = 0
  let mut parens = 0
  let mut i = from
  while i < n {
    match line[i] {
      '<' => depth += 1
      '>' => {
        depth -= 1
        if depth == 0 {
          return Some(i + 1)
        }
      }
      '=' if line.get(i + 1) == Some('>') => i += 1
      '(' => parens += 1
      ')' => {
        parens -= 1
        if parens < 0 {
          return None
        }
      }
      '"' | '\'' => {
        let q = line[i]
        i += 1
        while i < n && line[i] != q {
          i += if line[i] == '\\' { 2 } else { 1 }
        }
      }
      'a'..<='z'
      | 'A'..<='Z'
      | '0'..<='9'
      | '_'
      | '$'
      | ' '
      | '\t'
      | ','
      | '.'
      | '['
      | ']'
      | '|'
      | '&'
      | '{'
      | '}'
      | ':'
      | ';'
      | '?'
      | '='
      | '-' => ()
      _ => return None
    }
    i += 1
  }
  Some(n)
}

///|
/// Whether the `<` at `from` opens type arguments of a call: they close on
/// this line and `(` follows.
fn type_arguments_follow(line : StringView, from : Int32) -> Bool {
  match type_arguments_end(line, from) {
    Some(end) => end < line.length() && line[end - 1] == '>' && line[end] == '('
    None => false
  }
}

///|
/// Whether the `<` at `from` opens a generic arrow function's type
/// parameters. In JSX, where `<T>` would be an element, they need a `,` or
/// an `extends`.
fn type_parameters_follow(line : StringView, from : Int32, jsx : Bool) -> Bool {
  guard type_arguments_follow(line, from) else { return false }
  guard jsx else { return true }
  let mut i = from
  while i < line.length() && line[i] != '>' {
    i += 1
  }
  let inside = line[from:i]
  inside.contains_char(',') || inside.contains("extends")
}

///|
fn Lexer::run(self : Lexer, state : State, jsx : Bool) -> (State, Stop) {
  let line = self.line
  let n = line.length()
  match state.comment {
    NoComment => ()
    Plain | Doc => {
      let tag = if state.comment is Doc { doc_comment } else { comment }
      if self.block_comment(self.pos, tag) {
        return (self.state(state.comment, 0), End)
      }
    }
  }
  if state.string != 0 && self.string_body(state.string, string) {
    return (self.state(NoComment, state.string), End)
  }
  while self.pos < n {
    if self.top() is Some(Template) {
      self.template()
      continue
    }
    let at = self.pos
    let c = line[at]
    let next = line.get(at + 1).unwrap_or(0)
    if is_space(c) {
      self.pos += 1
      continue
    }
    if self.ended && !(c == '/' && next is ('/' | '*')) {
      self.ended = false
      if !continues(line, at) {
        self.end_statement()
      }
    }
    match c {
      '/' if next == '/' => self.emit(n, comment)
      '/' if next == '*' => {
        let doc = line.get(at + 2) == Some('*') && line.get(at + 3) != Some('/')
        let kind = if doc { Doc } else { Plain }
        if self.block_comment(at + 2, if doc { doc_comment } else { comment }) {
          return (self.state(kind, 0), End)
        }
      }
      '#' if at == 0 && next == '!' => self.emit(n, comment)
      '/' if self.expression_allowed() && regexp_end(line, at) is Some(end) => {
        self.emit(end, regexp)
        self.prev = Operand
      }
      '`' => {
        self.emit(at + 1, string)
        self.push(Template)
      }
      '"' | '\'' => {
        self.pos += 1
        if self.quoted(at, c) {
          return (self.state(NoComment, c), End)
        }
      }
      '0'..<='9' => {
        self.emit(number_end(line, at), number)
        self.prev = Operand
      }
      '.' if next is ('0'..<='9') => {
        self.emit(number_end(line, at), number)
        self.prev = Operand
      }
      '.' if next == '.' && line.get(at + 2) == Some('.') => {
        self.emit(at + 3, operator)
        self.prev = Expr
      }
      '.' => {
        self.emit(at + 1, punctuation)
        self.prev = Dot
      }
      '?' if next == '.' && !(line.get(at + 2) is Some('0'..<='9')) => {
        self.emit(at + 2, punctuation)
        self.prev = Dot
      }
      '#' if ident_end(line, at + 1) > at + 1 => {
        let end = ident_end(line, at + 1)
        let call = line.get(end) == Some('(')
        self.emit(end, if call { function } else { property })
        self.prev = if self.top() is Some(ClassBody) && call {
          Signature
        } else {
          Operand
        }
      }
      '@' if ident_end(line, at + 1) > at + 1 => {
        let mut end = ident_end(line, at + 1)
        while line.get(end) == Some('.') && ident_end(line, end + 1) > end + 1 {
          end = ident_end(line, end + 1)
        }
        self.emit(end, meta)
      }
      '{' => self.open_brace()
      '}' => {
        // Recover from brackets left open inside the braces.
        while self.top() is Some(Angle(_) | Paren(_) | Params(..) | Bracket(_)) {
          self.pop()
        }
        if self.top() is Some(Hole(Brace, _)) {
          return (self.state(NoComment, 0), Hole(at))
        }
        self.close_brace()
      }
      '(' => self.open_paren()
      ')' => {
        self.pop_angles()
        if self.top() is Some(Hole(Paren, _)) {
          return (self.state(NoComment, 0), Hole(at))
        }
        match self.top() {
          Some(Params(typed~, ..)) => {
            self.pop()
            self.prev = if typed { CloseTypeParams } else { CloseParams }
          }
          Some(Paren(typed~)) => {
            self.pop()
            self.prev = if typed { Operand } else { Close }
            self.typing = typed
            self.emit(at + 1, punctuation)
            continue
          }
          _ => self.prev = Close
        }
        self.typing = false
        self.emit(at + 1, punctuation)
      }
      '[' => {
        if self.binding() && self.prev is (Expr | Key) && !self.typing {
          self.push(Pattern(init=false))
          self.prev = Key
        } else {
          self.push(Bracket(typed=self.typing))
          self.prev = Expr
        }
        self.emit(at + 1, punctuation)
      }
      ']' => {
        self.pop_angles()
        if self.top() is Some(Bracket(_) | Pattern(_)) {
          self.pop()
        }
        self.after_pattern()
        self.prev = Operand
        self.emit(at + 1, punctuation)
      }
      ';' => {
        self.pop_angles()
        match self.top() {
          Some(ClassBody) => self.prev = Start
          Some(TypeLit(_)) => self.prev = Key
          _ => {
            self.prev = Start
            self.decl = NoDecl
          }
        }
        self.typing = false
        self.emit(at + 1, punctuation)
      }
      ',' => {
        self.comma()
        self.emit(at + 1, punctuation)
      }
      ':' => {
        match self.top() {
          Some(Hole(Colon, 0)) => return (self.state(NoComment, 0), Hole(at))
          Some(Hole(Colon, ternaries)) =>
            self.replace(Hole(Colon, ternaries - 1))
          _ => ()
        }
        self.colon()
        self.emit(at + 1, punctuation)
      }
      '<' => {
        if self.typescript() &&
          self.expression_allowed() &&
          type_parameters_follow(line, at, jsx) {
          // A generic arrow function: `<T,>(x: T) => x`.
          self.push(Angle(signature=true))
          self.typing = true
          self.prev = Expr
          self.emit(at + 1, operator)
          continue
        }
        if jsx &&
          self.expression_allowed() &&
          (is_ident_start(next) || next == '>') {
          return (self.state(NoComment, 0), Element(at))
        }
        if self.typescript() &&
          (
            (self.typing && type_arguments_end(line, at) is Some(_)) ||
            self.prev is Signature ||
            self.decl is (ClassHead | InterfaceHead | TypeAlias) ||
            (self.prev is Operand && type_arguments_follow(line, at))
          ) {
          self.push(Angle(signature=self.prev is Signature))
          self.typing = true
          self.prev = Expr
          self.emit(at + 1, operator)
        } else {
          self.operator(at)
        }
      }
      '>' if self.top() is Some(Angle(signature~)) => {
        self.pop()
        if signature {
          self.prev = Signature
          self.typing = false
        } else {
          self.prev = Operand
          self.typing = true
        }
        self.emit(at + 1, operator)
      }
      '=' if next == '>' => {
        if self.prev is CloseTypeParams {
          self.typing = true
          self.prev = Expr
        } else {
          self.typing = false
          self.prev = Arrow
        }
        self.emit(at + 2, operator)
      }
      '=' if next != '=' => {
        self.assign()
        self.emit(at + 1, operator)
      }
      '?' if next == ':' &&
        self.typescript() &&
        self.top() is Some(ClassBody | TypeLit(_) | Params(..)) =>
        self.emit(at + 1, operator)
      '!' if next == ':' && self.typescript() && self.top() is Some(ClassBody) =>
        self.emit(at + 1, operator)
      '+'
      | '-'
      | '*'
      | '/'
      | '%'
      | '='
      | '!'
      | '>'
      | '&'
      | '|'
      | '^'
      | '~'
      | '?' => self.operator(at)
      _ if is_ident_start(c) => self.word(ident_end(line, at))
      _ => self.pos += 1
    }
  }
  (self.line_end(), End)
}

///|
/// A quoted string whose quote is at `at`; JSON keys are properties.
/// Returns whether a backslash continues it on the next line.
fn Lexer::quoted(self : Lexer, at : Int32, quote : UInt16) -> Bool {
  let line = self.line
  if self.json() {
    // A key: the whole string, quotes included.
    let mut i = at + 1
    while i < line.length() && line[i] != quote {
      i += if line[i] == '\\' { 2 } else { 1 }
    }
    if i < line.length() && next_char(line, i + 1) == Some(':') {
      let tag = if self.dialect == JsonLd && line.get(at + 1) == Some('@') {
        meta
      } else {
        property
      }
      self.pos = at
      self.emit(i + 1, tag)
      self.prev = Operand
      return false
    }
    if self.dialect == JsonLd &&
      line.get(at + 1) == Some('@') &&
      i < line.length() {
      self.pos = at
      self.emit(i + 1, meta)
      self.prev = Operand
      return false
    }
  }
  self.sink.push(at, at + 1, string)
  let open = self.string_body(quote, string)
  self.prev = Operand
  open
}

///|
/// The end of the operator at `at`, the longest of JavaScript's.
fn operator_end(line : StringView, at : Int32) -> Int32 {
  lexmatch line[at:] with longest {
    (
      re"^(?:>>>=|\.\.\.|===|!==|\*\*=|<<=|>>=|>>>|&&=|\|\|=|\?\?=|==|!=|<=|>=|&&|\|\||\?\?|\+\+|--|\+=|-=|\*=|/=|%=|&=|\|=|\^=|\*\*|<<|>>|=>|.)" as s,
      after=_,
    ) => at + s.length()
    _ => at + 1
  }
}

///|
/// The operator at `at`.
fn Lexer::operator(self : Lexer, at : Int32) -> Unit {
  let end = operator_end(self.line, at)
  let op = self.line[at:end]
  self.emit(end, operator)
  if op == "?" {
    if self.top() is Some(Hole(Colon, ternaries)) {
      self.replace(Hole(Colon, ternaries + 1))
    }
    if self.decl is Case(depth, ternaries) && depth == self.depth() {
      self.decl = Case(depth, ternaries + 1)
    }
  }
  if op is ("++" | "--") && self.prev is (Operand | Close) {
    return
  }
  if op is ("|" | "&") && self.typing {
    self.prev = Expr
    return
  }
  self.typing = false
  self.prev = Expr
}

///|
/// Drop type argument brackets left open, as by a `<` that was a
/// comparison after all.
fn Lexer::pop_angles(self : Lexer) -> Unit {
  // A function or class expression left without its body goes too.
  while self.top() is Some(Angle(_) | Expression) {
    self.pop()
  }
}

///|
/// Whether a `:` after arrow parameters may start a return type: in
/// TypeScript, unless the `:` would end an embedded expression.
fn Lexer::return_type(self : Lexer) -> Bool {
  self.typescript() && !(self.top() is Some(Hole(Colon, _)))
}

///|
fn Lexer::assign(self : Lexer) -> Unit {
  match self.top() {
    Some(Pattern(init=false)) => self.replace(Pattern(init=true))
    Some(Params(init=false, typed~)) => {
      self.replace(Params(init=true, typed~))
      self.typing = false
    }
    Some(Angle(_)) => {
      self.prev = Expr
      return
    }
    _ =>
      match self.decl {
        TypeAlias => {
          self.decl = NoDecl
          self.typing = true
          self.prev = Expr
          return
        }
        Bound(d) if d == self.depth() => self.decl = Init(d)
        _ => ()
      }
  }
  self.typing = false
  self.prev = Expr
}

///|
fn Lexer::comma(self : Lexer) -> Unit {
  match self.top() {
    Some(Pattern(_)) => {
      self.replace(Pattern(init=false))
      self.prev = Key
    }
    Some(Params(typed~, ..)) => {
      self.replace(Params(init=false, typed~))
      self.typing = false
      self.prev = Expr
    }
    Some(Object | TypeLit(_) | EnumBody) => {
      self.typing = false
      self.prev = Key
    }
    Some(Angle(_)) => self.prev = Expr
    Some(Bracket(typed=true) | Paren(typed=true)) if self.typing =>
      self.prev = Expr
    _ => {
      match self.decl {
        Bound(d) | Init(d) if d == self.depth() => self.decl = Binding(d)
        _ => ()
      }
      self.typing = false
      self.prev = Expr
    }
  }
}

///|
fn Lexer::colon(self : Lexer) -> Unit {
  match self.decl {
    Case(depth, 0) if depth == self.depth() => {
      // The end of a `case` label: a statement follows.
      self.decl = NoDecl
      self.typing = false
      self.prev = Start
      return
    }
    Case(depth, ternaries) if depth == self.depth() =>
      self.decl = Case(depth, ternaries - 1)
    _ => ()
  }
  if self.prev is Start {
    // After `default` or a label: a statement follows.
    self.typing = false
    return
  }
  let annotation = self.typescript() &&
    (
      self.prev is CloseParams ||
      (
        self.prev is Operand &&
        (
          self.top() is Some(ClassBody | TypeLit(_) | Params(init=false, ..)) ||
          (self.decl is Bound(d) && d == self.depth())
        )
      )
    )
  self.typing = annotation
  self.prev = Expr
}

///|
/// After a pattern closes: the declaration it belongs to has bound its
/// names.
fn Lexer::after_pattern(self : Lexer) -> Unit {
  if self.decl is Binding(d) && d == self.depth() {
    self.decl = Bound(d)
  }
}

///|
fn Lexer::open_brace(self : Lexer) -> Unit {
  let at = self.pos
  if self.typing && self.prev is (Operand | Close) {
    // A type is complete: this is a body.
    self.typing = false
    self.prev = Close
  }
  if self.typing {
    self.push(TypeLit(body=false))
    self.typing = false
    self.prev = Key
  } else {
    match self.decl {
      ClassName | ClassHead => {
        self.push(ClassBody)
        self.decl = NoDecl
        self.prev = Start
      }
      InterfaceName | InterfaceHead => {
        self.push(TypeLit(body=true))
        self.decl = NoDecl
        self.prev = Key
      }
      Export => {
        self.push(Object)
        self.prev = Key
      }
      EnumName | EnumHead => {
        self.push(EnumBody)
        self.decl = NoDecl
        self.prev = Key
      }
      _ =>
        if self.binding() && self.prev is (Expr | Key) {
          self.push(Pattern(init=false))
          self.prev = Key
        } else if self.prev is (Expr | Key) || self.json() {
          self.push(Object)
          self.prev = Key
        } else {
          self.push(Block)
          self.decl = NoDecl
          self.prev = Start
        }
    }
  }
  self.emit(at + 1, punctuation)
}

///|
fn Lexer::close_brace(self : Lexer) -> Unit {
  let at = self.pos
  if self.top() is Some(Interp) {
    self.pop()
    self.typing = false
    self.emit(at + 1, punctuation)
    return
  }
  while self.top() is Some(frame) {
    if frame is (Interp | Hole(_, _) | Template) {
      break
    }
    self.pop()
    match frame {
      Block | ClassBody | EnumBody => {
        self.prev = Start
        self.typing = false
        if frame is (Block | ClassBody) && self.top() is Some(Expression) {
          // The body of a function or class expression.
          self.pop()
          self.prev = Operand
        }
        break
      }
      Object => {
        self.prev = Operand
        self.typing = false
        break
      }
      TypeLit(body~) => {
        self.prev = if body { Start } else { Operand }
        self.typing = !body
        break
      }
      Pattern(_) => {
        self.after_pattern()
        self.prev = Operand
        break
      }
      _ => ()
    }
  }
  self.emit(at + 1, punctuation)
}

///|
fn Lexer::open_paren(self : Lexer) -> Unit {
  let at = self.pos
  if self.prev is Signature {
    if self.decl is FunctionName {
      self.decl = NoDecl
    }
    self.push(Params(init=false, typed=false))
  } else if self.typing && self.prev is Expr {
    if arrow_follows(self.line, at, self.return_type()) {
      self.push(Params(init=false, typed=true))
      self.typing = false
    } else {
      // A parenthesized type.
      self.push(Paren(typed=true))
    }
    self.prev = Expr
    self.emit(at + 1, punctuation)
    return
  } else if self.expression_allowed() &&
    arrow_follows(self.line, at, self.return_type()) {
    self.push(Params(init=false, typed=false))
  } else {
    self.push(Paren(typed=false))
  }
  self.typing = false
  self.prev = Expr
  self.emit(at + 1, punctuation)
}
