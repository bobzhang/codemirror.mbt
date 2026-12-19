///|
/// Modelica as a `Mode[State]`.
///
/// Block comments and strings survive a line end; the state says which one
/// is open.
///
/// Within a line, the name after `model`, `class`, `record`, `function` and
/// the other class keywords is a type declaration. Two names in a row are a
/// component declaration, `Type name`: the first is a type and the second a
/// variable declaration, as after the built-in types `Real`, `Integer`,
/// `Boolean` and `String`.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("modelica", initial=Code, tokenize_line~)
}

///|
/// The Modelica mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  BlockComment
  Str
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
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("algorithm"
  | "and"
  | "annotation"
  | "assert"
  | "block"
  | "break"
  | "class"
  | "connect"
  | "connector"
  | "constant"
  | "constrainedby"
  | "der"
  | "discrete"
  | "each"
  | "else"
  | "elseif"
  | "elsewhen"
  | "encapsulated"
  | "end"
  | "enumeration"
  | "equation"
  | "expandable"
  | "extends"
  | "external"
  | "false"
  | "final"
  | "flow"
  | "for"
  | "function"
  | "if"
  | "import"
  | "impure"
  | "in"
  | "initial"
  | "inner"
  | "input"
  | "loop"
  | "model"
  | "not"
  | "operator"
  | "or"
  | "outer"
  | "output"
  | "package"
  | "parameter"
  | "partial"
  | "protected"
  | "public"
  | "pure"
  | "record"
  | "redeclare"
  | "replaceable"
  | "return"
  | "stream"
  | "then"
  | "true"
  | "type"
  | "when"
  | "while"
  | "within")
}

///|
/// Whether a keyword introduces a class name.
fn is_class_keyword(word : StringView) -> Bool {
  word
  is ("block"
  | "class"
  | "connector"
  | "function"
  | "model"
  | "operator"
  | "package"
  | "record"
  | "type")
}

///|
fn is_builtin_function(word : StringView) -> Bool {
  word
  is ("abs"
  | "acos"
  | "actualStream"
  | "asin"
  | "atan"
  | "atan2"
  | "cardinality"
  | "ceil"
  | "cos"
  | "cosh"
  | "delay"
  | "div"
  | "edge"
  | "exp"
  | "floor"
  | "getInstanceName"
  | "homotopy"
  | "inStream"
  | "integer"
  | "log"
  | "log10"
  | "mod"
  | "pre"
  | "reinit"
  | "rem"
  | "semiLinear"
  | "sign"
  | "sin"
  | "sinh"
  | "spatialDistribution"
  | "sqrt"
  | "tan"
  | "tanh")
}

///|
fn is_builtin_type(word : StringView) -> Bool {
  word is ("Real" | "Boolean" | "Integer" | "String")
}

///|
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After a class keyword.
  ClassName
  /// After `end`: the class being closed.
  EndName
  /// After a type: the component being declared.
  ComponentName
}

///|
/// Whether `rest` starts with spaces and then a name other than a keyword:
/// the name before it is then a type.
fn name_follows(rest : StringView) -> Bool {
  let mut i = 0
  while i < rest.length() && rest[i] is (' ' | '\t') {
    i += 1
  }
  guard i > 0 && i < rest.length() else { return false }
  if rest[i] == '\'' {
    return true
  }
  let start = i
  while i < rest.length() &&
        rest[i] is ('A'..<='Z' | 'a'..<='z' | '_' | '0'..<='9') {
    i += 1
  }
  i > start && !(rest[start] is ('0'..<='9')) && !is_keyword(rest[start:i])
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  // The depth of array dimensions after a type, as in `Real[3] x`.
  let mut dims = 0
  for at = 0, view = line, state = state {
    match state {
      BlockComment =>
        lexmatch view {
          re"^$" => break state
          (re"^\*/", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Code
          }
          (re"^(?:[^*]+|\*)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
        }
      Str =>
        lexmatch view {
          re"^$" => break state
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, Code
          }
          (re"^\\.?" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, state
          }
          (re"^[^\"\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, state
          }
        }
      Code =>
        lexmatch view {
          re"^$" => break state
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, state
          (re"^//.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
          (re"^/\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, BlockComment
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            expect = Nothing
            continue at + 1, rest, Str
          }
          (re"^[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, number)
            expect = Nothing
            continue end, rest, state
          }
          (re"^(?:[A-Za-z_][A-Za-z0-9_]*|'(?:[^'\\]|\\.)+')" as s, after=rest) => {
            let end = at + s.length()
            if is_keyword(s) {
              sink.push(at, end, keyword)
              expect = if is_class_keyword(s) {
                ClassName
              } else if s == "end" {
                EndName
              } else if expect == EndName {
                // `end if`, `end for`: nothing to name.
                Nothing
              } else {
                expect
              }
              continue end, rest, state
            }
            let tag = match expect {
              ClassName => type_.add(Declaration)
              EndName => type_
              ComponentName => variable.add(Declaration)
              Nothing if is_builtin_type(s) => type_.add(Builtin)
              Nothing if rest is ['(', ..] =>
                if is_builtin_function(s) {
                  function.add(Builtin)
                } else {
                  function
                }
              Nothing if name_follows(rest) => type_
              Nothing => variable
            }
            expect = if tag.token_type() is Type && expect is Nothing {
              ComponentName
            } else {
              Nothing
            }
            sink.push(at, end, tag)
            continue end, rest, state
          }
          (re"^'[^']*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, invalid)
            continue end, rest, state
          }
          (re"^(?::=|==|<=|>=|<>|\.[+\-*/\^]|[=<>+\-*/\^:])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            expect = Nothing
            continue end, rest, state
          }
          (re"^\[", after=rest) => {
            sink.push(at, at + 1, punctuation)
            // `Real[3] x`: the dimensions come between the type and the
            // component. Nothing inside them is declared.
            if expect == ComponentName || dims > 0 {
              dims += 1
            }
            expect = Nothing
            continue at + 1, rest, state
          }
          (re"^\]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = if dims > 0 {
              dims -= 1
              if dims == 0 {
                ComponentName
              } else {
                Nothing
              }
            } else {
              Nothing
            }
            continue at + 1, rest, state
          }
          (re"^[;,(){}.]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            // `Modelica.SIunits.Voltage v`: still a type.
            if !(expect == ComponentName && view is ['.', ..]) {
              expect = Nothing
            }
            continue at + 1, rest, state
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, invalid)
            continue end, rest, state
          }
        }
    }
  }
}
