///|
/// Web IDL as a `Mode[State]`.
///
/// Block comments and extended-attribute lists (`[Exposed=Window,
/// SecureContext]`) may span lines; the state records both. The name a
/// definition introduces (`interface Foo`, `dictionary D`, `typedef ... T;`)
/// is a type declaration, an operation's name is a function declaration,
/// and a member or argument name before `;`, `,`, `)` or `=` is a variable.
/// Built-in types are built-in types and other capitalized names are types.
/// Extended attribute names are meta.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "webidl",
    initial={ comment: false, extended: None, },
    tokenize_line~,
  )
}

///|
/// The Web IDL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts: in a block comment, an extended-attribute list, or
/// both.
#derive(Eq, Hash, Debug)
struct State {
  comment : Bool
  extended : Extended?
}

///|
/// An open extended-attribute list: its parenthesis depth, and whether the
/// next name starts an attribute.
#derive(Eq, Hash, Debug)
priv struct Extended {
  parens : Int32
  item_start : Bool
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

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
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// What a reserved word is, and whether the next name is a declaration.
priv enum Word {
  /// Introduces a named definition: `interface`, `dictionary`, `enum`...
  Introduces
  /// `typedef`: its name is the last one before `;`.
  Typedef
  Plain
  BuiltinType
  Constant
}

///|
fn reserved(word : StringView) -> Word? {
  match word {
    "interface" | "dictionary" | "enum" | "namespace" | "mixin" | "callback" =>
      Some(Introduces)
    "typedef" => Some(Typedef)
    "attribute"
    | "async"
    | "const"
    | "constructor"
    | "deleter"
    | "getter"
    | "implements"
    | "includes"
    | "inherit"
    | "iterable"
    | "legacycaller"
    | "maplike"
    | "optional"
    | "or"
    | "partial"
    | "readonly"
    | "required"
    | "serializer"
    | "setlike"
    | "setter"
    | "static"
    | "stringifier" => Some(Plain)
    "any"
    | "ArrayBuffer"
    | "bigint"
    | "boolean"
    | "byte"
    | "ByteString"
    | "DataView"
    | "DOMException"
    | "DOMString"
    | "double"
    | "Error"
    | "float"
    | "Float32Array"
    | "Float64Array"
    | "FrozenArray"
    | "Int16Array"
    | "Int32Array"
    | "Int8Array"
    | "long"
    | "object"
    | "ObservableArray"
    | "octet"
    | "Promise"
    | "record"
    | "RegExp"
    | "sequence"
    | "short"
    | "symbol"
    | "Uint16Array"
    | "Uint32Array"
    | "Uint8Array"
    | "Uint8ClampedArray"
    | "undefined"
    | "unrestricted"
    | "unsigned"
    | "USVString"
    | "void" => Some(BuiltinType)
    "true" | "false" | "null" | "Infinity" | "NaN" => Some(Constant)
    _ => None
  }
}

///|
/// The deepest parenthesis nesting an extended-attribute list tracks.
let max_parens : Int32 = 4

///|
fn is_name(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-')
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
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut extended = state.extended
  let mut i = 0
  if state.comment {
    match line.find("*/") {
      Some(end) => {
        sink.push(0, end + 2, comment)
        i = end + 2
      }
      None => {
        sink.push(0, n, comment)
        return state
      }
    }
  }
  // What the next name declares, from the words before it on this line.
  let mut introduces = false
  let mut typedef = false
  // After `includes`, `implements` or `:`, a name is a type.
  let mut type_next = false
  // After `const`, the name before `=` is a constant.
  let mut constant_next = false
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match line[i + 2:].find("*/") {
          Some(end) => {
            sink.push(i, i + end + 4, comment)
            i += end + 4
          }
          None => {
            sink.push(i, n, comment)
            return { comment: true, extended, }
          }
        }
      '"' => {
        let mut j = i + 1
        while j < n && line[j] != '"' {
          j += 1
        }
        let end = if j < n { j + 1 } else { n }
        sink.push(i, end, string)
        i = end
      }
      '-' | '.' | '0'..<='9' => {
        let end = lexmatch line[i:] with longest {
          (
            re"^-?(([0-9]+\.[0-9]*|[0-9]*\.[0-9]+)([Ee][+\-]?[0-9]+)?|[0-9]+[Ee][+\-]?[0-9]+)" as s,
            after=_,
          ) => s.length()
          (re"^-?([1-9][0-9]*|0[Xx][0-9A-Fa-f]+|0[0-7]*)" as s, after=_) =>
            s.length()
          (re"^-?Infinity" as s, after=_) => s.length()
          (re"^\.\.\." as s, after=_) => s.length()
          _ => 0
        }
        if end == 0 {
          sink.push(i, i + 1, operator)
          i += 1
        } else {
          let tag = if line[i:i + end] == "..." {
            operator
          } else if line[i + end - 1] == 'y' {
            constant
          } else {
            number
          }
          sink.push(i, i + end, tag)
          i += end
        }
      }
      'a'..<='z' | 'A'..<='Z' | '_' => {
        let mut end = i + 1
        while end < n && is_name(line[end]) {
          end += 1
        }
        let word = line[i:end]
        let after = skip_spaces(line, end)
        let next = if after < n { line[after] } else { ' ' }
        let tag = match extended {
          Some({ parens, item_start: true, }) if parens == 0 => {
            extended = Some({ parens, item_start: false, })
            meta
          }
          _ =>
            match reserved(word) {
              Some(Introduces) => {
                introduces = true
                keyword
              }
              Some(Typedef) => {
                typedef = true
                keyword
              }
              Some(Plain) => {
                type_next = word is ("includes" | "implements")
                constant_next = constant_next || word == "const"
                keyword
              }
              Some(BuiltinType) => builtin_type
              Some(Constant) => constant
              None if introduces => {
                introduces = false
                type_.add(Declaration)
              }
              None if typedef && next == ';' => {
                typedef = false
                type_.add(Declaration)
              }
              None if type_next => {
                type_next = false
                type_
              }
              None if extended is None && next == '(' =>
                function.add(Declaration)
              None if constant_next && next == '=' => {
                constant_next = false
                variable.add(Declaration).add(Readonly)
              }
              None if next is (';' | ',' | ')' | '=' | ']') => variable
              None if word[0] is ('A'..<='Z') => type_
              None => variable
            }
        }
        sink.push(i, end, tag)
        i = end
      }
      '[' => {
        sink.push(i, i + 1, punctuation)
        // `[` opens an extended-attribute list, except in an old `T[]`.
        if !(i + 1 < n && line[i + 1] == ']') {
          extended = Some({ parens: 0, item_start: true, })
        }
        i += 1
      }
      ']' => {
        sink.push(i, i + 1, punctuation)
        extended = None
        i += 1
      }
      '(' | ')' | ',' => {
        sink.push(i, i + 1, punctuation)
        if extended is Some({ parens, .. }) {
          // Bounded, so unbalanced text interns few states.
          let parens = match c {
            '(' => (parens + 1).min(max_parens)
            ')' => (parens - 1).max(0)
            _ => parens
          }
          extended = Some({ parens, item_start: c == ',' && parens == 0, })
        }
        i += 1
      }
      '{' | '}' | ';' | ':' | '<' | '>' => {
        sink.push(i, i + 1, punctuation)
        if c is ('{' | ';' | ':') {
          introduces = false
          type_next = c == ':'
        }
        if c == ';' {
          typedef = false
        }
        i += 1
      }
      '=' | '?' | '*' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      _ => i += 1
    }
  }
  { comment: false, extended, }
}
