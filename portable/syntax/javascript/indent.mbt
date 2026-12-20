// CodeMirror 5's JavaScript indentation (javascript.js), ported line for
// line.
//
// Upstream's `indent` reads its parser's state: the stack of lexical
// contexts (`pushlex` and `poplex`) and the stack of pending combinators
// (`cc`), which its recursive-descent parser drives token by token. The
// native lexer keeps neither, and its grammar is its own, so the indenter
// runs upstream's: each line is cut into upstream's tokens by upstream's
// tokenizer, and each token goes through upstream's combinators. The
// indentation state is that parser's state between lines. Scope tracking,
// which only styles variables, is left out.

///|
/// Upstream's token types (its `type`), plus `Incdec` and `Sof`, which only
/// its `lastType` takes, and `Gt`, which no token has.
#derive(Eq, Hash)
priv enum Ty {
  KeywordA
  KeywordB
  KeywordC
  KeywordD
  If
  Var
  New
  Debugger
  Function
  Catch
  For
  Switch
  Case
  Default
  Operator
  Atom
  This
  Class
  Export
  Import
  Async
  Variable
  Str
  Number
  Spread
  Meta
  Regexp
  Comment
  Quasi
  Arrow
  JsonldKeyword
  LBracket
  RBracket
  LBrace
  RBrace
  LParen
  RParen
  Comma
  Semi
  Colon
  Dot
  Incdec
  Sof
  /// `">"` as a type, which `expect(">")` waits for: no token has it.
  Gt
}

///|
/// The closing bracket a list or a lexical context ends with.
#derive(Eq, Hash)
priv enum End {
  Paren
  Bracket
  Brace
  Angle
}

///|
fn End::text(self : End) -> String {
  match self {
    Paren => ")"
    Bracket => "]"
    Brace => "}"
    Angle => ">"
  }
}

///|
/// The type a token must have to be this closer: `>` is an operator.
fn End::ty(self : End) -> Ty {
  match self {
    Paren => RParen
    Bracket => RBracket
    Brace => RBrace
    Angle => Gt
  }
}

///|
/// A lexical context's type.
#derive(Eq, Hash)
priv enum LexKind {
  /// The outermost context.
  Block
  /// `var`, `let` or `const` declarations.
  Vardef
  /// A statement with a body: `if`, `while`, `for`, a class header.
  Form
  /// Any other statement.
  Stat
  /// An open bracket.
  Close(End)
}

///|
/// A lexical context's `align`, which upstream sets once: true when a
/// token follows the opener on its line, false when the line ends first.
#derive(Eq, Hash)
priv enum Align {
  Unset
  Aligned
  Unaligned
}

///|
/// The `info` of a lexical context, where `indent` reads it.
#derive(Eq, Hash)
priv enum Info {
  NoInfo
  /// The declaring keyword's length: continuation lines line up after it.
  VarInfo(Int32)
  Interface
  Else
  SwitchInfo
}

///|
/// One of upstream's lexical contexts (`JSLexical`).
#derive(Eq, Hash)
priv struct Lex {
  indented : Int32
  column : Int32
  kind : LexKind
  align : Align
  info : Info
}

///|
/// Upstream's combinators, the entries of its `cc` stack. Those that
/// upstream builds as closures carry their arguments.
#derive(Eq, Hash)
priv enum Comb {
  Statement
  Expression
  ExpressionNoComma
  ParenExpr
  MaybeExpression
  MaybeOperatorComma
  MaybeOperatorNoComma
  QuasiPart
  ContinueQuasi
  ArrowBody
  ArrowBodyNoComma
  MaybeTarget(Bool)
  Target
  TargetNoComma
  MaybeLabel
  Property
  ObjProp
  GetterSetter
  AfterProp
  /// `commasep(what, end)`.
  Commasep(Comb, End)
  /// Its `proceed`.
  Proceed(Comb, End)
  /// The function `proceed` continues with after a comma.
  CommasepNext(Comb, End)
  Block
  MaybeType
  MaybeTypeOrIn
  MaybeRetType
  IsKw
  TypeExpr
  MaybeReturnType
  TypeProps
  TypeProp
  QuasiType
  ContinueQuasiType
  TypeArg
  AfterType
  MaybeTypeArgs
  TypeParam
  MaybeTypeDefault
  VarDef
  Pattern
  PropPattern
  EltPattern
  MaybeAssign
  VarDefCont
  MaybeElse
  ForSpec
  ForSpec1
  ForSpec2
  FunctionDef
  FunctionDecl
  TypeName
  FunArg
  ClassExpression
  ClassName
  ClassNameAfter
  ClassBody
  ClassField
  AfterExport
  ExportField
  AfterImport
  ImportSpec
  MaybeMoreImports
  MaybeAs
  MaybeFrom
  ArrayLiteral
  EnumDef
  EnumMember
  MaybeCatchBinding
  Expect(Ty)
  PushLex(LexKind, Info)
  PopLex
  PushContext
  PushBlockContext
  PopContext
}

///|
/// Whether upstream runs `comb` as soon as it is on top (its `.lex`).
fn Comb::is_lex(self : Comb) -> Bool {
  self is (PushLex(_, _) | PopLex | PushContext | PushBlockContext | PopContext)
}

///|
/// What upstream's `state.tokenize` is between lines.
#derive(Eq, Hash)
priv enum Tokenize {
  Base
  /// A string continued by a backslash, with its quote.
  InString(UInt16)
  InComment
  InQuasi
}

///|
/// The indentation state after a line: upstream's parser state.
#warnings("-unused_value")
#derive(Eq, Hash)
priv struct Parse {
  tokenize : Tokenize
  last_type : Ty
  cc : @list.List[Comb]
  /// The lexical contexts, innermost first; never empty.
  lexical : @list.List[Lex]
  /// Upstream's `state.indented`.
  indented : Int32
  /// Whether `fatArrowAt` is 0, the one value upstream keeps from one line
  /// to the next (it clears it only when it is truthy).
  arrow_at_start : Bool
}

///|
/// The parser settings, as upstream's `parserConfig` gives them.
priv struct Flavor {
  typescript : Bool
  json : Bool
  jsonld : Bool
}

///|
/// Upstream's parser running over one line.
priv struct Parser {
  flavor : Flavor
  line : StringView
  tab_size : Int32
  mut pos : Int32
  mut start : Int32
  mut tokenize : Tokenize
  mut last_type : Ty
  mut cc : @list.List[Comb]
  mut lexical : @list.List[Lex]
  mut indented : Int32
  mut arrow_at : Int32
  // The current token: its type, its `content` (empty where upstream's is
  // undefined), and whether its style is `keyword`.
  mut ty : Ty
  mut value : StringView
  mut keyword : Bool
  // A column already measured, to measure the next one from.
  mut column_offset : Int32
  mut column_value : Int32
}

///|
fn[S] indenter(flavor : Flavor) -> @syntax.Indenter[S, Parse] {
  @syntax.Indenter::new(
    initial=config => {
      tokenize: Base,
      last_type: Sof,
      cc: @list.List([]),
      lexical: @list.List::singleton({
        indented: config.base - config.unit,
        column: 0,
        kind: Block,
        align: Unaligned,
        info: NoInfo,
      }),
      indented: config.base,
      arrow_at_start: false,
    },
    advance=(state, _, facts, _, _) => advance(flavor, state, facts),
    suggest=(state, _, target, config) => suggest(state, target, config),
    electric=@syntax.Electric::new(words=["default:", "{", "}"], patterns=[
      (case_label_source, case_label),
    ]),
  )
}

///|
/// Upstream's `electricInput` `case` label, `/^\s*case .*?:$/`, as a
/// JavaScript regular expression source.
let case_label_source : String = "^\\s*case .*?:$"

///|
/// The portable test of `case_label_source`.
fn case_label(before : StringView) -> Bool {
  // JavaScript's `\s`: the text before the cursor may hold line breaks.
  let mut i = 0
  while i < before.length() &&
        (is_space(before[i]) || before[i] is ('\n' | '\r')) {
    i += 1
  }
  let rest = before[i:]
  let n = rest.length()
  guard n >= 6 && rest[:5] == "case " && rest[n - 1] == ':' else {
    return false
  }
  for k in 5..<(n - 1) {
    if rest[k] is ('\n' | '\r' | '\u{2028}' | '\u{2029}') {
      return false
    }
  }
  true
}

///|
fn advance(flavor : Flavor, state : Parse, facts : @syntax.LineFacts) -> Parse {
  let line = facts.text
  // An empty line goes to `blankLine`, which upstream does not define.
  guard line.length() > 0 else { return state }
  let parser : Parser = {
    flavor,
    line,
    tab_size: facts.tab_size,
    pos: 0,
    start: 0,
    tokenize: state.tokenize,
    last_type: state.last_type,
    cc: state.cc,
    lexical: state.lexical,
    indented: state.indented,
    arrow_at: if state.arrow_at_start {
      0
    } else {
      -1
    },
    ty: state.last_type,
    value: "",
    keyword: false,
    column_offset: 0,
    column_value: 0,
  }
  parser.run(facts.indent)
  let arrow_at_start = parser.arrow_at == 0
  if parser.tokenize == state.tokenize &&
    parser.last_type == state.last_type &&
    physical_equal(parser.cc, state.cc) &&
    physical_equal(parser.lexical, state.lexical) &&
    parser.indented == state.indented &&
    arrow_at_start == state.arrow_at_start {
    return state
  }
  {
    tokenize: parser.tokenize,
    last_type: parser.last_type,
    cc: parser.cc,
    lexical: parser.lexical,
    indented: parser.indented,
    arrow_at_start,
  }
}

///|
/// Upstream's `token`, over the whole line.
fn Parser::run(self : Parser, indentation : Int32) -> Unit {
  let n = self.line.length()
  // At the start of the line.
  let top = self.top()
  if top.align is Unset {
    self.set_top({ ..top, align: Unaligned, })
  }
  self.indented = indentation
  self.find_fat_arrow()
  while self.pos < n {
    self.start = self.pos
    if !(self.tokenize is InComment) && self.eat_space() {
      continue
    }
    match self.tokenize {
      Base => self.token_base()
      InString(quote) => self.token_string(quote)
      InComment => self.token_comment()
      InQuasi => self.token_quasi()
    }
    if self.ty is Comment {
      continue
    }
    self.last_type = if self.ty is Operator &&
      (self.value == "++" || self.value == "--") {
      Incdec
    } else {
      self.ty
    }
    self.parse()
  }
}

///|
fn Parser::top(self : Parser) -> Lex {
  match self.lexical {
    More(lex, ..) => lex
    Empty => abort("no lexical context")
  }
}

///|
fn Parser::set_top(self : Parser, lex : Lex) -> Unit {
  if self.lexical is More(_, tail~) {
    self.lexical = tail.prepend(lex)
  }
}

///|
/// The visual column of `offset`, as `stream.column()` measures it.
fn Parser::column(self : Parser, offset : Int32) -> Int32 {
  if offset < self.column_offset {
    self.column_offset = 0
    self.column_value = 0
  }
  let mut column = self.column_value
  for i in self.column_offset..<offset {
    if self.line[i] == '\t' {
      column += self.tab_size - column % self.tab_size
    } else {
      column += 1
    }
  }
  self.column_offset = offset
  self.column_value = column
  column
}

// The tokenizer.

///|
/// JavaScript's `\w`.
fn is_word_ascii(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// Upstream's `wordRE`, `/[\w$\xa1-\uffff]/`.
fn is_word(c : UInt16) -> Bool {
  is_word_ascii(c) || c == '$' || c >= 0xa1
}

///|
/// Upstream's `isOperatorChar`.
fn is_operator_char(c : UInt16) -> Bool {
  c
  is ('+'
  | '-'
  | '*'
  | '&'
  | '%'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | '|'
  | '~'
  | '^'
  | '@')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
/// Whether the line at `pos` starts with `text`.
fn Parser::looking_at(self : Parser, pos : Int32, text : String) -> Bool {
  pos + text.length() <= self.line.length() &&
  self.line[pos:pos + text.length()] == text
}

///|
fn Parser::peek(self : Parser) -> UInt16? {
  self.line.get(self.pos)
}

///|
fn Parser::eat(self : Parser, c : UInt16) -> Bool {
  if self.peek() == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Parser::eat_text(self : Parser, text : String) -> Bool {
  if self.looking_at(self.pos, text) {
    self.pos += text.length()
    true
  } else {
    false
  }
}

///|
fn Parser::eat_while(self : Parser, pred : (UInt16) -> Bool) -> Bool {
  let from = self.pos
  while self.pos < self.line.length() && pred(self.line[self.pos]) {
    self.pos += 1
  }
  self.pos > from
}

///|
fn Parser::eat_space(self : Parser) -> Bool {
  self.eat_while(is_space)
}

///|
fn Parser::ret(self : Parser, ty : Ty) -> Unit {
  self.ty = ty
  self.value = ""
  self.keyword = false
}

///|
/// A token whose content is its text.
fn Parser::ret_text(self : Parser, ty : Ty) -> Unit {
  self.ty = ty
  self.value = self.line[self.start:self.pos]
  self.keyword = false
}

///|
/// The end of `[\d_]*` from `pos`.
fn Parser::digits(self : Parser, pos : Int32) -> Int32 {
  let mut i = pos
  while i < self.line.length() &&
        (is_digit(self.line[i]) || self.line[i] == '_') {
    i += 1
  }
  i
}

///|
/// The end of an optional `[eE][+\-]?[\d_]+` at `pos`.
fn Parser::exponent(self : Parser, pos : Int32) -> Int32 {
  guard self.line.get(pos) is Some('e' | 'E') else { return pos }
  let mut i = pos + 1
  if self.line.get(i) is Some('+' | '-') {
    i += 1
  }
  let end = self.digits(i)
  if end > i {
    end
  } else {
    pos
  }
}

///|
/// `/^\d[\d_]*(?:[eE][+\-]?[\d_]+)?/`, after a `.`.
fn Parser::match_fraction(self : Parser) -> Bool {
  guard self.peek() is Some(c) && is_digit(c) else { return false }
  self.pos = self.exponent(self.digits(self.pos + 1))
  true
}

///|
/// `/^(?:x[\dA-Fa-f_]+|o[0-7_]+|b[01_]+)n?/`, after a `0`.
fn Parser::match_radix(self : Parser) -> Bool {
  let digit : (UInt16) -> Bool = match self.peek() {
    Some('x') => c => is_digit(c) || c is ('a'..<='f' | 'A'..<='F' | '_')
    Some('o') => c => c is ('0'..<='7' | '_')
    Some('b') => c => c is ('0' | '1' | '_')
    _ => return false
  }
  let mut i = self.pos + 1
  while i < self.line.length() && digit(self.line[i]) {
    i += 1
  }
  guard i > self.pos + 1 else { return false }
  self.pos = i
  ignore(self.eat('n'))
  true
}

///|
/// `/^[\d_]*(?:n|(?:\.[\d_]*)?(?:[eE][+\-]?[\d_]+)?)?/`, after a digit.
fn Parser::match_decimal(self : Parser) -> Unit {
  self.pos = self.digits(self.pos)
  if self.eat('n') {
    return
  }
  if self.peek() == Some('.') {
    self.pos = self.digits(self.pos + 1)
  }
  self.pos = self.exponent(self.pos)
}

///|
/// Upstream's `expressionAllowed`, from its tokenizer, after a `/`.
fn Parser::expression_allowed(self : Parser) -> Bool {
  self.last_type
  is (Operator
  | Sof
  | KeywordB
  | KeywordC
  | KeywordD
  | Case
  | New
  | Export
  | Default
  | Spread
  | LBracket
  | LBrace
  | RBrace
  | LParen
  | Comma
  | Semi
  | Colon
  | Arrow) ||
  (self.last_type is Quasi && self.brace_before(self.pos - 1))
}

///|
/// `/\{\s*$/` on the line before `end`.
fn Parser::brace_before(self : Parser, end : Int32) -> Bool {
  let mut i = end - 1
  while i >= 0 && is_space(self.line[i]) {
    i -= 1
  }
  i >= 0 && self.line[i] == '{'
}

///|
/// Upstream's `readRegexp`.
fn Parser::read_regexp(self : Parser) -> Unit {
  let mut escaped = false
  let mut in_set = false
  while self.pos < self.line.length() {
    let next = self.line[self.pos]
    self.pos += 1
    if !escaped {
      if next == '/' && !in_set {
        return
      }
      if next == '[' {
        in_set = true
      } else if in_set && next == ']' {
        in_set = false
      }
    }
    escaped = !escaped && next == '\\'
  }
}

///|
/// `/^\b(([gimyus])(?![gimyus]*\2))+\b/`: a run of distinct flags that
/// ends the word.
fn Parser::regexp_flags(self : Parser) -> Unit {
  let n = self.line.length()
  let mut end = self.pos
  while end < n && self.line[end] is ('g' | 'i' | 'm' | 'y' | 'u' | 's') {
    end += 1
  }
  guard end > self.pos && (end == n || !is_word_ascii(self.line[end])) else {
    return
  }
  for i in self.pos..<end {
    for j in (i + 1)..<end {
      if self.line[i] == self.line[j] {
        return
      }
    }
  }
  self.pos = end
}

///|
/// Upstream's `tokenBase`.
fn Parser::token_base(self : Parser) -> Unit {
  let n = self.line.length()
  let ch = self.line[self.pos]
  self.pos += 1
  if ch is ('"' | '\'') {
    self.tokenize = InString(ch)
    self.token_string(ch)
  } else if ch == '.' && self.match_fraction() {
    self.ret(Number)
  } else if ch == '.' && self.eat_text("..") {
    self.ret(Spread)
  } else if ch is ('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.') {
    self.ret(
      match ch {
        '[' => LBracket
        ']' => RBracket
        '{' => LBrace
        '}' => RBrace
        '(' => LParen
        ')' => RParen
        ',' => Comma
        ';' => Semi
        ':' => Colon
        _ => Dot
      },
    )
  } else if ch == '=' && self.eat('>') {
    self.ret(Arrow)
  } else if ch == '0' && self.match_radix() {
    self.ret(Number)
  } else if is_digit(ch) {
    self.match_decimal()
    self.ret(Number)
  } else if ch == '/' {
    if self.eat('*') {
      self.tokenize = InComment
      self.token_comment()
    } else if self.eat('/') {
      self.pos = n
      self.ret(Comment)
    } else if self.expression_allowed() {
      self.read_regexp()
      self.regexp_flags()
      self.ret(Regexp)
    } else {
      ignore(self.eat('='))
      self.ret_text(Operator)
    }
  } else if ch == '`' {
    self.tokenize = InQuasi
    self.token_quasi()
  } else if ch == '#' && self.peek() == Some('!') {
    self.pos = n
    self.ret(Meta)
  } else if ch == '#' && self.eat_while(is_word) {
    self.ret(Variable)
  } else if self.html_comment(ch) {
    self.pos = n
    self.ret(Comment)
  } else if is_operator_char(ch) {
    let angle = self.top().kind is Close(Angle)
    if ch != '>' || !angle {
      if self.eat('=') {
        if ch is ('!' | '=') {
          ignore(self.eat('='))
        }
      } else if ch is ('<' | '>' | '*' | '+' | '-' | '|' | '&' | '?') {
        ignore(self.eat(ch))
        if ch == '>' {
          ignore(self.eat(ch))
        }
      }
    }
    if ch == '?' && self.eat('.') {
      self.ret(Dot)
    } else {
      self.ret_text(Operator)
    }
  } else if is_word(ch) {
    ignore(self.eat_while(is_word))
    let word = self.line[self.start:self.pos]
    self.ty = Variable
    self.value = word
    self.keyword = false
    if !(self.last_type is Dot) {
      if upstream_keyword(word) is Some((ty, keyword)) {
        self.ty = ty
        self.keyword = keyword
      } else if word == "async" && self.async_ahead() {
        self.ty = Async
        self.keyword = true
      }
    }
    // Any other character leaves upstream's `type` and `content` as the last
    // token set them, and its style undefined.
  } else {
    self.keyword = false
  }
}

///|
/// `<!--`, or `-->` with nothing but whitespace before it, after their
/// first character. As upstream's `stream.match("->")` does, the `->` of
/// `-->` is consumed even when something precedes it.
fn Parser::html_comment(self : Parser, ch : UInt16) -> Bool {
  if ch == '<' {
    return self.eat_text("!--")
  }
  guard ch == '-' && self.eat_text("->") else { return false }
  for i in 0..<self.start {
    if !is_space(self.line[i]) {
      return false
    }
  }
  true
}

///|
/// Upstream's keywords: the type and whether the style is `keyword` (the
/// atoms' is `atom`).
fn upstream_keyword(word : StringView) -> (Ty, Bool)? {
  let ty : Ty = match word {
    "if" => If
    "while" | "with" => KeywordA
    "else" | "do" | "try" | "finally" => KeywordB
    "return" | "break" | "continue" => KeywordD
    "new" => New
    "delete" | "void" | "throw" | "yield" | "extends" | "await" => KeywordC
    "debugger" => Debugger
    "var" | "const" | "let" => Var
    "function" => Function
    "catch" => Catch
    "for" => For
    "switch" => Switch
    "case" => Case
    "default" => Default
    "in" | "typeof" | "instanceof" => Operator
    "true" | "false" | "null" | "undefined" | "NaN" | "Infinity" =>
      return Some((Atom, false))
    "this" => This
    "class" => Class
    "super" => Atom
    "export" => Export
    "import" => Import
    _ => return None
  }
  Some((ty, true))
}

///|
/// `/^(\s|\/\*([^*]|\*(?!\/))*?\*\/)*[\[\(\w]/`, after `async`: whitespace
/// and closed block comments, then `[`, `(` or a word character.
fn Parser::async_ahead(self : Parser) -> Bool {
  let n = self.line.length()
  let mut i = self.pos
  while i < n {
    let c = self.line[i]
    if is_space(c) {
      i += 1
    } else if c == '/' && self.line.get(i + 1) == Some('*') {
      let mut j = i + 2
      while j + 1 < n && !(self.line[j] == '*' && self.line[j + 1] == '/') {
        j += 1
      }
      guard j + 1 < n else { return false }
      i = j + 2
    } else {
      return c is ('[' | '(') || is_word_ascii(c)
    }
  }
  false
}

///|
/// Upstream's `tokenString`.
fn Parser::token_string(self : Parser, quote : UInt16) -> Unit {
  if self.flavor.jsonld && self.peek() == Some('@') && self.jsonld_keyword() {
    self.tokenize = Base
    self.ret(JsonldKeyword)
    return
  }
  let mut escaped = false
  while self.pos < self.line.length() {
    let next = self.line[self.pos]
    self.pos += 1
    if next == quote && !escaped {
      break
    }
    escaped = !escaped && next == '\\'
  }
  if !escaped {
    self.tokenize = Base
  }
  self.ret(Str)
}

///|
/// `isJsonldKeyword`, consumed when it matches.
fn Parser::jsonld_keyword(self : Parser) -> Bool {
  for
    word in [
      "context", "id", "value", "language", "type", "container", "list", "set", "reverse",
      "index", "base", "vocab", "graph",
    ] {
    if self.looking_at(self.pos + 1, word) &&
      self.line.get(self.pos + 1 + word.length()) == Some('"') {
      self.pos += word.length() + 2
      return true
    }
  }
  false
}

///|
/// Upstream's `tokenComment`.
fn Parser::token_comment(self : Parser) -> Unit {
  let mut maybe_end = false
  while self.pos < self.line.length() {
    let ch = self.line[self.pos]
    self.pos += 1
    if ch == '/' && maybe_end {
      self.tokenize = Base
      break
    }
    maybe_end = ch == '*'
  }
  self.ret(Comment)
}

///|
/// Upstream's `tokenQuasi`.
fn Parser::token_quasi(self : Parser) -> Unit {
  let mut escaped = false
  while self.pos < self.line.length() {
    let next = self.line[self.pos]
    self.pos += 1
    if !escaped && (next == '`' || (next == '$' && self.eat('{'))) {
      self.tokenize = Base
      break
    }
    escaped = !escaped && next == '\\'
  }
  self.ret_text(Quasi)
}

///|
/// Upstream's `findFatArrow`: where the parameters of an arrow function
/// later on the line start, if they are simple enough to find.
fn Parser::find_fat_arrow(self : Parser) -> Unit {
  if self.arrow_at != 0 {
    self.arrow_at = -1
  }
  let line = self.line
  let n = line.length()
  let mut arrow = -1
  for i in self.start..<(n - 1) {
    if line[i] == '=' && line[i + 1] == '>' {
      arrow = i
      break
    }
  }
  if arrow < 0 {
    return
  }
  if self.flavor.typescript &&
    return_type_at(line[self.start:arrow]) is Some(index) {
    // Upstream takes the index in the slice for one in the line.
    arrow = index
  }
  let mut depth = 0
  let mut saw_something = false
  let mut pos = arrow - 1
  while pos >= 0 {
    let ch = line[pos]
    if ch is ('(' | '[' | '{') {
      if depth == 0 {
        pos += 1
        break
      }
      depth -= 1
      if depth == 0 {
        if ch == '(' {
          saw_something = true
        }
        break
      }
    } else if ch is (')' | ']' | '}') {
      depth += 1
    } else if is_word(ch) {
      saw_something = true
    } else if ch is ('"' | '\'' | '/' | '`') {
      while true {
        if pos == 0 {
          return
        }
        if line[pos - 1] == ch && (pos < 2 || line[pos - 2] != '\\') {
          pos -= 1
          break
        }
        pos -= 1
      }
    } else if saw_something && depth == 0 {
      pos += 1
      break
    }
    pos -= 1
  }
  if saw_something && depth == 0 {
    self.arrow_at = pos
  }
}

///|
/// Where `/:\s*(?:\w+(?:<[^>]*>|\[\])?|\{[^}]*\})\s*$/` matches `text`, a
/// TypeScript return type before an arrow.
fn return_type_at(text : StringView) -> Int32? {
  let n = text.length()
  let spaces_to_end = (from : Int32) => {
    for i in from..<n {
      if !is_space(text[i]) {
        return false
      }
    }
    true
  }
  let closing_at = (from : Int32, close : UInt16) => {
    for i in from..<n {
      if text[i] == close {
        return i
      }
    }
    -1
  }
  for colon in 0..<n {
    guard text[colon] == ':' else { continue }
    let mut j = colon + 1
    while j < n && is_space(text[j]) {
      j += 1
    }
    guard j < n else { continue }
    if is_word_ascii(text[j]) {
      let mut k = j
      while k < n && is_word_ascii(text[k]) {
        k += 1
      }
      if k < n && text[k] == '<' {
        let close = closing_at(k + 1, '>')
        if close >= 0 && spaces_to_end(close + 1) {
          return Some(colon)
        }
      }
      if k + 1 < n &&
        text[k] == '[' &&
        text[k + 1] == ']' &&
        spaces_to_end(k + 2) {
        return Some(colon)
      }
      if spaces_to_end(k) {
        return Some(colon)
      }
    } else if text[j] == '{' {
      let close = closing_at(j + 1, '}')
      if close >= 0 && spaces_to_end(close + 1) {
        return Some(colon)
      }
    }
  }
  None
}

// Lookaheads the combinators make, from the end of the current token.

///|
/// The position after the spaces at `pos`.
fn Parser::after_spaces(self : Parser, pos : Int32) -> Int32 {
  let mut i = pos
  while i < self.line.length() && is_space(self.line[i]) {
    i += 1
  }
  i
}

///|
/// `/^\s*$/`.
fn Parser::rest_blank(self : Parser) -> Bool {
  self.after_spaces(self.pos) == self.line.length()
}

///|
/// `/^\s*\w/`.
fn Parser::word_ahead(self : Parser) -> Bool {
  self.line.get(self.after_spaces(self.pos)) is Some(c) && is_word_ascii(c)
}

///|
/// `/^\s*:/`, or `/^\s*[?:]/` with `question`.
fn Parser::colon_ahead(self : Parser, question~ : Bool = false) -> Bool {
  match self.line.get(self.after_spaces(self.pos)) {
    Some(':') => true
    Some('?') => question
    _ => false
  }
}

///|
/// `/^\s+#?[\w$\xa1-\uffff]/`.
fn Parser::member_ahead(self : Parser) -> Bool {
  let i = self.after_spaces(self.pos)
  guard i > self.pos else { return false }
  let i = if self.line.get(i) == Some('#') { i + 1 } else { i }
  self.line.get(i) is Some(c) && is_word(c)
}

///|
/// `/^\s*\w+\s+is\b/`: a type predicate.
fn Parser::predicate_ahead(self : Parser) -> Bool {
  let n = self.line.length()
  let mut i = self.after_spaces(self.pos)
  let word = i
  while i < n && is_word_ascii(self.line[i]) {
    i += 1
  }
  guard i > word else { return false }
  let spaces = i
  i = self.after_spaces(i)
  i > spaces &&
  self.looking_at(i, "is") &&
  !(self.line.get(i + 2) is Some(c) && is_word_ascii(c))
}

///|
/// `/^([^<>]|<[^<>]*>)*>\s*\(/`: type arguments of a call.
fn Parser::type_arguments_ahead(self : Parser) -> Bool {
  let n = self.line.length()
  let mut i = self.pos
  while i < n {
    match self.line[i] {
      '>' => {
        let j = self.after_spaces(i + 1)
        return self.line.get(j) == Some('(')
      }
      '<' => {
        let mut j = i + 1
        while j < n && !(self.line[j] is ('<' | '>')) {
          j += 1
        }
        guard j < n && self.line[j] == '>' else { return false }
        i = j + 1
      }
      _ => i += 1
    }
  }
  false
}

///|
/// The length of `/^\s*:\s*/`, if it matches.
fn Parser::colon_length(self : Parser) -> Int32? {
  let i = self.after_spaces(self.pos)
  guard self.line.get(i) == Some(':') else { return None }
  Some(self.after_spaces(i + 1) - self.pos)
}

///|
fn is_modifier(value : StringView) -> Bool {
  value is ("public" | "private" | "protected" | "abstract" | "readonly")
}

// Combinators with arguments, made once: pushing one shares it instead of
// allocating it again.

///|
let lex_form : Comb = PushLex(Form, NoInfo)

///|
let lex_interface : Comb = PushLex(Form, Interface)

///|
let lex_else : Comb = PushLex(Form, Else)

///|
let lex_stat : Comb = PushLex(Stat, NoInfo)

///|
let lex_paren : Comb = PushLex(Close(Paren), NoInfo)

///|
let lex_bracket : Comb = PushLex(Close(Bracket), NoInfo)

///|
let lex_brace : Comb = PushLex(Close(Brace), NoInfo)

///|
let lex_angle : Comb = PushLex(Close(Angle), NoInfo)

///|
let lex_switch : Comb = PushLex(Close(Brace), SwitchInfo)

///|
let expect_semi : Comb = Expect(Semi)

///|
let expect_colon : Comb = Expect(Colon)

///|
let expect_rparen : Comb = Expect(RParen)

///|
let expect_rbracket : Comb = Expect(RBracket)

///|
let expect_brace : Comb = Expect(RBrace)

///|
/// `expect(">")`, which no token satisfies.
let expect_angle : Comb = Expect(Gt)

///|
let expect_lbrace : Comb = Expect(LBrace)

///|
let expect_arrow : Comb = Expect(Arrow)

///|
let expect_operator : Comb = Expect(Operator)

///|
let expect_variable : Comb = Expect(Variable)

///|
let funargs : Comb = Commasep(FunArg, Paren)

///|
let type_params : Comb = Commasep(TypeParam, Angle)

///|
let type_args : Comb = Commasep(TypeExpr, Angle)

///|
let tuple_types : Comb = Commasep(TypeExpr, Bracket)

///|
let param_types : Comb = Commasep(TypeArg, Paren)

///|
let call_args : Comb = Commasep(ExpressionNoComma, Paren)

///|
let elements : Comb = Commasep(ExpressionNoComma, Bracket)

///|
let export_fields : Comb = Commasep(ExportField, Brace)

///|
let enum_members : Comb = Commasep(EnumMember, Brace)

///|
fn lex_close(end : End) -> Comb {
  match end {
    Paren => lex_paren
    Bracket => lex_bracket
    Brace => lex_brace
    Angle => lex_angle
  }
}

///|
/// `expect(end)`, where `end` is a closer's text.
fn expect_close(end : End) -> Comb {
  match end {
    Paren => expect_rparen
    Bracket => expect_rbracket
    Brace => expect_brace
    Angle => expect_angle
  }
}

// The parser.

///|
/// Upstream's `parseJS`, for the current token.
fn Parser::parse(self : Parser) -> Unit {
  let top = self.top()
  if top.align is Unset {
    self.set_top({ ..top, align: Aligned, })
  }
  while true {
    let comb = match self.cc {
      More(comb, tail~) => {
        self.cc = tail
        comb
      }
      Empty => if self.flavor.json { Expression } else { Statement }
    }
    if self.call(comb) {
      while self.cc is More(next, tail~) && next.is_lex() {
        self.cc = tail
        ignore(self.call(next))
      }
      return
    }
  }
}

///|
/// Upstream's `pass` and `cont`: `passN` pushes its N combinators, the first
/// on top, and goes on with the same token; `contN` pushes them and takes
/// the token. One function per count keeps them from allocating an array.
///
/// Upstream runs the combinators marked `lex` as soon as they are on top,
/// so those leading the list run here instead of being pushed and popped.
fn Parser::pass0(self : Parser) -> Bool {
  ignore(self)
  false
}

///|
/// Run a `lex` combinator.
fn Parser::run_lex(self : Parser, comb : Comb) -> Unit {
  match comb {
    PushLex(kind, info) => self.push_lex(kind, info)
    PopLex => self.pop_lex()
    _ => ()
  }
}

///|
fn Parser::pass1(self : Parser, a : Comb) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass0()
  }
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass2(self : Parser, a : Comb, b : Comb) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass1(b)
  }
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass3(self : Parser, a : Comb, b : Comb, c : Comb) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass2(b, c)
  }
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass4(self : Parser, a : Comb, b : Comb, c : Comb, d : Comb) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass3(b, c, d)
  }
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass5(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass4(b, c, d, e)
  }
  self.cc = self.cc.prepend(e)
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass6(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass5(b, c, d, e, f)
  }
  self.cc = self.cc.prepend(f)
  self.cc = self.cc.prepend(e)
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass7(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
  g : Comb,
) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass6(b, c, d, e, f, g)
  }
  self.cc = self.cc.prepend(g)
  self.cc = self.cc.prepend(f)
  self.cc = self.cc.prepend(e)
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass8(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
  g : Comb,
  h : Comb,
) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass7(b, c, d, e, f, g, h)
  }
  self.cc = self.cc.prepend(h)
  self.cc = self.cc.prepend(g)
  self.cc = self.cc.prepend(f)
  self.cc = self.cc.prepend(e)
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::pass9(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
  g : Comb,
  h : Comb,
  i : Comb,
) -> Bool {
  if a.is_lex() {
    self.run_lex(a)
    return self.pass8(b, c, d, e, f, g, h, i)
  }
  self.cc = self.cc.prepend(i)
  self.cc = self.cc.prepend(h)
  self.cc = self.cc.prepend(g)
  self.cc = self.cc.prepend(f)
  self.cc = self.cc.prepend(e)
  self.cc = self.cc.prepend(d)
  self.cc = self.cc.prepend(c)
  self.cc = self.cc.prepend(b)
  self.cc = self.cc.prepend(a)
  false
}

///|
fn Parser::cont0(self : Parser) -> Bool {
  ignore(self.pass0())
  true
}

///|
fn Parser::cont1(self : Parser, a : Comb) -> Bool {
  ignore(self.pass1(a))
  true
}

///|
fn Parser::cont2(self : Parser, a : Comb, b : Comb) -> Bool {
  ignore(self.pass2(a, b))
  true
}

///|
fn Parser::cont3(self : Parser, a : Comb, b : Comb, c : Comb) -> Bool {
  ignore(self.pass3(a, b, c))
  true
}

///|
fn Parser::cont4(self : Parser, a : Comb, b : Comb, c : Comb, d : Comb) -> Bool {
  ignore(self.pass4(a, b, c, d))
  true
}

///|
fn Parser::cont5(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
) -> Bool {
  ignore(self.pass5(a, b, c, d, e))
  true
}

///|
fn Parser::cont6(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
) -> Bool {
  ignore(self.pass6(a, b, c, d, e, f))
  true
}

///|
fn Parser::cont7(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
  g : Comb,
) -> Bool {
  ignore(self.pass7(a, b, c, d, e, f, g))
  true
}

///|
fn Parser::cont9(
  self : Parser,
  a : Comb,
  b : Comb,
  c : Comb,
  d : Comb,
  e : Comb,
  f : Comb,
  g : Comb,
  h : Comb,
  i : Comb,
) -> Bool {
  ignore(self.pass9(a, b, c, d, e, f, g, h, i))
  true
}

///|
/// Upstream's `contCommasep(what, end, info, ...after)`.
fn Parser::cont_commasep(
  self : Parser,
  what : Comb,
  end : End,
  after : Comb?,
) -> Bool {
  if after is Some(after) {
    self.cc = self.cc.prepend(after)
  }
  self.cont3(lex_close(end), Commasep(what, end), PopLex)
}

///|
/// Whether the token is `end`, as type or as content.
fn Parser::is_end(self : Parser, end : End) -> Bool {
  self.ty == end.ty() || self.value == end.text()
}

///|
/// Upstream's `pushlex`.
fn Parser::push_lex(self : Parser, kind : LexKind, info : Info) -> Unit {
  let top = self.top()
  let mut indent = self.indented
  if top.kind is Stat {
    indent = top.indented
  } else {
    let mut outer = self.lexical
    while outer is More(lex, tail~) &&
          lex.kind is Close(Paren) &&
          lex.align is Aligned {
      indent = lex.indented
      outer = tail
    }
  }
  self.lexical = self.lexical.prepend({
    indented: indent,
    column: self.column(self.start),
    kind,
    align: Unset,
    info,
  })
}

///|
/// Upstream's `poplex`.
fn Parser::pop_lex(self : Parser) -> Unit {
  if self.lexical is More(lex, tail~) && tail is More(_, ..) {
    if lex.kind is Close(Paren) {
      self.indented = lex.indented
    }
    self.lexical = tail
  }
}

///|
/// Run one combinator on the current token: whether it took the token.
fn Parser::call(self : Parser, comb : Comb) -> Bool {
  let ty = self.ty
  let value = self.value
  let ts = self.flavor.typescript
  match comb {
    PushLex(kind, info) => {
      self.push_lex(kind, info)
      false
    }
    PopLex => {
      self.pop_lex()
      false
    }
    PushContext | PushBlockContext | PopContext => false
    Expect(wanted) =>
      if ty == wanted {
        self.cont0()
      } else if wanted is Semi || ty is (RBrace | RParen | RBracket) {
        self.pass0()
      } else {
        self.cont1(comb)
      }
    Statement => self.statement()
    Expression => self.expression(false)
    ExpressionNoComma => self.expression(true)
    ParenExpr =>
      if ty is LParen {
        self.cont4(lex_paren, MaybeExpression, expect_rparen, PopLex)
      } else {
        self.pass0()
      }
    MaybeExpression =>
      if ty is (Semi | RBrace | RParen | RBracket | Comma) {
        self.pass0()
      } else {
        self.pass1(Expression)
      }
    MaybeOperatorComma =>
      if ty is Comma {
        self.cont1(MaybeExpression)
      } else {
        self.maybe_operator(true)
      }
    MaybeOperatorNoComma => self.maybe_operator(false)
    QuasiPart =>
      if !(ty is Quasi) {
        self.pass0()
      } else if !value.has_suffix("${") {
        self.cont1(QuasiPart)
      } else {
        self.cont2(MaybeExpression, ContinueQuasi)
      }
    ContinueQuasi =>
      if ty is RBrace {
        self.tokenize = InQuasi
        self.cont1(QuasiPart)
      } else {
        false
      }
    ArrowBody => {
      self.find_fat_arrow()
      self.pass1(if ty is LBrace { Statement } else { Expression })
    }
    ArrowBodyNoComma => {
      self.find_fat_arrow()
      self.pass1(if ty is LBrace { Statement } else { ExpressionNoComma })
    }
    MaybeTarget(no_comma) =>
      if ty is Dot {
        self.cont1(if no_comma { TargetNoComma } else { Target })
      } else if ty is Variable && ts {
        self.cont2(
          MaybeTypeArgs,
          if no_comma {
            MaybeOperatorNoComma
          } else {
            MaybeOperatorComma
          },
        )
      } else {
        self.pass1(if no_comma { ExpressionNoComma } else { Expression })
      }
    Target => value == "target" && self.cont1(MaybeOperatorComma)
    TargetNoComma => value == "target" && self.cont1(MaybeOperatorNoComma)
    MaybeLabel =>
      if ty is Colon {
        self.cont2(PopLex, Statement)
      } else {
        self.pass3(MaybeOperatorComma, expect_semi, PopLex)
      }
    Property => ty is Variable && self.cont0()
    ObjProp => self.objprop()
    GetterSetter =>
      if !(ty is Variable) {
        self.pass1(AfterProp)
      } else {
        self.cont1(FunctionDef)
      }
    AfterProp =>
      if ty is Colon {
        self.cont1(ExpressionNoComma)
      } else if ty is LParen {
        self.pass1(FunctionDef)
      } else {
        false
      }
    Commasep(what, end) =>
      if self.is_end(end) {
        self.cont0()
      } else {
        self.pass2(what, Proceed(what, end))
      }
    Proceed(what, end) =>
      if ty is Comma {
        self.cont2(CommasepNext(what, end), comb)
      } else if self.is_end(end) {
        self.cont0()
      } else {
        self.cont1(expect_close(end))
      }
    CommasepNext(what, end) =>
      if self.is_end(end) {
        self.pass0()
      } else {
        self.pass1(what)
      }
    Block =>
      if ty is RBrace {
        self.cont0()
      } else {
        self.pass2(Statement, Block)
      }
    MaybeType =>
      if ts && ty is Colon {
        self.cont1(TypeExpr)
      } else if ts && value == "?" {
        self.cont1(MaybeType)
      } else {
        false
      }
    MaybeTypeOrIn =>
      ts && (ty is Colon || value == "in") && self.cont1(TypeExpr)
    MaybeRetType =>
      if ts && ty is Colon {
        if self.predicate_ahead() {
          self.cont3(Expression, IsKw, TypeExpr)
        } else {
          self.cont1(TypeExpr)
        }
      } else {
        false
      }
    IsKw => value == "is" && self.cont0()
    TypeExpr => self.typeexpr()
    MaybeReturnType => ty is Arrow && self.cont1(TypeExpr)
    TypeProps =>
      if ty is (RBrace | RParen | RBracket) {
        self.cont0()
      } else if ty is (Comma | Semi) {
        self.cont1(TypeProps)
      } else {
        self.pass2(TypeProp, TypeProps)
      }
    TypeProp => self.typeprop()
    QuasiType =>
      if !(ty is Quasi) {
        self.pass0()
      } else if !value.has_suffix("${") {
        self.cont1(QuasiType)
      } else {
        self.cont2(TypeExpr, ContinueQuasiType)
      }
    ContinueQuasiType =>
      if ty is RBrace {
        self.tokenize = InQuasi
        self.cont1(QuasiType)
      } else {
        false
      }
    TypeArg =>
      if (ty is Variable && self.colon_ahead(question=true)) || value == "?" {
        self.cont1(TypeArg)
      } else if ty is Colon {
        self.cont1(TypeExpr)
      } else if ty is Spread {
        self.cont1(TypeArg)
      } else {
        self.pass1(TypeExpr)
      }
    AfterType =>
      if value == "<" {
        self.cont4(lex_angle, type_args, PopLex, AfterType)
      } else if value == "|" || ty is Dot || value == "&" {
        self.cont1(TypeExpr)
      } else if ty is LBracket {
        self.cont3(TypeExpr, expect_rbracket, AfterType)
      } else if value == "extends" || value == "implements" {
        self.cont1(TypeExpr)
      } else if value == "?" {
        self.cont3(TypeExpr, expect_colon, TypeExpr)
      } else {
        false
      }
    MaybeTypeArgs =>
      value == "<" && self.cont4(lex_angle, type_args, PopLex, AfterType)
    TypeParam => self.pass2(TypeExpr, MaybeTypeDefault)
    MaybeTypeDefault => value == "=" && self.cont1(TypeExpr)
    VarDef =>
      if value == "enum" {
        self.cont1(EnumDef)
      } else {
        self.pass4(Pattern, MaybeType, MaybeAssign, VarDefCont)
      }
    Pattern =>
      if ts && is_modifier(value) {
        self.cont1(Pattern)
      } else if ty is Variable {
        self.cont0()
      } else if ty is Spread {
        self.cont1(Pattern)
      } else if ty is LBracket {
        self.cont_commasep(EltPattern, Bracket, None)
      } else if ty is LBrace {
        self.cont_commasep(PropPattern, Brace, None)
      } else {
        false
      }
    PropPattern =>
      if ty is Variable && !self.colon_ahead() {
        self.cont1(MaybeAssign)
      } else if ty is Spread {
        self.cont1(Pattern)
      } else if ty is RBrace {
        self.pass0()
      } else if ty is LBracket {
        self.cont4(Expression, expect_rbracket, expect_colon, PropPattern)
      } else {
        self.cont3(expect_colon, Pattern, MaybeAssign)
      }
    EltPattern => self.pass2(Pattern, MaybeAssign)
    MaybeAssign => value == "=" && self.cont1(ExpressionNoComma)
    VarDefCont => ty is Comma && self.cont1(VarDef)
    MaybeElse =>
      ty is KeywordB &&
      value == "else" &&
      self.cont3(lex_else, Statement, PopLex)
    ForSpec =>
      if value == "await" {
        self.cont1(ForSpec)
      } else if ty is LParen {
        self.cont3(lex_paren, ForSpec1, PopLex)
      } else {
        false
      }
    ForSpec1 =>
      if ty is Var {
        self.cont2(VarDef, ForSpec2)
      } else if ty is Variable {
        self.cont1(ForSpec2)
      } else {
        self.pass1(ForSpec2)
      }
    ForSpec2 =>
      if ty is RParen {
        self.cont0()
      } else if ty is Semi {
        self.cont1(ForSpec2)
      } else if value == "in" || value == "of" {
        self.cont2(Expression, ForSpec2)
      } else {
        self.pass2(Expression, ForSpec2)
      }
    FunctionDef => self.function(true)
    FunctionDecl => self.function(false)
    TypeName =>
      if ty is Variable {
        self.cont1(TypeName)
      } else if value == "<" {
        self.cont3(lex_angle, type_params, PopLex)
      } else {
        false
      }
    FunArg => {
      if value == "@" {
        // Upstream pushes these and goes on, without returning.
        ignore(self.pass2(Expression, FunArg))
      }
      if ty is Spread {
        self.cont1(FunArg)
      } else if ts && is_modifier(value) {
        self.cont1(FunArg)
      } else if ts && ty is This {
        self.cont2(MaybeType, MaybeAssign)
      } else {
        self.pass3(Pattern, MaybeType, MaybeAssign)
      }
    }
    ClassExpression =>
      if ty is Variable {
        self.cont1(ClassNameAfter)
      } else {
        self.call(ClassNameAfter)
      }
    ClassName => ty is Variable && self.cont1(ClassNameAfter)
    ClassNameAfter =>
      if value == "<" {
        self.cont4(lex_angle, type_params, PopLex, ClassNameAfter)
      } else if value == "extends" ||
        value == "implements" ||
        (ts && ty is Comma) {
        self.cont2(if ts { TypeExpr } else { Expression }, ClassNameAfter)
      } else if ty is LBrace {
        self.cont3(lex_brace, ClassBody, PopLex)
      } else {
        false
      }
    ClassBody => self.class_body()
    ClassField =>
      if value == "!" || value == "?" {
        self.cont1(ClassField)
      } else if ty is Colon {
        self.cont2(TypeExpr, MaybeAssign)
      } else if value == "=" {
        self.cont1(ExpressionNoComma)
      } else {
        let interface = match self.lexical {
          More(_, tail~) =>
            match tail {
              More(context, ..) => context.info is Interface
              Empty => false
            }
          Empty => false
        }
        self.pass1(if interface { FunctionDecl } else { FunctionDef })
      }
    AfterExport =>
      if value == "*" {
        self.cont2(MaybeFrom, expect_semi)
      } else if value == "default" {
        self.cont2(Expression, expect_semi)
      } else if ty is LBrace {
        self.cont3(export_fields, MaybeFrom, expect_semi)
      } else {
        self.pass1(Statement)
      }
    ExportField =>
      if value == "as" {
        self.cont1(expect_variable)
      } else if ty is Variable {
        self.pass2(ExpressionNoComma, ExportField)
      } else {
        false
      }
    AfterImport =>
      if ty is Str {
        self.cont0()
      } else if ty is LParen {
        self.pass1(Expression)
      } else if ty is Dot {
        self.pass1(MaybeOperatorComma)
      } else {
        self.pass3(ImportSpec, MaybeMoreImports, MaybeFrom)
      }
    ImportSpec =>
      if ty is LBrace {
        self.cont_commasep(ImportSpec, Brace, None)
      } else {
        self.cont1(MaybeAs)
      }
    MaybeMoreImports => ty is Comma && self.cont2(ImportSpec, MaybeMoreImports)
    MaybeAs => value == "as" && self.cont1(ImportSpec)
    MaybeFrom => value == "from" && self.cont1(Expression)
    ArrayLiteral =>
      if ty is RBracket {
        self.cont0()
      } else {
        self.pass1(elements)
      }
    EnumDef =>
      self.pass7(
        lex_form,
        Pattern,
        expect_lbrace,
        lex_brace,
        enum_members,
        PopLex,
        PopLex,
      )
    EnumMember => self.pass2(Pattern, MaybeAssign)
    MaybeCatchBinding => ty is LParen && self.cont2(FunArg, expect_rparen)
  }
}

///|
/// Upstream's `statement`.
fn Parser::statement(self : Parser) -> Bool {
  let value = self.value
  let ts = self.flavor.typescript
  match self.ty {
    Var =>
      self.cont4(
        PushLex(Vardef, VarInfo(value.length())),
        VarDef,
        expect_semi,
        PopLex,
      )
    KeywordA => self.cont4(lex_form, ParenExpr, Statement, PopLex)
    KeywordB => self.cont3(lex_form, Statement, PopLex)
    KeywordD =>
      if self.rest_blank() {
        self.cont0()
      } else {
        self.cont4(lex_stat, MaybeExpression, expect_semi, PopLex)
      }
    Debugger => self.cont1(expect_semi)
    LBrace => self.cont5(lex_brace, PushBlockContext, Block, PopLex, PopContext)
    Semi => self.cont0()
    If => {
      if self.top().info is Else && self.cc is More(PopLex, tail~) {
        self.cc = tail
        self.pop_lex()
      }
      self.cont5(lex_form, ParenExpr, Statement, PopLex, MaybeElse)
    }
    Function => self.cont1(FunctionDef)
    For =>
      self.cont6(
        lex_form,
        PushBlockContext,
        ForSpec,
        Statement,
        PopContext,
        PopLex,
      )
    Class => self.cont3(lex_form, ClassName, PopLex)
    Variable if ts && value == "interface" =>
      self.cont3(lex_interface, ClassName, PopLex)
    Variable if ts && value == "declare" => self.cont1(Statement)
    Variable if ts &&
      (value == "module" || value == "enum" || value == "type") &&
      self.word_ahead() =>
      if value == "enum" {
        self.cont1(EnumDef)
      } else if value == "type" {
        self.cont4(TypeName, expect_operator, TypeExpr, expect_semi)
      } else {
        self.cont7(
          lex_form,
          Pattern,
          expect_lbrace,
          lex_brace,
          Block,
          PopLex,
          PopLex,
        )
      }
    Variable if ts && value == "namespace" =>
      self.cont4(lex_form, Expression, Statement, PopLex)
    Variable if ts && value == "abstract" => self.cont1(Statement)
    Variable => self.cont2(lex_stat, MaybeLabel)
    Switch =>
      self.cont9(
        lex_form,
        ParenExpr,
        expect_lbrace,
        lex_switch,
        PushBlockContext,
        Block,
        PopLex,
        PopLex,
        PopContext,
      )
    Case => self.cont2(Expression, expect_colon)
    Default => self.cont1(expect_colon)
    Catch =>
      self.cont6(
        lex_form,
        PushContext,
        MaybeCatchBinding,
        Statement,
        PopLex,
        PopContext,
      )
    Export => self.cont3(lex_stat, AfterExport, PopLex)
    Import => self.cont3(lex_stat, AfterImport, PopLex)
    Async => self.cont1(Statement)
    _ if value == "@" => self.cont2(Expression, Statement)
    _ => self.pass4(lex_stat, Expression, expect_semi, PopLex)
  }
}

///|
/// Upstream's `expressionInner`.
fn Parser::expression(self : Parser, no_comma : Bool) -> Bool {
  let ty = self.ty
  if self.arrow_at == self.start {
    let body : Comb = if no_comma { ArrowBodyNoComma } else { ArrowBody }
    if ty is LParen {
      return self.cont7(
        PushContext,
        lex_paren,
        funargs,
        PopLex,
        expect_arrow,
        body,
        PopContext,
      )
    } else if ty is Variable {
      return self.pass5(PushContext, Pattern, expect_arrow, body, PopContext)
    }
  }
  let maybe_op : Comb = if no_comma {
    MaybeOperatorNoComma
  } else {
    MaybeOperatorComma
  }
  let expr : Comb = if no_comma { ExpressionNoComma } else { Expression }
  match ty {
    Atom | Number | Variable | Str | Regexp | This | Import | JsonldKeyword =>
      self.cont1(maybe_op)
    Function => self.cont2(FunctionDef, maybe_op)
    Class => self.cont3(lex_form, ClassExpression, PopLex)
    KeywordC | Async | Operator | Spread => self.cont1(expr)
    LParen =>
      self.cont5(lex_paren, MaybeExpression, expect_rparen, PopLex, maybe_op)
    LBracket => self.cont4(lex_bracket, ArrayLiteral, PopLex, maybe_op)
    LBrace => self.cont_commasep(ObjProp, Brace, Some(maybe_op))
    Quasi => self.pass2(QuasiPart, maybe_op)
    New => self.cont1(MaybeTarget(no_comma))
    _ => self.cont0()
  }
}

///|
/// Upstream's `maybeoperatorNoComma`. Called from `cc`, upstream gets no
/// `noComma` argument, so `comma` is set only when `maybeoperatorComma`
/// calls it; an arrow's body allows commas either way.
fn Parser::maybe_operator(self : Parser, comma : Bool) -> Bool {
  let ty = self.ty
  let value = self.value
  let ts = self.flavor.typescript
  let me : Comb = if comma { MaybeOperatorComma } else { MaybeOperatorNoComma }
  let expr : Comb = if comma { Expression } else { ExpressionNoComma }
  match ty {
    Arrow => self.cont3(PushContext, ArrowBody, PopContext)
    Operator =>
      if value.contains("++") || value.contains("--") || (ts && value == "!") {
        self.cont1(me)
      } else if ts && value == "<" && self.type_arguments_ahead() {
        self.cont4(lex_angle, type_args, PopLex, me)
      } else if value == "?" {
        self.cont3(Expression, expect_colon, expr)
      } else {
        self.cont1(expr)
      }
    Quasi => self.pass2(QuasiPart, me)
    Semi => false
    LParen => {
      ignore(self.pass1(me))
      self.cont3(lex_paren, call_args, PopLex)
    }
    Dot => self.cont2(Property, me)
    LBracket =>
      self.cont5(lex_bracket, MaybeExpression, expect_rbracket, PopLex, me)
    _ if ts && value == "as" => self.cont2(TypeExpr, me)
    Regexp => {
      // A `/` read as a regular expression where an operator goes: back up
      // to the character after it and read it as a division.
      self.last_type = Operator
      self.pos = self.start + 1
      self.cont1(expr)
    }
    _ => false
  }
}

///|
/// Upstream's `objprop`.
fn Parser::objprop(self : Parser) -> Bool {
  let ty = self.ty
  let value = self.value
  let ts = self.flavor.typescript
  if ty is Async {
    self.cont1(ObjProp)
  } else if ty is Variable || self.keyword {
    if value == "get" || value == "set" {
      return self.cont1(GetterSetter)
    }
    if ts && self.arrow_at == self.start && self.colon_length() is Some(length) {
      self.arrow_at = self.pos + length
    }
    self.cont1(AfterProp)
  } else if ty is (Number | Str | JsonldKeyword) {
    self.cont1(AfterProp)
  } else if ts && is_modifier(value) {
    self.cont1(ObjProp)
  } else if ty is LBracket {
    self.cont4(Expression, MaybeType, expect_rbracket, AfterProp)
  } else if ty is Spread {
    self.cont2(ExpressionNoComma, AfterProp)
  } else if value == "*" {
    self.cont1(ObjProp)
  } else if ty is Colon {
    self.pass1(AfterProp)
  } else {
    false
  }
}

///|
/// Upstream's `typeexpr`.
fn Parser::typeexpr(self : Parser) -> Bool {
  let ty = self.ty
  let value = self.value
  if value is ("keyof" | "typeof" | "infer" | "readonly") {
    self.cont1(if value == "typeof" { ExpressionNoComma } else { TypeExpr })
  } else if ty is Variable || value == "void" {
    self.cont1(AfterType)
  } else if value == "|" || value == "&" {
    self.cont1(TypeExpr)
  } else if ty is (Str | Number | Atom) {
    self.cont1(AfterType)
  } else if ty is LBracket {
    self.cont4(lex_bracket, tuple_types, PopLex, AfterType)
  } else if ty is LBrace {
    self.cont4(lex_brace, TypeProps, PopLex, AfterType)
  } else if ty is LParen {
    self.cont3(param_types, MaybeReturnType, AfterType)
  } else if ty is Quasi {
    self.pass2(QuasiType, AfterType)
  } else {
    false
  }
}

///|
/// Upstream's `typeprop`.
fn Parser::typeprop(self : Parser) -> Bool {
  let ty = self.ty
  let value = self.value
  if ty is Variable || self.keyword {
    self.cont1(TypeProp)
  } else if value == "?" || ty is (Number | Str) {
    self.cont1(TypeProp)
  } else if ty is Colon {
    self.cont1(TypeExpr)
  } else if ty is LBracket {
    self.cont4(expect_variable, MaybeTypeOrIn, expect_rbracket, TypeProp)
  } else if ty is LParen {
    self.pass2(FunctionDecl, TypeProp)
  } else if !(ty is (Semi | RBrace | RParen | RBracket | Comma)) {
    self.cont0()
  } else {
    false
  }
}

///|
/// Upstream's `functiondef`, or `functiondecl` without a body.
fn Parser::function(self : Parser, body : Bool) -> Bool {
  let me : Comb = if body { FunctionDef } else { FunctionDecl }
  let value = self.value
  if value == "*" || self.ty is Variable {
    self.cont1(me)
  } else if self.ty is LParen {
    if body {
      self.cont7(
        PushContext,
        lex_paren,
        funargs,
        PopLex,
        MaybeRetType,
        Statement,
        PopContext,
      )
    } else {
      self.cont6(
        PushContext,
        lex_paren,
        funargs,
        PopLex,
        MaybeRetType,
        PopContext,
      )
    }
  } else if self.flavor.typescript && value == "<" {
    self.cont4(lex_angle, type_params, PopLex, me)
  } else {
    false
  }
}

///|
/// Upstream's `classBody`.
fn Parser::class_body(self : Parser) -> Bool {
  let ty = self.ty
  let value = self.value
  let ts = self.flavor.typescript
  if ty is Async ||
    (
      ty is Variable &&
      (value is ("static" | "get" | "set") || (ts && is_modifier(value))) &&
      self.member_ahead()
    ) {
    self.cont1(ClassBody)
  } else if ty is Variable || self.keyword {
    self.cont2(ClassField, ClassBody)
  } else if ty is (Number | Str) {
    self.cont2(ClassField, ClassBody)
  } else if ty is LBracket {
    self.cont5(Expression, MaybeType, expect_rbracket, ClassField, ClassBody)
  } else if value == "*" {
    self.cont1(ClassBody)
  } else if ts && ty is LParen {
    self.pass2(FunctionDecl, ClassBody)
  } else if ty is (Semi | Comma) {
    self.cont1(ClassBody)
  } else if ty is RBrace {
    self.cont0()
  } else if value == "@" {
    self.cont2(Expression, ClassBody)
  } else {
    false
  }
}

// The answer.

///|
/// Upstream's `indent`.
fn suggest(
  state : Parse,
  target : @syntax.Target,
  config : @syntax.IndentConfig,
) -> @syntax.Indent {
  match state.tokenize {
    InComment | InQuasi => return Pass
    InString(_) => return Column(0)
    Base => ()
  }
  let after = target.after
  let first = after.get(0)
  let unit = config.unit
  let mut lexical = state.lexical
  // Upstream's kludge to keep `maybeelse` from blocking the pops after it.
  if !starts_with_word(after, "else") {
    for comb in state.cc {
      match comb {
        PopLex => if lexical is More(_, tail~) { lexical = tail }
        MaybeElse | PopContext => ()
        _ => break
      }
    }
  }
  let operator_next = state.cc
    is More(MaybeOperatorComma | MaybeOperatorNoComma, ..)
  while lexical is More(lex, tail~) &&
        lex.kind is (Stat | Form) &&
        (
          first == Some('}') ||
          (
            operator_next &&
            !(first
            is Some(',' | '.' | '=' | '+' | '-' | '*' | ':' | '?' | '[' | '('))
          )
        ) {
    lexical = tail
  }
  guard lexical is More(lex, ..) else { return Column(0) }
  let closing = match (lex.kind, first) {
    (Close(Paren), Some(')'))
    | (Close(Bracket), Some(']'))
    | (Close(Brace), Some('}'))
    | (Close(Angle), Some('>')) => true
    _ => false
  }
  let column = match lex.kind {
    Vardef =>
      lex.indented +
      (match (state.last_type, lex.info) {
        (Operator | Comma, VarInfo(length)) => length + 1
        _ => 0
      })
    Form if first == Some('{') => lex.indented
    Form => lex.indented + unit
    Stat => {
      let continued = state.last_type is (Operator | Comma) ||
        (first is Some(c) && (is_operator_char(c) || c is (',' | '.')))
      lex.indented + (if continued { unit } else { 0 })
    }
    _ if lex.info is SwitchInfo && !closing =>
      lex.indented +
      (if starts_with_word(after, "case") || starts_with_word(after, "default") {
        unit
      } else {
        2 * unit
      })
    _ if lex.align is Aligned => lex.column + (if closing { 0 } else { 1 })
    _ => lex.indented + (if closing { 0 } else { unit })
  }
  Column(column)
}

///|
/// `/^word\b/`.
fn starts_with_word(text : StringView, word : String) -> Bool {
  text.length() >= word.length() &&
  text[:word.length()] == word &&
  !(text.get(word.length()) is Some(c) && is_word_ascii(c))
}
