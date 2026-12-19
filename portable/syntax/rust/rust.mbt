///|
/// Rust as a `Mode[State]`. Block comments nest and strings span lines, so
/// the state between lines is the comment depth or the open string.
///
/// Within a line the mode colors what the line shows: the name after `fn`,
/// `struct`, `enum`, `trait`, `type`, `let`, `const` and `static` is a
/// declaration, `name(` and `name!` are calls, a name after `.` is a field
/// or method, `path::` qualifiers are meta, `PascalCase` names are types,
/// `'a` is a lifetime and `#[...]` is an attribute.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("rust", initial=Code, tokenize_line~)
}

///|
/// The Rust mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What a line leaves open for the next one.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside block comments nested this deep; whether the outer one is a
  /// doc comment.
  Comment(Int32, Bool)
  /// Inside a string: `-1` for an ordinary string, otherwise a raw string
  /// closed by `"` and this many `#`.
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
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
/// What the next name means, from the keyword before it.
#derive(Eq)
priv enum Expect {
  Nothing
  FunctionName
  TypeName
  /// After `let` or `let mut`.
  BindingName
  /// After `const` or `static`.
  ConstantName
  /// After `mod`.
  ModuleName
}

///|
/// The previous significant token, as far as the next name cares.
priv enum Prev {
  Start
  Other
  /// A name or a type: `<` after it may open type arguments.
  Name
  Keyword
  /// `.`: the next name is a field or method.
  Dot
}

///|
priv struct Cx {
  mut expect : Expect
  mut prev : Prev
  /// Depth of `<...>` type arguments.
  mut generic : Int32
  /// Bracket depth inside `#[...]`, or 0 outside an attribute.
  mut attribute : Int32
}

///|
fn word_kind(word : StringView) -> (@syntax.Tag, Expect)? {
  match word {
    "fn" => Some((keyword, FunctionName))
    "struct" | "enum" | "union" | "trait" | "type" => Some((keyword, TypeName))
    "let" => Some((keyword, BindingName))
    "const" | "static" => Some((keyword, ConstantName))
    "mod" => Some((keyword, ModuleName))
    "as"
    | "async"
    | "await"
    | "break"
    | "continue"
    | "crate"
    | "dyn"
    | "else"
    | "extern"
    | "for"
    | "if"
    | "impl"
    | "in"
    | "loop"
    | "match"
    | "move"
    | "mut"
    | "pub"
    | "ref"
    | "return"
    | "super"
    | "unsafe"
    | "use"
    | "where"
    | "while"
    | "yield"
    | "true"
    | "false"
    | "abstract"
    | "become"
    | "box"
    | "do"
    | "final"
    | "gen"
    | "macro"
    | "macro_rules"
    | "override"
    | "priv"
    | "try"
    | "typeof"
    | "unsized"
    | "virtual"
    | "_" => Some((keyword, Nothing))
    "self" => Some((variable.add(Builtin), Nothing))
    "Self"
    | "bool"
    | "char"
    | "str"
    | "i8"
    | "i16"
    | "i32"
    | "i64"
    | "i128"
    | "isize"
    | "u8"
    | "u16"
    | "u32"
    | "u64"
    | "u128"
    | "usize"
    | "f16"
    | "f32"
    | "f64"
    | "f128"
    | "Option"
    | "Result"
    | "Vec"
    | "String"
    | "Box"
    | "Some"
    | "None"
    | "Ok"
    | "Err" => Some((builtin_type, Nothing))
    _ => None
  }
}

///|
/// Macros from the standard library.
fn is_builtin_macro(word : StringView) -> Bool {
  word
  is ("println"
  | "print"
  | "eprintln"
  | "eprint"
  | "format"
  | "format_args"
  | "write"
  | "writeln"
  | "vec"
  | "panic"
  | "assert"
  | "assert_eq"
  | "assert_ne"
  | "debug_assert"
  | "debug_assert_eq"
  | "debug_assert_ne"
  | "todo"
  | "unimplemented"
  | "unreachable"
  | "matches"
  | "dbg"
  | "cfg"
  | "env"
  | "concat"
  | "stringify"
  | "include"
  | "include_str"
  | "include_bytes"
  | "line"
  | "column"
  | "file"
  | "module_path"
  | "compile_error"
  | "macro_rules")
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let cx : Cx = { expect: Nothing, prev: Start, generic: 0, attribute: 0, }
  let mut state = state
  let mut at = 0
  while at < n {
    match state {
      Comment(depth, doc) => {
        let (end, next) = block_comment(line, at, depth, doc, sink)
        at = end
        state = next
      }
      Text(hashes) => {
        let (end, closed) = string_body(line, at, hashes, sink)
        at = end
        if closed {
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
fn block_comment(
  line : StringView,
  at : Int32,
  depth : Int32,
  doc : Bool,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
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
        return (i, Code)
      }
    } else if line[i] == '/' && line[i + 1] == '*' {
      depth += 1
      i += 2
    } else {
      i += 1
    }
  }
  sink.push(at, n, tag)
  (n, Comment(depth, doc))
}

///|
/// The body of a string from `at`: returns where the token ends and
/// whether the string closed there.
fn string_body(
  line : StringView,
  at : Int32,
  hashes : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  for i = at; i < n; {
    let c = line[i]
    if c == '"' && closes(line, i + 1, hashes) {
      let end = i + 1 + (if hashes > 0 { hashes } else { 0 })
      sink.push(at, end, string)
      return (end, true)
    }
    if c == '\\' && hashes < 0 {
      sink.push(at, i, string)
      let end = escape_end(line, i)
      sink.push(i, end, escape)
      return (end, false)
    }
    continue i + 1
  }
  sink.push(at, n, string)
  (n, false)
}

///|
fn closes(line : StringView, from : Int32, hashes : Int32) -> Bool {
  for k in 0..<hashes {
    if from + k >= line.length() || line[from + k] != '#' {
      return false
    }
  }
  true
}

///|
fn escape_end(line : StringView, i : Int32) -> Int32 {
  let n = line.length()
  guard i + 1 < n else { return n }
  match line[i + 1] {
    'u' if i + 2 < n && line[i + 2] == '{' => {
      let j = hex_end(line, i + 3, i + 9)
      if j < n && line[j] == '}' {
        j + 1
      } else {
        j
      }
    }
    'x' => hex_end(line, i + 2, i + 4)
    c if c.is_leading_surrogate() && i + 2 < n => i + 3
    _ => i + 2
  }
}

///|
/// The end of a run of hex digits from `from`, at most up to `limit`.
fn hex_end(line : StringView, from : Int32, limit : Int32) -> Int32 {
  let mut j = from
  while j < line.length() &&
        j < limit &&
        line[j] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F' | '_') {
    j += 1
  }
  j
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
/// After `<` at `from - 1`, the end of its matching `>` when the text
/// between can only be type arguments.
fn generic_end(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut depth = 1
  for i = from; i < n; i = i + 1 {
    match line[i] {
      '<' => depth += 1
      '>' if i > 0 && line[i - 1] == '-' => ()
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
      | ':'
      | '\''
      | '('
      | ')'
      | '['
      | ']'
      | '+'
      | '*'
      | ';' => ()
      '&' | '=' | '-' if i + 1 < n && line[i + 1] != line[i] => ()
      _ => return None
    }
  }
  None
}

///|
/// A character literal at `at` (after an optional `b`): its end.
fn character_end(line : StringView, at : Int32) -> Int32? {
  let n = line.length()
  let body = at + 1
  guard body < n else { return None }
  if line[body] == '\\' {
    let end = escape_end(line, body)
    return if end < n && line[end] == '\'' { Some(end + 1) } else { None }
  }
  let close = if line[body].is_leading_surrogate() {
    body + 2
  } else {
    body + 1
  }
  if line[body] != '\'' && close < n && line[close] == '\'' {
    Some(close + 1)
  } else {
    None
  }
}

///|
fn number_end(line : StringView, at : Int32) -> Int32 {
  let view = line[at:]
  let length = lexmatch view with longest {
    (
      re"^(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)(?:[iuf](?:8|16|32|64|128|size))?" as s,
      after=_,
    ) => s.length()
    _ => 1
  }
  // `1.` is a float unless a range, a method or a field follows.
  let end = at + length
  if end < line.length() &&
    line[end] == '.' &&
    !(end + 1 < line.length() &&
    (line[end + 1] == '.' || is_word_start(line[end + 1]))) &&
    !view[:length].contains_char('.') {
    return end + 1
  }
  end
}

///|
/// One token of code at `at`. Returns its end and the state after it.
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
    let doc = (starts(line, at, "///") && !starts(line, at, "////")) ||
      starts(line, at, "//!")
    sink.push(at, n, if doc { doc_comment } else { comment })
    return (n, Code)
  }
  if c == '/' && next == '*' {
    let doc = (
        starts(line, at, "/**") && !(at + 3 < n && line[at + 3] is ('*' | '/'))
      ) ||
      starts(line, at, "/*!")
    let tag = if doc { doc_comment } else { comment }
    sink.push(at, at + 2, tag)
    return (at + 2, Comment(1, doc))
  }
  // Strings: "", b"", c"", r#""#, br"", cr"".
  let mut p = at
  if c is ('b' | 'c') && next is ('"' | 'r') {
    p += 1
  }
  if line[p] == 'r' && p + 1 < n && line[p + 1] is ('"' | '#') {
    let mut q = p + 1
    while q < n && line[q] == '#' {
      q += 1
    }
    if q < n && line[q] == '"' {
      sink.push(at, q + 1, string)
      settle(cx)
      cx.prev = Other
      return (q + 1, Text(q - p - 1))
    }
  } else if line[p] == '"' {
    sink.push(at, p + 1, string)
    settle(cx)
    cx.prev = Other
    return (p + 1, Text(-1))
  }
  // Characters and lifetimes.
  if c == '\'' || (c == 'b' && next == '\'') {
    let q = if c == 'b' { at + 1 } else { at }
    if character_end(line, q) is Some(end) {
      let body = q + 1
      if line[body] == '\\' {
        let close = end - 1
        sink.push(at, body, string)
        sink.push(body, close, escape)
        sink.push(close, end, string)
      } else {
        sink.push(at, end, string)
      }
      settle(cx)
      cx.prev = Other
      return (end, Code)
    }
    if c == '\'' && next != 0 && is_word_start(next) {
      let end = word_end(line, at + 1)
      sink.push(at, end, type_)
      cx.prev = Name
      return (end, Code)
    }
  }
  // Attributes: #[...] and #![...].
  if c == '#' &&
    (next == '[' || (next == '!' && at + 2 < n && line[at + 2] == '[')) {
    let open = if next == '[' { at + 2 } else { at + 3 }
    let name_end = word_end(line, open)
    sink.push(at, name_end, meta)
    cx.attribute = 1
    cx.prev = Other
    return (name_end, Code)
  }
  if c is ('0'..<='9') {
    let end = number_end(line, at)
    sink.push(at, end, number)
    settle(cx)
    cx.prev = Other
    return (end, Code)
  }
  if is_word_start(c) {
    let start = if c == 'r' &&
      next == '#' &&
      at + 2 < n &&
      is_word_start(line[at + 2]) {
      at + 2
    } else {
      at
    }
    let end = word_end(line, start)
    return (word(line, at, start, end, cx, sink), Code)
  }
  (symbol(line, at, cx, sink), Code)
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
fn settle(cx : Cx) -> Unit {
  if cx.generic == 0 {
    cx.expect = Nothing
  }
}

///|
fn word(
  line : StringView,
  at : Int32,
  start : Int32,
  end : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let word = line[start:end]
  let rest = line[end:]
  let after_dot = cx.prev is Dot
  let raw = start > at
  // A tuple field or method after `.` is never a keyword.
  if !after_dot && !raw && word_kind(word) is Some((tag, next)) {
    sink.push(at, end, tag)
    if next != Nothing {
      cx.expect = next
    } else if !(word == "mut" && cx.expect == BindingName) {
      settle(cx)
    }
    cx.prev = if tag == keyword { Keyword } else { Name }
    return end
  }
  // Macros: name!(...), name![...], name!{...}.
  if rest is ['!', '(' | '[' | '{' | ' ', ..] || (rest is ['!'] && !after_dot) {
    let tag = if is_builtin_macro(word) {
      function.add(Builtin)
    } else {
      function
    }
    sink.push(at, end + 1, tag)
    settle(cx)
    cx.prev = Other
    return end + 1
  }
  let tag = match cx.expect {
    FunctionName => function.add(Declaration)
    TypeName => type_.add(Declaration)
    BindingName => variable.add(Declaration)
    ConstantName => variable.add(Declaration).add(Readonly)
    ModuleName => meta
    Nothing => reference(word, rest, after_dot)
  }
  sink.push(at, end, tag)
  // The name took what was expected, also inside `<...>`: `<const N: usize, T>`.
  cx.expect = Nothing
  // `<` right after a declared function name opens its type parameters.
  cx.prev = if tag.token_type() is (Function | Meta) && !tag.has(Declaration) {
    Other
  } else {
    Name
  }
  end
}

///|
fn reference(
  word : StringView,
  rest : StringView,
  after_dot : Bool,
) -> @syntax.Tag {
  // A turbofish call: name::<T>(.
  if starts(rest, 0, "::<") &&
    generic_end(rest, 3) is Some(close) &&
    close < rest.length() &&
    rest[close] == '(' {
    return function
  }
  // `path::` qualifiers: a module, or a type before an associated item.
  if rest is [':', ':', ..] {
    return if is_pascal(word) { type_ } else { meta }
  }
  let i = skip_spaces(rest, 0)
  if i < rest.length() && rest[i] == '(' {
    return if is_pascal(word) && !after_dot { type_ } else { function }
  }
  if after_dot {
    return if is_all_caps(word) { property.add(Readonly) } else { property }
  }
  if is_pascal(word) {
    return type_
  }
  if is_all_caps(word) {
    return variable.add(Readonly)
  }
  variable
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

  fn op(end : Int32) {
    sink.push(at, end, operator)
    settle(cx)
    cx.prev = Other
    end
  }

  match c {
    '[' if cx.attribute > 0 => {
      cx.attribute += 1
      punct(at + 1, Other)
    }
    ']' if cx.attribute > 0 => {
      cx.attribute -= 1
      if cx.attribute == 0 {
        sink.push(at, at + 1, meta)
        cx.prev = Other
        return at + 1
      }
      punct(at + 1, Other)
    }
    ':' if next == ':' => punct(at + 2, cx.prev)
    '.' if starts(line, at, "..=") || starts(line, at, "...") => op(at + 3)
    '.' if next == '.' => op(at + 2)
    '.' => {
      settle(cx)
      // A tuple field: t.0.
      if next is ('0'..<='9') {
        sink.push(at, at + 1, punctuation)
        let mut j = at + 1
        while j < n && line[j] is ('0'..<='9') {
          j += 1
        }
        sink.push(at + 1, j, number)
        cx.prev = Other
        return j
      }
      punct(at + 1, Dot)
    }
    '<' if cx.generic > 0 ||
      (
        (
          cx.prev is Keyword ||
          (cx.prev is Name && at > 0 && is_word_part(line[at - 1])) ||
          starts(line[:at], at - 2, "::")
        ) &&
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
    '=' if next == '>' => op(at + 2)
    '(' | ')' | '[' | ']' | '{' | '}' | ',' | ';' | ':' => {
      if !(c is (',' | ':') && cx.generic > 0) {
        settle(cx)
      }
      punct(at + 1, if c is (')' | ']') { Name } else { Start })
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
    | '?'
    | '~'
    | '@' => op(at + 1)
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
