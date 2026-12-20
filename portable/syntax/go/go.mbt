///|
/// Go as a `Mode[State]`. Only block comments and raw (backquoted) strings
/// span lines, so the state between lines says which of them is open.
///
/// Within a line the mode colors what the line shows: the name after
/// `func`, `type`, `var` and `const`, and the names before `:=`, are
/// declarations; `func (r T) name` declares a method; `name(` is a call; a
/// name after `.` is a field or method; a name after a name (`x int`), a
/// `)` (a result type), `[]`, `map[K]` or a pointer `*` is a type; the
/// package after `package` or `import` is meta.
///
/// It indents by rules, as gofmt lays code out (`rules.mbt`).
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("go", initial=Code, tokenize_line~)
  .with_indent_rules(rules())
  // Parentheses too, for `import (`, `const (`, `var (` and `type (` groups.
  .with_folding([
    Brackets("{}[]()"),
    BlockComments("/*", "*/", nested=false),
    LineComments("//", docs=None),
  ])
}

///|
/// What a line leaves open for the next one.
#derive(Eq, Hash, Debug)
enum State {
  Code
  Comment
  RawString
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// What the next name means, from the keyword before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `func`.
  FunctionName
  /// Inside the receiver of `func (r *T) name`.
  Receiver
  /// After `type`.
  TypeName
  /// After `var` or `const`.
  BindingName
  /// After `package` or `import`.
  Package
}

///|
priv enum Prev {
  Start
  Other
  /// A plain name: a name right after it is its type.
  Name
  /// A place where a type follows: `)`, `[]`, `map[K]`, `*`, `chan`.
  TypeNext
  /// `.`: the next name is a field or method.
  Dot
  /// `map`: its `[` holds a key type.
  Map
  /// A package before the `.` of a qualified type: `http.Request`.
  Qualifier
}

///|
priv struct Cx {
  mut expect : Expect
  mut prev : Prev
  /// Parentheses open in a receiver.
  mut depth : Int32
  /// The bracket depth at which `map[` opened a key type, or -1.
  mut map_key : Int32
  mut brackets : Int32
}

///|
priv enum Word {
  Keyword(Expect)
  BuiltinType
  BuiltinFunction
  Literal
  Constant
}

///|
fn word_kind(word : StringView) -> Word? {
  word_kinds.get(word)
}

///|
let word_kinds : @syntax.WordMap[Word] = @syntax.WordMap::new([
  (["func"], Keyword(FunctionName)),
  (["type"], Keyword(TypeName)),
  (["var", "const"], Keyword(BindingName)),
  (["package", "import"], Keyword(Package)),
  (
    [
      "break", "case", "chan", "continue", "default", "defer", "else", "fallthrough",
      "for", "go", "goto", "if", "interface", "map", "range", "return", "select",
      "struct", "switch",
    ],
    Keyword(Nothing),
  ),
  (
    [
      "bool", "byte", "complex64", "complex128", "error", "float32", "float64", "int",
      "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16",
      "uint32", "uint64", "uintptr", "any", "comparable",
    ],
    BuiltinType,
  ),
  (
    [
      "append", "cap", "clear", "close", "complex", "copy", "delete", "imag", "len",
      "make", "max", "min", "new", "panic", "print", "println", "real", "recover",
    ],
    BuiltinFunction,
  ),
  (["true", "false", "nil"], Literal),
  (["iota"], Constant),
])

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let cx : Cx = {
    expect: Nothing,
    prev: Start,
    depth: 0,
    map_key: -1,
    brackets: 0,
  }
  let mut state = state
  let mut at = 0
  while at < n {
    match state {
      Comment => {
        let close = find(line, at, "*/")
        let end = if close < 0 { n } else { close + 2 }
        sink.push(at, end, comment)
        at = end
        if close >= 0 {
          state = Code
        }
      }
      RawString => {
        let close = find(line, at, "`")
        let end = if close < 0 { n } else { close + 1 }
        sink.push(at, end, string)
        at = end
        if close >= 0 {
          state = Code
        }
      }
      Code => {
        let (end, next) = code(line, at, cx, sink)
        at = end
        state = next
      }
    }
  }
  state
}

///|
fn find(line : StringView, from : Int32, text : String) -> Int32 {
  for i = from; i + text.length() <= line.length(); i = i + 1 {
    if starts(line, i, text) {
      return i
    }
  }
  -1
}

///|
fn starts(line : StringView, at : Int32, text : String) -> Bool {
  let len = text.length()
  if at < 0 || at + len > line.length() {
    return false
  }
  for k in 0..<len {
    if line[at + k] != text[k] {
      return false
    }
  }
  true
}

///|
fn is_word_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0xa1
}

///|
fn is_word_part(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '0'..<='9') || c >= 0xa1
}

///|
fn word_end(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && is_word_part(line[i]) {
    i += 1
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The end of the escape whose `\` is at `i`.
fn escape_end(line : StringView, i : Int32) -> Int32 {
  let n = line.length()
  guard i + 1 < n else { return n }
  let digits = match line[i + 1] {
    'x' => 2
    'u' => 4
    'U' => 8
    '0'..<='7' => 2
    c if c.is_leading_surrogate() && i + 2 < n => return i + 3
    _ => return i + 2
  }
  let mut j = i + 2
  while j < n &&
        j < i + 2 + digits &&
        line[j] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
    j += 1
  }
  j
}

///|
/// A quoted string or rune from `at` to its closing `quote` or the end of
/// the line, with its escapes.
fn quoted(
  line : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let mut start = at
  let mut i = at + 1
  while i < n {
    let c = line[i]
    if c == quote {
      sink.push(start, i + 1, string)
      return i + 1
    }
    if c == '\\' {
      sink.push(start, i, string)
      let end = escape_end(line, i)
      sink.push(i, end, escape)
      start = end
      i = end
      continue
    }
    i += 1
  }
  sink.push(start, n, string)
  n
}

///|
fn number_end(line : StringView, at : Int32) -> Int32 {
  let length = lexmatch line[at:] with longest {
    (
      re"^(?:0[xX][0-9a-fA-F_]*(?:\.[0-9a-fA-F_]*)?(?:[pP][+\-]?[0-9_]+)?|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*\.?[0-9_]*(?:[eE][+\-]?[0-9_]+)?|\.[0-9][0-9_]*(?:[eE][+\-]?[0-9_]+)?)i?" as s,
      after=_,
    ) => s.length()
    _ => 1
  }
  at + length
}

///|
/// Whether `rest` declares the name before it with `:=`, alone or in a
/// list: `x :=`, `x, err :=`.
fn declares(rest : StringView) -> Bool {
  let n = rest.length()
  let mut i = skip_spaces(rest, 0)
  while i < n && rest[i] == ',' {
    i = skip_spaces(rest, i + 1)
    guard i < n && is_word_start(rest[i]) else { return false }
    i = skip_spaces(rest, word_end(rest, i))
  }
  starts(rest, i, ":=")
}

///|
fn code(
  line : StringView,
  at : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let c = line[at]
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  if c is (' ' | '\t') {
    return (skip_spaces(line, at + 1), Code)
  }
  if c == '/' && next == '/' {
    sink.push(at, n, comment)
    return (n, Code)
  }
  if c == '/' && next == '*' {
    sink.push(at, at + 2, comment)
    return (at + 2, Comment)
  }
  if c == '`' {
    sink.push(at, at + 1, string)
    cx.prev = Other
    return (at + 1, RawString)
  }
  if c is ('"' | '\'') {
    let end = quoted(line, at, c, sink)
    cx.prev = Other
    return (end, Code)
  }
  if c is ('0'..<='9') || (c == '.' && next is ('0'..<='9')) {
    let end = number_end(line, at)
    sink.push(at, end, number)
    cx.prev = Other
    return (end, Code)
  }
  if is_word_start(c) {
    let end = word_end(line, at + 1)
    word(line, at, end, cx, sink)
    return (end, Code)
  }
  (symbol(line, at, cx, sink), Code)
}

///|
fn word(
  line : StringView,
  at : Int32,
  end : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Unit {
  let word = line[at:end]
  let rest = line[end:]
  let after_dot = cx.prev is Dot
  let call = skip_spaces(rest, 0) < rest.length() &&
    rest[skip_spaces(rest, 0)] == '('
  if !after_dot && word_kind(word) is Some(kind) {
    let (tag, prev) = match kind {
      Keyword(next) => {
        if cx.expect != Package || next != Nothing {
          cx.expect = next
        }
        let prev : Prev = match word {
          "map" => Map
          "chan" => TypeNext
          _ => Other
        }
        (keyword, prev)
      }
      BuiltinType => (type_.add(Builtin), Other)
      BuiltinFunction =>
        if call {
          (function.add(Builtin), Other)
        } else {
          (variable, Name)
        }
      Literal => (keyword, Other)
      Constant => (variable.add(Builtin).add(Readonly), Other)
    }
    sink.push(at, end, tag)
    cx.prev = prev
    return
  }
  let tag = match cx.expect {
    Package => meta
    FunctionName => {
      cx.expect = Nothing
      function.add(Declaration)
    }
    Receiver => if cx.prev is Start { variable.add(Declaration) } else { type_ }
    TypeName => {
      cx.expect = Nothing
      type_.add(Declaration)
    }
    BindingName =>
      if cx.prev is (Name | TypeNext) {
        // var x T, var x *T, var x pkg.T: the type after the name.
        cx.expect = Nothing
        type_or_package(rest)
      } else {
        variable.add(Declaration)
      }
    Nothing =>
      if declares(rest) && !after_dot {
        variable.add(Declaration)
      } else if after_dot {
        if call {
          function
        } else {
          property
        }
      } else if cx.prev is (Name | TypeNext) ||
        (cx.map_key >= 0 && cx.brackets == cx.map_key) {
        type_or_package(rest)
      } else if call {
        function
      } else {
        variable
      }
  }
  sink.push(at, end, tag)
  cx.prev = if tag == meta && rest is ['.', ..] {
    // The type after `pkg.` is still a type.
    if cx.expect == Package {
      Other
    } else {
      Qualifier
    }
  } else if tag.token_type() is Variable && !tag.has(Declaration) {
    Name
  } else if tag.has(Declaration) && tag.token_type() is Variable {
    Name
  } else {
    Other
  }
}

///|
/// A name where a type goes: the package of a qualified type (`pkg.Type`)
/// is meta.
fn type_or_package(rest : StringView) -> @syntax.Tag {
  if rest is ['.', 'a'..<='z' | 'A'..<='Z' | '_', ..] {
    meta
  } else {
    type_
  }
}

///|
fn symbol(
  line : StringView,
  at : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let c = line[at]
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  fn punct(end : Int32, prev : Prev) {
    sink.push(at, end, punctuation)
    cx.prev = prev
    end
  }

  fn op(end : Int32, prev : Prev) {
    sink.push(at, end, operator)
    cx.prev = prev
    end
  }

  match c {
    '(' => {
      if cx.expect == FunctionName && at > 0 && line[at - 1] == ' ' {
        // func (r *T) name: a method's receiver.
        cx.expect = Receiver
        cx.depth = 1
        return punct(at + 1, Start)
      }
      if cx.expect == Receiver {
        cx.depth += 1
      } else if cx.expect != Package {
        cx.expect = Nothing
      }
      punct(at + 1, Start)
    }
    ')' => {
      if cx.expect == Receiver {
        cx.depth -= 1
        if cx.depth == 0 {
          cx.expect = FunctionName
          return punct(at + 1, Other)
        }
      }
      punct(at + 1, TypeNext)
    }
    '[' => {
      cx.brackets += 1
      if cx.prev is Map {
        cx.map_key = cx.brackets
      }
      if cx.expect != Receiver {
        cx.expect = Nothing
      }
      punct(at + 1, Start)
    }
    ']' => {
      if cx.map_key == cx.brackets {
        cx.map_key = -1
      }
      cx.brackets -= 1
      // `[]T`, `[n]T` and `map[K]V` are followed by a type.
      let typed = at > 0 && (line[at - 1] == '[' || cx.prev is (Name | Other))
      punct(at + 1, if typed { TypeNext } else { Other })
    }
    '.' if starts(line, at, "...") => punct(at + 3, TypeNext)
    '.' => punct(at + 1, if cx.prev is Qualifier { TypeNext } else { Dot })
    ',' => {
      if cx.expect is (BindingName | Package) {
        ()
      } else if cx.expect != Receiver {
        cx.expect = Nothing
      }
      punct(at + 1, Start)
    }
    ';' | '{' | '}' => {
      cx.expect = Nothing
      punct(at + 1, Start)
    }
    ':' if next == '=' => {
      cx.expect = Nothing
      op(at + 2, Other)
    }
    ':' => punct(at + 1, Start)
    // A pointer type is written `*T`: after a name it follows a space
    // (`p *T`), while `a * b` and `a*b` multiply.
    '*' if !(next is (' ' | '\t' | 0)) &&
      (
        cx.prev is TypeNext ||
        (cx.prev is Name && at > 0 && line[at - 1] is (' ' | '\t')) ||
        (cx.expect == Receiver && cx.prev is Start)
      ) => op(at + 1, TypeNext)
    '<' if next == '-' => op(at + 2, Other)
    '+'
    | '-'
    | '*'
    | '/'
    | '%'
    | '='
    | '<'
    | '>'
    | '!'
    | '&'
    | '|'
    | '^'
    | '~' => {
      if cx.expect != Receiver {
        cx.expect = Nothing
      }
      op(at + 1, Other)
    }
    _ => {
      let end = if c.is_leading_surrogate() && at + 1 < n {
        at + 2
      } else {
        at + 1
      }
      punct(end, Other)
    }
  }
}
