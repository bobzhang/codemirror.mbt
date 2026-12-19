///|
/// Protocol Buffers (proto2, proto3 and editions) as a `Mode[State]`.
///
/// The state between lines is a `/* */` comment left open, or none.
///
/// The name after `message`, `enum`, `service` and `extend` is a type
/// declaration and the name after `rpc` a function declaration. A field,
/// `oneof` or enum value name (the name before `= N`) is a property
/// declaration, option names are properties, and message types are types:
/// capitalized names, a name followed by a field name, and the names in an
/// `rpc`'s parentheses or a `map<...>`.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("protobuf", initial=Code, tokenize_line~)
}

///|
/// The Protocol Buffers mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `/* */`; `doc` for `/** */`.
  Block(doc~ : Bool)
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
  /// After `message`, `enum`, `service`, `extend` and `group`.
  TypeName
  /// After `rpc`.
  RpcName
  /// After `oneof`.
  OneofName
  /// After `option`: an option name, up to `=`.
  OptionName
  /// After `package` and `import`, up to `;`.
  Path
}

///|
priv enum Word {
  Plain
  Key(Expect)
  Scalar
}

///|
fn classify(w : StringView) -> Word {
  match w {
    "message" | "enum" | "service" | "extend" | "group" => Key(TypeName)
    "oneof" => Key(OneofName)
    "rpc" => Key(RpcName)
    "option" => Key(OptionName)
    "package" | "import" => Key(Path)
    "syntax"
    | "edition"
    | "public"
    | "weak"
    | "returns"
    | "stream"
    | "map"
    | "extensions"
    | "reserved"
    | "to"
    | "max"
    | "required"
    | "optional"
    | "repeated"
    | "default"
    | "true"
    | "false"
    | "inf"
    | "nan" => Key(Nothing)
    "double"
    | "float"
    | "int32"
    | "int64"
    | "uint32"
    | "uint64"
    | "sint32"
    | "sint64"
    | "fixed32"
    | "fixed64"
    | "sfixed32"
    | "sfixed64"
    | "bool"
    | "string"
    | "bytes" => Scalar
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
/// Scan a `/* */` comment from `from`, styling it from `start`.
fn comment_body(
  line : StringView,
  start : Int32,
  from : Int32,
  doc : Bool,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let tag = if doc { comment.add(Doc) } else { comment }
  for i = from; i + 1 < n; i = i + 1 {
    if line[i] == '*' && line[i + 1] == '/' {
      sink.push(start, i + 2, tag)
      return (i + 2, Code)
    }
  }
  sink.push(start, n, tag)
  (n, Block(doc~))
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut pos = 0
  if state is Block(doc~) {
    let (end, next) = comment_body(line, 0, 0, doc, sink)
    guard next is Code else { return next }
    pos = end
  }
  let mut expect = Nothing
  // Parenthesis depth inside an `rpc` signature, and `<>` depth of `map`.
  let mut rpc = false
  let mut angle = 0
  // `[` depth: field options, whose names are properties.
  let mut options = 0
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    lexmatch rest {
      (re"^//.*" as s, after=_) => {
        let tag = if s.has_prefix("///") { comment.add(Doc) } else { comment }
        sink.push(pos, n, tag)
        break
      }
      (re"^/\*", after=_) => {
        // `/**` opens a doc comment; `/**/` is an empty plain one.
        let doc = rest is ['/', '*', '*', ..] &&
          !(rest is ['/', '*', '*', '/', ..])
        let (end, next) = comment_body(line, pos, pos + 2, doc, sink)
        guard next is Code else { return next }
        pos = end
        continue
      }
      (re"^[\"']", after=_) => {
        pos = string_body(line, pos, c, sink)
        continue
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|[0-9]*\.[0-9]+(?:[eE][+\-]?[0-9]+)?|[0-9]+\.?(?:[eE][+\-]?[0-9]+)?)" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        continue
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
        let end = pos + s.length()
        let after_dot = pos > 0 && line[pos - 1] == '.'
        let after = skip_spaces(line, end)
        let next : UInt16 = if after < n { line[after] } else { 0 }
        let word = if after_dot { Plain } else { classify(s) }
        match word {
          Key(then) => {
            sink.push(pos, end, keyword)
            if expect != OptionName {
              expect = then
            }
            if s == "rpc" {
              rpc = true
            }
            pos = end
            continue
          }
          Scalar => {
            sink.push(pos, end, type_.add(Builtin))
            pos = end
            continue
          }
          Plain => ()
        }
        let followed_by_name = after > end &&
          after < n &&
          line[after] is ('a'..<='z' | 'A'..<='Z' | '_')
        let tag = match expect {
          TypeName => {
            expect = Nothing
            type_.add(Declaration)
          }
          RpcName => {
            expect = Nothing
            function.add(Declaration)
          }
          OneofName => {
            expect = Nothing
            property.add(Declaration)
          }
          Nothing if options > 0 => property
          OptionName | Path =>
            if expect == OptionName {
              property
            } else {
              variable
            }
          Nothing if next == '=' => property.add(Declaration)
          Nothing if s[0] is ('A'..<='Z') ||
            followed_by_name ||
            rpc ||
            angle > 0 => type_
          Nothing if next == '.' => type_
          Nothing if after_dot => type_
          Nothing => variable
        }
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^=", after=_) => {
        sink.push(pos, pos + 1, operator)
        pos += 1
        expect = Nothing
        continue
      }
      (re"^[+\-]", after=_) => {
        sink.push(pos, pos + 1, operator)
        pos += 1
        continue
      }
      (re"^<", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        angle += 1
        continue
      }
      (re"^>", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if angle > 0 {
          angle -= 1
        }
        continue
      }
      (re"^\[", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        options += 1
        continue
      }
      (re"^\]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if options > 0 {
          options -= 1
        }
        continue
      }
      (re"^[;{]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        rpc = false
        continue
      }
      (re"^[(]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        // `option (my_option) = ...` keeps waiting for the name.
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        continue
      }
    }
  }
  Code
}

///|
/// Scan a quoted string with C escapes from `start`. Strings end at the
/// line end.
fn string_body(
  line : StringView,
  start : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let mut run = start
  let mut i = start + 1
  while i < n {
    let c = line[i]
    if c == quote {
      sink.push(run, i + 1, string)
      return i + 1
    }
    if c == '\\' {
      let size = lexmatch line[i:] {
        (
          re"^\\(?:[xX][0-9a-fA-F]{1,2}|[0-7]{1,3}|u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8})" as s,
          after=_,
        ) => s.length()
        _ => if i + 1 < n { 2 } else { 1 }
      }
      sink.push(run, i, string)
      sink.push(i, i + size, escape)
      i += size
      run = i
      continue
    }
    i += 1
  }
  sink.push(run, n, string)
  n
}
