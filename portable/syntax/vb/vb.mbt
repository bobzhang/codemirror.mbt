///|
/// Visual Basic .NET as a `Mode[State]`.
///
/// The state between lines is a string left open: VB 14 string literals,
/// plain and interpolated (`$"...{x}..."`), may span lines.
///
/// Keywords are case-insensitive. The name after `Class`, `Module`,
/// `Structure`, `Interface` and `Enum` is a type declaration, after `Sub`
/// and `Function` a function declaration, after `Dim` and `Const` (and
/// each name after a comma) a variable declaration, and a name followed by
/// `As` is a declared variable or parameter. The name after `As`, `New`,
/// `Of`, `Inherits` and `Implements` is a type. A name before `(` is a
/// call (VB indexes arrays with parentheses too, which a lexer cannot tell
/// apart), a name after `.` is a property. `#If` and the other directives
/// and `<Attribute>` lists at the start of a statement are meta.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("vb", initial=Code, tokenize_line~)
}

///|
/// The VB.NET mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a string; `interpolated` for `$"..."`.
  Str(interpolated~ : Bool)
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
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// The name being declared, with its tag.
  Declare(@syntax.Tag)
  /// After `As`, `New` and the like: a type.
  TypeRef
  /// After `End`, `Exit` and `Continue`: the block keyword.
  Block
  /// After `Imports` and `Namespace`, a dotted path.
  Path
}

///|
priv enum Word {
  Plain
  Key(Expect)
  WordOperator
  BuiltinType
  /// `Me`, `MyBase` and `MyClass`.
  Self
}

///|
fn classify(w : String) -> Word {
  match w {
    "class" | "module" | "structure" | "interface" | "enum" | "delegate" =>
      Key(Declare(type_.add(Declaration)))
    "sub" | "function" | "operator" | "event" =>
      Key(Declare(function.add(Declaration)))
    "property" => Key(Declare(property.add(Declaration)))
    "dim" | "const" | "redim" | "static" =>
      Key(Declare(variable.add(Declaration)))
    "as" | "new" | "of" | "inherits" | "implements" | "gettype" | "typeof" =>
      Key(TypeRef)
    "end" | "exit" | "continue" => Key(Block)
    "imports" | "namespace" => Key(Path)
    "and"
    | "andalso"
    | "or"
    | "orelse"
    | "xor"
    | "not"
    | "is"
    | "isnot"
    | "like"
    | "mod" => WordOperator
    "me" | "mybase" | "myclass" | "my" => Self
    "addhandler"
    | "addressof"
    | "alias"
    | "async"
    | "await"
    | "byref"
    | "byval"
    | "call"
    | "case"
    | "catch"
    | "cbool"
    | "cbyte"
    | "cchar"
    | "cdate"
    | "cdbl"
    | "cdec"
    | "cint"
    | "clng"
    | "cobj"
    | "csbyte"
    | "cshort"
    | "csng"
    | "cstr"
    | "ctype"
    | "cuint"
    | "culng"
    | "cushort"
    | "compare"
    | "custom"
    | "declare"
    | "default"
    | "directcast"
    | "do"
    | "each"
    | "else"
    | "elseif"
    | "erase"
    | "error"
    | "explicit"
    | "false"
    | "finally"
    | "for"
    | "friend"
    | "get"
    | "global"
    | "goto"
    | "handles"
    | "if"
    | "in"
    | "infer"
    | "iterator"
    | "key"
    | "lib"
    | "loop"
    | "mustinherit"
    | "mustoverride"
    | "nameof"
    | "narrowing"
    | "next"
    | "nothing"
    | "notinheritable"
    | "notoverridable"
    | "off"
    | "on"
    | "option"
    | "optional"
    | "out"
    | "overloads"
    | "overridable"
    | "overrides"
    | "paramarray"
    | "partial"
    | "private"
    | "protected"
    | "public"
    | "raiseevent"
    | "readonly"
    | "removehandler"
    | "resume"
    | "return"
    | "select"
    | "set"
    | "shadows"
    | "shared"
    | "step"
    | "stop"
    | "strict"
    | "synclock"
    | "then"
    | "throw"
    | "to"
    | "true"
    | "try"
    | "trycast"
    | "until"
    | "using"
    | "when"
    | "while"
    | "widening"
    | "with"
    | "withevents"
    | "writeonly"
    | "yield" => Key(Nothing)
    "object"
    | "boolean"
    | "char"
    | "string"
    | "byte"
    | "sbyte"
    | "short"
    | "ushort"
    | "integer"
    | "uinteger"
    | "long"
    | "ulong"
    | "decimal"
    | "single"
    | "double"
    | "date" => BuiltinType
    _ => Plain
  }
}

///|
fn skip_spaces(line : StringView, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The word starting at `pos` after blanks, lowercased, or "".
fn next_word(line : StringView, pos : Int32) -> String {
  let start = skip_spaces(line, pos)
  let mut end = start
  while end < line.length() &&
        line[end] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
    end += 1
  }
  line[start:end].to_owned().to_lower()
}

///|
/// Scan a string body from `from`. `""` is an escaped quote, and an
/// interpolated string's `{...}` holes are code, `{{` and `}}` escapes.
/// Returns the end and whether the string closed.
fn string_body(
  line : StringView,
  from : Int32,
  interpolated : Bool,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut run = from
  let mut i = from
  while i < n {
    let c = line[i]
    let next = if i + 1 < n { line[i + 1] } else { 0 }
    match c {
      '"' if next == '"' => {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
      }
      '"' => {
        // A `c` suffix makes a Char literal.
        let end = if next is ('c' | 'C') { i + 2 } else { i + 1 }
        sink.push(run, end, string)
        return (end, true)
      }
      '{' | '}' if interpolated && next == c => {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
      }
      '{' if interpolated => {
        sink.push(run, i, string)
        sink.push(i, i + 1, escape)
        // The hole is code up to its `}`.
        let close = code(line, i + 1, sink, hole=true)
        if close < n {
          sink.push(close, close + 1, escape)
          i = close + 1
        } else {
          i = n
        }
        run = i
      }
      _ => i += 1
    }
  }
  sink.push(run, n, string)
  (n, false)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut pos = 0
  if state is Str(interpolated~) {
    let (end, closed) = string_body(line, 0, interpolated, sink)
    guard closed else { return state }
    pos = end
  }
  let lead = skip_spaces(line, pos)
  if pos == 0 && lead < n && line[lead] == '#' {
    // A preprocessor directive takes the line, up to a comment.
    let mut end = n
    for i = lead; i < n; i = i + 1 {
      if line[i] == '\'' {
        end = i
        break
      }
    }
    sink.push(lead, end, meta)
    sink.push(end, n, comment)
    return Code
  }
  let end = code(line, pos, sink, hole=false)
  if end < 0 {
    // A string was left open: `-1 - interpolated`.
    return Str(interpolated=end == -2)
  }
  Code
}

///|
/// Tokenize code from `from`. In an interpolation hole, stop at the `}`
/// that closes it and return its offset. Otherwise return the line length,
/// or -1 (-2 if interpolated) when a string is left open at the line end.
fn code(
  line : StringView,
  from : Int32,
  sink : @syntax.TokenSink,
  hole~ : Bool,
) -> Int32 {
  let n = line.length()
  let mut pos = from
  let mut expect = Nothing
  let mut depth = 0
  // In a `Dim` or `Const` statement, where each name after a comma is
  // declared too.
  let mut dim = false
  let mut statement_start = from == 0 || !hole
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let at_start = statement_start
    statement_start = false
    let rest = line[pos:]
    // `Rem` starts a comment only where a statement starts.
    if c is ('r' | 'R') && statement_position(line, pos) {
      lexmatch rest {
        (re"^(?i:rem)(?:[ \t].*)?$", after=_) => {
          sink.push(pos, n, comment)
          return n
        }
        _ => ()
      }
    }
    if at_start && c == '<' {
      lexmatch rest {
        (re"^<[a-zA-Z_][a-zA-Z0-9_.]*(?:[ \t]*\([^)]*\))?>" as s, after=_) => {
          // An attribute list.
          sink.push(pos, pos + s.length(), meta)
          pos += s.length()
          statement_start = true
          continue
        }
        _ => ()
      }
    }
    lexmatch rest {
      (re"^'.*", after=_) => {
        sink.push(pos, n, comment)
        return n
      }
      (re"^\$?\"", after=_) => {
        let interpolated = c == '$'
        let open = if interpolated { 2 } else { 1 }
        sink.push(pos, pos + open, string)
        let (end, closed) = string_body(line, pos + open, interpolated, sink)
        if !closed {
          return if hole { n } else if interpolated { -2 } else { -1 }
        }
        pos = end
        expect = Nothing
        continue
      }
      (re"^[}]", after=_) => {
        if hole && depth == 0 {
          return pos
        }
        sink.push(pos, pos + 1, punctuation)
        depth -= 1
        pos += 1
        continue
      }
      (re"^&[hH][0-9a-fA-F_]+|^&[oO][0-7_]+|^&[bB][01_]+" as s, after=_) => {
        let end = suffix(line, pos + s.length())
        sink.push(pos, end, number)
        pos = end
        continue
      }
      (
        re"^(?:[0-9][0-9_]*(?:\.[0-9_]+)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9]+)?" as s,
        after=_,
      ) => {
        let end = suffix(line, pos + s.length())
        sink.push(pos, end, number)
        pos = end
        continue
      }
      (re"^#[0-9][0-9/: \-]*(?:[aApP][mM])?#" as s, after=_) => {
        // A date literal.
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (
        re"^\[[a-zA-Z_][a-zA-Z0-9_]*\]|^[a-zA-Z_][a-zA-Z0-9_]*[%&@!#$]?" as s,
        after=_,
      ) => {
        let end = pos + s.length()
        let escaped = c == '['
        let after_dot = pos > 0 && line[pos - 1] == '.'
        let lower = s.to_owned().to_lower()
        let word = if after_dot || escaped { Plain } else { classify(lower) }
        let following = next_word(line, end)
        let next_at = skip_spaces(line, end)
        let next : UInt16 = if next_at < n { line[next_at] } else { 0 }
        match word {
          Key(then) => {
            sink.push(pos, end, keyword)
            if lower is ("dim" | "const") {
              dim = true
            }
            expect = match (expect, then) {
              (Block, _) => Nothing
              (Declare(tag), _) if lower is ("static" | "const") => Declare(tag)
              (_, Declare(_)) if lower == "property" &&
                following is ("get" | "set") => Nothing
              // `Function(x) x + 1` and `Sub(x) ...` are lambdas: no name.
              (_, Declare(_)) if lower is ("function" | "sub") && next == '(' =>
                Nothing
              (_, then) => then
            }
            pos = end
            continue
          }
          WordOperator => {
            sink.push(pos, end, operator)
            expect = Nothing
            pos = end
            continue
          }
          BuiltinType => {
            sink.push(pos, end, type_.add(Builtin))
            expect = Nothing
            pos = end
            continue
          }
          Self => {
            sink.push(pos, end, variable.add(Builtin))
            expect = Nothing
            pos = end
            continue
          }
          Plain => ()
        }
        let tag = match expect {
          Declare(tag) => tag
          TypeRef => type_
          Path => variable
          _ if following == "as" => variable.add(Declaration)
          _ if next == '(' => function
          _ if after_dot => property
          _ => variable
        }
        expect = match expect {
          Path => Path
          TypeRef if next == '.' => TypeRef
          _ => Nothing
        }
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^(?::=|<>|<=|>=|<<=?|>>=?|[+\-*/\\^&]=?|[=<>])" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        // `Dim a, b`: each name after a comma is declared too.
        expect = if dim && depth == 0 {
          Declare(variable.add(Declaration))
        } else {
          Nothing
        }
        continue
      }
      (re"^[({]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        depth += 1
        if expect == TypeRef || !(expect is Declare(_)) {
          expect = Nothing
        }
        // `Function F(` declares parameters before `As`; `(Of T)` keeps
        // the type expectation through `Of`.
        continue
      }
      (re"^[)]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        depth -= 1
        expect = Nothing
        continue
      }
      (re"^:", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        dim = false
        statement_start = true
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if c != '.' || !(expect is (Path | TypeRef)) {
          expect = Nothing
        }
        continue
      }
    }
  }
  n
}

///|
/// Skip a numeric literal's type suffix: `L`, `UI`, `F`, `R`, `D`, `@`,
/// `!`, `#`, `%` and the like.
fn suffix(line : StringView, end : Int32) -> Int32 {
  lexmatch line[end:] {
    (re"^(?:[uU][sSiIlL]|[sSiIlLdDfFrR@!#%&])" as s, after=rest) =>
      if rest is ['a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_', ..] {
        end
      } else {
        end + s.length()
      }
    _ => end
  }
}

///|
/// Whether `pos` starts a statement: only blanks or a `:` separator come
/// before it on the line.
fn statement_position(line : StringView, pos : Int32) -> Bool {
  let mut i = pos - 1
  while i >= 0 && line[i] is (' ' | '\t') {
    i -= 1
  }
  i < 0 || line[i] == ':'
}
