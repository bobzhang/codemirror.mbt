///|
/// Julia as a `Mode[State]`. A nested `#= =#` comment and every kind of
/// string can span lines; the state says which is open.
///
/// Within a line: `$name` and `$(expr)` interpolate into strings and
/// commands, the inner expression highlighted as code; the name after
/// `function` or `macro` is a function declaration and the name after
/// `struct`, `abstract type` and the like a type declaration; a name
/// before `(` is a call, a name after `.` a field and `Module.` a
/// qualifier; capitalized names are types; `@macro` is meta; `:symbol` is
/// a read-only variable, while `:` after a value is the range operator and
/// `'` after a value is the adjoint operator.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("julia", initial=Code, tokenize_line~)
}

///|
/// The Julia mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `#= =#` comment, this many levels deep.
  Comment(Int32)
  /// Inside a string or command.
  Text(Text)
}

///|
/// A kind of string.
#derive(Eq, Hash, Debug)
priv struct Text {
  /// Closed by three delimiters.
  triple : Bool
  /// A `` ` `` command rather than a `"` string.
  command : Bool
  /// A string macro such as `raw"..."` or `r"..."`: no escapes and no
  /// interpolation.
  raw : Bool
  /// A `r"..."` regular expression.
  regex : Bool
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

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
/// Scan a `#= =#` comment from `at`, `depth` levels deep.
fn block(
  line : StringView,
  at : Int32,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '#' && i + 1 < n && line[i + 1] == '=' {
      depth += 1
      i += 2
    } else if line[i] == '=' && i + 1 < n && line[i + 1] == '#' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, comment)
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, comment)
  (n, Comment(depth))
}

///|
/// Where the parenthesis that closes one opened just before `at` is, on
/// this line.
fn closing_paren(line : StringView, at : Int32) -> Int32? {
  let n = line.length()
  let mut depth = 1
  let mut i = at
  while i < n {
    match line[i] {
      '(' => depth += 1
      ')' => {
        depth -= 1
        if depth == 0 {
          return Some(i)
        }
      }
      '"' => {
        // Skip a nested string.
        i += 1
        while i < n && line[i] != '"' {
          if line[i] == '\\' {
            i += 1
          }
          i += 1
        }
      }
      _ => ()
    }
    i += 1
  }
  None
}

///|
/// Scan string contents of `text` from `at`. Returns where the code resumes
/// and whether the string closed.
fn quoted(
  line : StringView,
  at : Int32,
  text : Text,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let tag = if text.regex { regexp } else { string }
  let delimiter : UInt16 = if text.command { '`' } else { '"' }
  let size = if text.triple { 3 } else { 1 }
  let n = line.length()
  let mut i = at
  while i < n {
    let c = line[i]
    if c == '\\' && i + 1 < n {
      // A raw string keeps its backslashes, but `\"` still escapes a quote
      // and `\\` a backslash, so `raw"a\\"` closes.
      if !text.raw || line[i + 1] == delimiter || line[i + 1] == '\\' {
        sink.push(i, i + 2, if text.raw { tag } else { escape })
        i += 2
        continue
      }
    }
    if c == '$' && !text.raw && i + 1 < n {
      if line[i + 1] == '(' {
        if closing_paren(line, i + 2) is Some(close) {
          sink.push(i, i + 2, escape)
          // The expression ends at `close`: a comment or string left open
          // inside it ends there too.
          ignore(code(line[:close], i + 2, close, sink))
          sink.push(close, close + 1, escape)
          i = close + 1
          continue
        }
      } else if line[i + 1] is ('a'..<='z' | 'A'..<='Z' | '_') {
        let mut j = i + 2
        while j < n &&
              line[j] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '!') {
          j += 1
        }
        sink.push(i, i + 1, escape)
        sink.push(i + 1, j, variable)
        i = j
        continue
      }
    }
    if c == delimiter &&
      (
        size == 1 ||
        line[i:].has_prefix(if text.command { "```" } else { "\"\"\"" })
      ) {
      sink.push(i, i + size, tag)
      return (i + size, true)
    }
    sink.push(i, i + 1, tag)
    i += 1
  }
  (n, false)
}

///|
fn keyword_word(word : StringView) -> Bool {
  word
  is ("if"
  | "else"
  | "elseif"
  | "while"
  | "for"
  | "begin"
  | "let"
  | "end"
  | "do"
  | "try"
  | "catch"
  | "finally"
  | "return"
  | "break"
  | "continue"
  | "global"
  | "local"
  | "const"
  | "export"
  | "public"
  | "import"
  | "using"
  | "function"
  | "where"
  | "macro"
  | "module"
  | "baremodule"
  | "struct"
  | "mutable"
  | "abstract"
  | "primitive"
  | "type"
  | "quote"
  | "outer"
  | "true"
  | "false")
}

///|
fn builtin_type(word : StringView) -> Bool {
  word
  is ("Any"
  | "Nothing"
  | "Missing"
  | "Bool"
  | "Char"
  | "String"
  | "Symbol"
  | "Int"
  | "Int8"
  | "Int16"
  | "Int32"
  | "Int64"
  | "Int128"
  | "UInt"
  | "UInt8"
  | "UInt16"
  | "UInt32"
  | "UInt64"
  | "UInt128"
  | "Float16"
  | "Float32"
  | "Float64"
  | "BigInt"
  | "BigFloat"
  | "Complex"
  | "Rational"
  | "Number"
  | "Real"
  | "Integer"
  | "AbstractFloat"
  | "AbstractString"
  | "Array"
  | "Vector"
  | "Matrix"
  | "AbstractArray"
  | "AbstractVector"
  | "AbstractMatrix"
  | "Tuple"
  | "NamedTuple"
  | "Dict"
  | "Set"
  | "Pair"
  | "Function"
  | "Type"
  | "Union"
  | "DataType"
  | "Exception")
}

///|
fn builtin_constant(word : StringView) -> Bool {
  word is ("nothing" | "missing" | "NaN" | "Inf" | "pi" | "im" | "ℯ" | "π")
}

///|
/// Whether a name precedes a call: `f(`, or `f.(` for broadcasting.
fn is_call(rest : StringView) -> Bool {
  rest is (['(', ..] | ['.', '(', ..])
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Comment(depth) =>
      match block(line, 0, depth, sink) {
        (end, Code) => end
        (_, next) => return next
      }
    Text(text) =>
      match quoted(line, 0, text, sink) {
        (end, true) => end
        _ => return state
      }
  }
  code(line, start, line.length(), sink)
}

///|
/// What the keyword before the next name declares.
#derive(Eq)
priv enum Expect {
  Nothing
  FunctionName
  TypeName
}

///|
/// Tokenize code from `start` to `stop`, a whole line or an interpolated
/// expression. Returns the state after it.
fn code(
  line : StringView,
  start : Int32,
  stop : Int32,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  // The token before ends a value: `:` and `'` after it are operators.
  let mut value = false
  for at = start, view = line[start:stop] {
    let after_value = value
    value = false
    lexmatch view with longest {
      re"^$" => break
      // White space ends a value: `a :b` is a symbol.
      (re"^[ \t\v\f]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#=", after=_) => {
        let (end, next) = block(line, at, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:stop]
      }
      (re"^#(?:[^=].*)?", after=_) => {
        sink.push(at, stop, comment)
        break
      }
      (re"^(?:[a-zA-Z_][a-zA-Z0-9_]*)?(?:\"\"\"|\"|```|`)" as s, after=_) => {
        let mut delimiters = 0
        while delimiters < s.length() &&
              s[s.length() - 1 - delimiters] is ('"' | '`') {
          delimiters += 1
        }
        let prefix = s[:s.length() - delimiters]
        let text = Text::{
          triple: delimiters == 3,
          command: s.has_suffix("`"),
          raw: prefix != "" && prefix != "b",
          regex: prefix == "r",
        }
        let tag = if text.regex { regexp } else { string }
        if prefix != "" {
          sink.push(at, at + prefix.length(), meta)
        }
        sink.push(at + prefix.length(), at + s.length(), tag)
        let (end, closed) = quoted(line, at + s.length(), text, sink)
        guard closed else { return Text(text) }
        value = true
        continue end, line[end:stop]
      }
      (re"^'", after=rest) => {
        if after_value {
          // The adjoint.
          sink.push(at, at + 1, operator)
          value = true
          continue at + 1, rest
        }
        lexmatch view {
          (
            re"^'(?:\\(?:u[0-9a-fA-F]{1,4}|U[0-9a-fA-F]{1,8}|x[0-9a-fA-F]{1,2}|[0-7]{1,3}|.)|[^\\'])'" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, at + 1, string)
            sink.push(
              at + 1,
              end - 1,
              if s[1] == '\\' {
                escape
              } else {
                string
              },
            )
            sink.push(end - 1, end, string)
            value = true
            continue end, rest
          }
          _ => {
            sink.push(at, at + 1, operator)
            continue at + 1, rest
          }
        }
      }
      (
        re"^(?:0x[0-9a-fA-F_]+|0b[01_]+|0o[0-7_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eEf][+\-]?[0-9]+)?)(?:im)?" as s,
        after=rest,
      ) => {
        // `1.+x` broadcasts: the dot belongs to the operator.
        if s.has_suffix(".") &&
          rest is ['+' | '-' | '*' | '/' | '^' | '=' | '<' | '>', ..] {
          let size = s.length() - 1
          sink.push(at, at + size, number)
          value = true
          continue at + size, view[size:]
        }
        let end = at + s.length()
        sink.push(at, end, number)
        value = true
        continue end, rest
      }
      (
        re"^@[a-zA-Z_][a-zA-Z0-9_!]*(?:\.[a-zA-Z_][a-zA-Z0-9_!]*)*" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (re"^:[a-zA-Z_][a-zA-Z0-9_!]*" as s, after=rest) => {
        if after_value {
          sink.push(at, at + 1, operator)
          continue at + 1, view[1:]
        }
        let end = at + s.length()
        sink.push(at, end, variable.add(Readonly))
        value = true
        continue end, rest
      }
      (
        re"^[a-zA-Z_\u{a1}-\u{ab}\u{ad}-\u{d6}\u{d8}-\u{f6}\u{f8}-\u{218f}\u{2202}\u{2207}\u{2300}-\u{10ffff}][a-zA-Z0-9_!\u{a1}-\u{ab}\u{ad}-\u{d6}\u{d8}-\u{f6}\u{f8}-\u{218f}\u{2202}\u{2207}\u{2300}-\u{10ffff}]*" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        let after_dot = at > 0 &&
          line[at - 1] == '.' &&
          !(at > 1 && line[at - 2] == '.')
        if !after_dot && keyword_word(s) {
          sink.push(at, end, keyword)
          match s {
            "function" | "macro" => expect = FunctionName
            "struct" | "type" | "module" | "baremodule" => expect = TypeName
            "end" => value = true
            _ => if expect != TypeName || s != "mutable" { expect = Nothing }
          }
          continue end, rest
        }
        if !after_dot && s is ("in" | "isa") {
          sink.push(at, end, operator)
          expect = Nothing
          continue end, rest
        }
        let capital = s[0] is ('A'..<='Z')
        // `Module.name`: a qualifier.
        if capital &&
          rest is ['.', c, ..] &&
          c is ('a'..<='z' | 'A'..<='Z' | '_') &&
          expect == Nothing {
          sink.push(at, end + 1, meta)
          continue end + 1, rest[1:]
        }
        let tag = match expect {
          FunctionName => function.add(Declaration)
          TypeName => type_.add(Declaration)
          Nothing =>
            if is_call(rest) {
              function
            } else if after_dot {
              property
            } else if builtin_constant(s) {
              variable.add(Readonly).add(Builtin)
            } else if capital {
              if builtin_type(s) {
                type_.add(Builtin)
              } else {
                type_
              }
            } else {
              variable
            }
        }
        // `function Base.show`: the qualifier keeps the declaration open.
        if !(expect != Nothing && rest is ['.', ..]) {
          expect = Nothing
        }
        sink.push(at, end, tag)
        value = true
        continue end, rest
      }
      (re"^[(\[{]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        expect = Nothing
        continue at + 1, rest
      }
      (re"^[)\]}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        value = true
        continue at + 1, rest
      }
      (re"^[.](?:[a-zA-Z_]|$)", after=_) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, view[1:]
      }
      (re"^[,;]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        expect = Nothing
        continue at + 1, rest
      }
      // Arrows and the Mathematical Operators block, `÷`, `×` and `¬`.
      (
        re"^[+\-*/\\^%<>=!~&|÷×¬.:?$\u{2190}-\u{21ff}\u{2200}-\u{22ff}]+" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        expect = Nothing
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
    }
  }
  Code
}
