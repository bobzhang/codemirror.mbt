///|
/// Swift as a `Mode[State]`. Block comments nest and `"""` strings span
/// lines, so the state between lines is the comment depth or the open
/// multi-line string with its raw `#` count.
///
/// Within a line the mode colors what the line shows: the name after
/// `func`, `let`, `var` and the type keywords is a declaration, `name(` and
/// `name {` are calls, `Name(` builds a type, a name after `.` is a member,
/// `\(...)` interpolates code into a string, and `@attribute` and
/// `#directive` are meta.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("swift", initial=Code, tokenize_line~)
}

///|
/// The Swift mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What a line leaves open for the next one.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside block comments nested this deep; whether the outer one is a
  /// doc comment.
  Comment(Int32, Bool)
  /// Inside a `"""` string with this many `#`.
  Text(Int32)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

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
/// Lexical modes within one line, innermost last.
priv enum Frame {
  Code
  /// Code inside `\(...)`.
  Interpolated
  /// A `(` opened inside an interpolation.
  Paren
  Comment(Int32, Bool)
  /// A string: its `#` count, and whether it is a `"""` string.
  Text(Int32, Bool)
}

///|
#derive(Eq)
priv enum Expect {
  Nothing
  FunctionName
  TypeName
  BindingName
  Path
}

///|
priv enum Prev {
  Start
  Other
  /// A name or a type: `<` right after it may open type arguments.
  Name
  Keyword
  Dot
}

///|
priv struct Cx {
  mut expect : Expect
  mut prev : Prev
  mut generic : Int32
  /// In the condition of `if`, `while`, `guard`, `for` or `switch`, where
  /// `name {` opens the body rather than a trailing closure.
  mut condition : Bool
}

///|
fn word_kind(word : StringView) -> (@syntax.Tag, Expect)? {
  match word {
    "func" => Some((keyword, FunctionName))
    "class"
    | "struct"
    | "enum"
    | "protocol"
    | "extension"
    | "actor"
    | "typealias"
    | "associatedtype"
    | "precedencegroup" => Some((keyword, TypeName))
    "let" | "var" => Some((keyword, BindingName))
    "import" => Some((keyword, Path))
    "open"
    | "public"
    | "internal"
    | "fileprivate"
    | "private"
    | "package"
    | "deinit"
    | "init"
    | "new"
    | "override"
    | "subscript"
    | "super"
    | "convenience"
    | "dynamic"
    | "final"
    | "indirect"
    | "lazy"
    | "required"
    | "static"
    | "unowned"
    | "weak"
    | "as"
    | "is"
    | "break"
    | "case"
    | "continue"
    | "default"
    | "else"
    | "fallthrough"
    | "for"
    | "guard"
    | "if"
    | "in"
    | "repeat"
    | "switch"
    | "where"
    | "while"
    | "defer"
    | "return"
    | "inout"
    | "mutating"
    | "nonmutating"
    | "isolated"
    | "nonisolated"
    | "catch"
    | "do"
    | "rethrows"
    | "throw"
    | "throws"
    | "async"
    | "await"
    | "try"
    | "didSet"
    | "get"
    | "set"
    | "willSet"
    | "operator"
    | "infix"
    | "prefix"
    | "postfix"
    | "some"
    | "any"
    | "consume"
    | "borrowing"
    | "consuming"
    | "macro"
    | "true"
    | "false"
    | "nil"
    | "_" => Some((keyword, Nothing))
    "self" => Some((variable.add(Builtin), Nothing))
    "Self"
    | "Any"
    | "AnyObject"
    | "Array"
    | "Bool"
    | "Character"
    | "Dictionary"
    | "Double"
    | "Error"
    | "Float"
    | "Int"
    | "Int8"
    | "Int16"
    | "Int32"
    | "Int64"
    | "Never"
    | "Optional"
    | "Result"
    | "Set"
    | "String"
    | "Substring"
    | "UInt"
    | "UInt8"
    | "UInt16"
    | "UInt32"
    | "UInt64"
    | "Void" => Some((type_.add(Builtin), Nothing))
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let stack : Array[Frame] = [Code]
  match state {
    Code => ()
    Comment(depth, doc) => stack.push(Comment(depth, doc))
    Text(hashes) => stack.push(Text(hashes, true))
  }
  let cx : Cx = { expect: Nothing, prev: Start, generic: 0, condition: false, }
  let n = line.length()
  let mut at = 0
  while at < n {
    at = match stack.last() {
      Some(Comment(depth, doc)) =>
        block_comment(line, at, depth, doc, stack, sink)
      Some(Text(hashes, multiline)) =>
        text(line, at, hashes, multiline, stack, sink)
      _ => code(line, at, stack, cx, sink)
    }
  }
  // A line that ends inside an interpolation resumes the string around it,
  // even inside a comment there: the string is what the next lines need.
  for frame in stack {
    if frame is Text(hashes, true) {
      return Text(hashes)
    }
  }
  match stack.last() {
    Some(Comment(depth, doc)) => Comment(depth, doc)
    _ => Code
  }
}

///|
fn block_comment(
  line : StringView,
  at : Int32,
  depth : Int32,
  doc : Bool,
  stack : Array[Frame],
  sink : @syntax.TokenSink,
) -> Int32 {
  let tag = if doc { doc_comment } else { comment }
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i + 1 < n {
    if line[i] == '*' && line[i + 1] == '/' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, tag)
        ignore(stack.pop())
        return i
      }
    } else if line[i] == '/' && line[i + 1] == '*' {
      depth += 1
      i += 2
    } else {
      i += 1
    }
  }
  sink.push(at, n, tag)
  stack[stack.length() - 1] = Comment(depth, doc)
  n
}

///|
fn hashes_at(line : StringView, from : Int32, count : Int32) -> Bool {
  for k in 0..<count {
    if from + k >= line.length() || line[from + k] != '#' {
      return false
    }
  }
  true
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
fn text(
  line : StringView,
  at : Int32,
  hashes : Int32,
  multiline : Bool,
  stack : Array[Frame],
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let quotes = if multiline { "\"\"\"" } else { "\"" }
  for i = at; i < n; {
    if starts(line, i, quotes) && hashes_at(line, i + quotes.length(), hashes) {
      let end = i + quotes.length() + hashes
      sink.push(at, end, string)
      ignore(stack.pop())
      return end
    }
    if line[i] == '\\' && hashes_at(line, i + 1, hashes) {
      let e = i + 1 + hashes
      if e < n {
        sink.push(at, i, string)
        if line[e] == '(' {
          sink.push(i, e + 1, escape)
          stack.push(Interpolated)
          return e + 1
        }
        let end = escape_end(line, e)
        sink.push(i, end, escape)
        return end
      }
    }
    continue i + 1
  }
  sink.push(at, n, string)
  // A one-line string ends with the line.
  if !multiline {
    ignore(stack.pop())
  }
  n
}

///|
/// The end of an escape whose character after `\` is at `e`.
fn escape_end(line : StringView, e : Int32) -> Int32 {
  let n = line.length()
  if line[e] == 'u' && e + 1 < n && line[e + 1] == '{' {
    let mut j = e + 2
    while j < n &&
          j < e + 10 &&
          line[j] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
      j += 1
    }
    return if j < n && line[j] == '}' { j + 1 } else { j }
  }
  if line[e].is_leading_surrogate() && e + 1 < n {
    e + 2
  } else {
    e + 1
  }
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
fn is_pascal(word : StringView) -> Bool {
  guard word[0] is ('A'..<='Z') else { return false }
  if word.length() == 1 {
    return true
  }
  for c in word {
    if c is ('a'..<='z') {
      return true
    }
  }
  false
}

///|
fn is_all_caps(word : StringView) -> Bool {
  let mut letters = 0
  for c in word {
    match c {
      'A'..<='Z' => letters += 1
      '0'..<='9' | '_' => ()
      _ => return false
    }
  }
  letters >= 2
}

///|
fn generic_end(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut depth = 1
  for i = from; i < n; i = i + 1 {
    match line[i] {
      '<' => depth += 1
      '>' => {
        depth -= 1
        if depth == 0 {
          return Some(i + 1)
        }
      }
      'a'..<='z'
      | 'A'..<='Z'
      | '0'..<='9'
      | '_'
      | ' '
      | ','
      | '.'
      | ':'
      | '?'
      | '!'
      | '['
      | ']' => ()
      '&' | '=' if i + 1 < n && line[i + 1] != line[i] => ()
      _ => return None
    }
  }
  None
}

///|
fn number_end(line : StringView, at : Int32) -> Int32 {
  let length = lexmatch line[at:] with longest {
    (
      re"^(?:0[xX][0-9a-fA-F_]+(?:\.[0-9a-fA-F_]+)?(?:[pP][+\-]?[0-9_]+)?|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)" as s,
      after=_,
    ) => s.length()
    _ => 1
  }
  at + length
}

///|
fn settle(cx : Cx) -> Unit {
  if cx.generic == 0 {
    cx.expect = Nothing
  }
}

///|
fn code(
  line : StringView,
  at : Int32,
  stack : Array[Frame],
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let c = line[at]
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  if c is (' ' | '\t') {
    return skip_spaces(line, at + 1)
  }
  if c == '/' && next == '/' {
    let doc = starts(line, at, "///") && !starts(line, at, "////")
    sink.push(at, n, if doc { doc_comment } else { comment })
    return n
  }
  if c == '/' && next == '*' {
    let doc = starts(line, at, "/**") &&
      !(at + 3 < n && line[at + 3] is ('*' | '/'))
    sink.push(at, at + 2, if doc { doc_comment } else { comment })
    stack.push(Comment(1, doc))
    return at + 2
  }
  // Strings: "", """, #"..."#.
  let mut q = at
  while q < n && line[q] == '#' {
    q += 1
  }
  if q < n && line[q] == '"' {
    let hashes = q - at
    let multiline = starts(line, q, "\"\"\"")
    let end = if multiline { q + 3 } else { q + 1 }
    sink.push(at, end, string)
    stack.push(Text(hashes, multiline))
    settle(cx)
    cx.prev = Other
    return end
  }
  // #if, #available, #selector.
  if c == '#' && is_word_start(next) {
    let end = word_end(line, at + 1)
    sink.push(at, end, meta)
    cx.prev = Other
    return end
  }
  // Attributes: @available, @MainActor.
  if c == '@' && is_word_start(next) {
    let end = word_end(line, at + 1)
    sink.push(at, end, meta)
    cx.prev = Start
    return end
  }
  if c is ('0'..<='9') {
    let end = number_end(line, at)
    sink.push(at, end, number)
    settle(cx)
    cx.prev = Other
    return end
  }
  if is_word_start(c) || (c == '$' && next != 0 && is_word_part(next)) {
    let end = word_end(line, at + 1)
    return word(line, at, end, cx, sink)
  }
  if c == '`' {
    let mut j = at + 1
    while j < n && line[j] != '`' {
      j += 1
    }
    if j < n && j > at + 1 {
      sink.push(at, j + 1, variable)
      cx.prev = Name
      return j + 1
    }
  }
  symbol(line, at, stack, cx, sink)
}

///|
fn word(
  line : StringView,
  at : Int32,
  end : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let word = line[at:end]
  let rest = line[end:]
  let after_dot = cx.prev is Dot
  if !after_dot &&
    word_kind(word) is Some((tag, next)) &&
    // `enum Result`: a declaration may reuse a built-in name.
    !(tag != keyword && cx.expect is (FunctionName | TypeName | BindingName)) {
    sink.push(at, end, tag)
    if word is ("if" | "while" | "guard" | "for" | "switch") {
      cx.condition = true
    }
    if next != Nothing {
      cx.expect = next
    } else if tag != keyword || cx.expect != BindingName {
      settle(cx)
    }
    cx.prev = if tag == keyword { Keyword } else { Name }
    return end
  }
  let i = skip_spaces(rest, 0)
  let call = i < rest.length() &&
    (rest[i] == '(' || (rest[i] == '{' && !cx.condition))
  let tag = match cx.expect {
    Path => meta
    FunctionName => {
      cx.expect = Nothing
      function.add(Declaration)
    }
    TypeName => {
      cx.expect = Nothing
      type_.add(Declaration)
    }
    BindingName => {
      cx.expect = Nothing
      variable.add(Declaration)
    }
    Nothing =>
      if cx.generic > 0 {
        type_
      } else if call {
        if is_pascal(word) && !after_dot {
          type_
        } else {
          function
        }
      } else if after_dot {
        property
      } else if is_pascal(word) {
        type_
      } else {
        variable
      }
  }
  let tag = if tag.token_type() is (Variable | Property) && is_all_caps(word) {
    tag.add(Readonly)
  } else {
    tag
  }
  sink.push(at, end, tag)
  cx.prev = if tag.token_type() is (Function | Meta) && !tag.has(Declaration) {
    Other
  } else {
    Name
  }
  end
}

///|
fn symbol(
  line : StringView,
  at : Int32,
  stack : Array[Frame],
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

  fn op(end : Int32) {
    sink.push(at, end, operator)
    settle(cx)
    cx.prev = Other
    end
  }

  match c {
    '(' => {
      if stack.last() is Some(Interpolated | Paren) {
        stack.push(Paren)
      }
      settle(cx)
      punct(at + 1, Start)
    }
    ')' => {
      match stack.last() {
        Some(Interpolated) => {
          sink.push(at, at + 1, escape)
          ignore(stack.pop())
          cx.prev = Other
          return at + 1
        }
        Some(Paren) => ignore(stack.pop())
        _ => ()
      }
      settle(cx)
      punct(at + 1, Name)
    }
    '.' if starts(line, at, "...") || starts(line, at, "..<") => op(at + 3)
    '.' => {
      settle(cx)
      punct(at + 1, Dot)
    }
    '<' if cx.generic > 0 ||
      (
        cx.prev is Name &&
        at > 0 &&
        is_word_part(line[at - 1]) &&
        generic_end(line, at + 1) is Some(_)
      ) => {
      cx.generic += 1
      punct(at + 1, Other)
    }
    '>' if cx.generic > 0 => {
      cx.generic -= 1
      punct(at + 1, Name)
    }
    '-' if next == '>' => op(at + 2)
    ',' | ':' => {
      settle(cx)
      punct(at + 1, Start)
    }
    '[' | ']' | '{' | '}' | ';' => {
      if c == '{' {
        cx.condition = false
      }
      settle(cx)
      punct(at + 1, if c == ']' { Name } else { Start })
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
    | '&'
    | '|'
    | '^'
    | '~'
    | '?' => op(at + 1)
    _ => {
      settle(cx)
      let end = if c.is_leading_surrogate() && at + 1 < n {
        at + 2
      } else {
        at + 1
      }
      punct(end, Other)
    }
  }
}
