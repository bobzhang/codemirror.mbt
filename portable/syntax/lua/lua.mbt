///|
/// Lua 5.4 as a `Mode[State]`.
///
/// Long brackets survive a line end: `[[...]]` strings and `--[[...]]`
/// comments, each with the level of `=` signs that closes it, and a quoted
/// string whose line ends in a backslash or `\z`. The state says which one
/// is open.
///
/// Within a line, the name a `function` statement defines is a
/// declaration, as are the names `local` and `for` bind; calls, method
/// names and fields are told apart, and the standard library's functions
/// and tables are built in.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("lua", initial=Code, tokenize_line~)
}

///|
/// The Lua mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash)
enum State {
  Code
  /// A `[==[` string, with its level.
  LongString(Int32)
  /// A `--[==[` comment, with its level.
  LongComment(Int32)
  /// A quoted string continued by a backslash or `\z`: `'` or `"`.
  Quoted(UInt16)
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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("and"
  | "break"
  | "do"
  | "else"
  | "elseif"
  | "end"
  | "false"
  | "for"
  | "function"
  | "goto"
  | "if"
  | "in"
  | "local"
  | "nil"
  | "not"
  | "or"
  | "repeat"
  | "return"
  | "then"
  | "true"
  | "until"
  | "while")
}

///|
/// Names the standard library provides, or `None`.
fn builtin(word : StringView) -> @syntax.Tag? {
  match word {
    "assert"
    | "collectgarbage"
    | "dofile"
    | "error"
    | "getmetatable"
    | "ipairs"
    | "load"
    | "loadfile"
    | "loadstring"
    | "next"
    | "pairs"
    | "pcall"
    | "print"
    | "rawequal"
    | "rawget"
    | "rawlen"
    | "rawset"
    | "require"
    | "select"
    | "setmetatable"
    | "tonumber"
    | "tostring"
    | "type"
    | "unpack"
    | "warn"
    | "xpcall"
    | "getfenv"
    | "setfenv"
    | "module" => Some(function.add(Builtin))
    "coroutine"
    | "debug"
    | "io"
    | "math"
    | "os"
    | "package"
    | "string"
    | "table"
    | "utf8"
    | "bit32"
    | "_G"
    | "_ENV"
    | "_VERSION"
    | "self" => Some(variable.add(Builtin))
    _ => None
  }
}

///|
/// Whether a call follows: `f(`, `f"..."`, `f'...'`, `f{` or `f[[`.
fn is_call(after : StringView) -> Bool {
  lexmatch after {
    (re"^[ \t]*(?:[(\"'{]|\[=*\[)", after=_) => true
    _ => false
  }
}

///|
/// What the next identifier means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `function`: `a.b:c` names `c`.
  FunctionName
  /// After `local` or `for`, until `=` or `in`.
  Binding
}

///|
/// The level of a long bracket opener or closer: the number of `=`.
fn level(bracket : StringView) -> Int32 {
  bracket.length() - 2
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  for at = 0, view = line, state = state {
    match state {
      LongString(n) | LongComment(n) => {
        let tag = if state is LongComment(_) { comment } else { string }
        lexmatch view with longest {
          re"^$" => break state
          (re"^\]=*\]" as s, after=rest) => {
            if level(s) == n {
              let end = at + s.length()
              sink.push(at, end, tag)
              continue end, rest, Code
            }
            // Another level: its last `]` may start the real closer.
            sink.push(at, at + 1, tag)
            continue at + 1, view[1:], state
          }
          (re"^[^\]]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, tag)
            continue end, rest, state
          }
          (re"^\]", after=rest) => {
            sink.push(at, at + 1, tag)
            continue at + 1, rest, state
          }
        }
      }
      Quoted(mark) =>
        lexmatch view with longest {
          re"^$" => break Code
          (re"^\\$", after=_) => {
            sink.push(at, at + 1, escape)
            break Quoted(mark)
          }
          (re"^\\z[ \t]*$" as s, after=_) => {
            sink.push(at, at + s.length(), escape)
            break Quoted(mark)
          }
          (
            re"^\\(?:x[0-9a-fA-F][0-9a-fA-F]|[0-9][0-9]?[0-9]?|u[{][0-9a-fA-F]+[}]|z[ \t]*|.)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, state
          }
          (re"^['\"]" as c, after=rest) => {
            sink.push(at, at + 1, string)
            if c.to_int() == mark.to_int() {
              continue at + 1, rest, Code
            }
            continue at + 1, rest, state
          }
          (re"^[^'\"\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, state
          }
        }
      Code =>
        lexmatch view with longest {
          re"^$" => break Code
          (re"^[ \t\f\v]+" as s, after=rest) =>
            continue at + s.length(), rest, state
          (re"^--.*" as s, after=rest) => {
            lexmatch s[2:] {
              (re"^\[=*\[" as open, after=_) => {
                let end = at + 2 + open.length()
                sink.push(at, end, comment)
                continue end, view[2 + open.length():], LongComment(level(open))
              }
              _ => ()
            }
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
          (re"^#!.*" as s, after=rest) => {
            let end = at + s.length()
            if at == 0 {
              sink.push(at, end, meta)
              continue end, rest, state
            }
            sink.push(at, at + 1, operator)
            continue at + 1, view[1:], state
          }
          (re"^\[=*\[" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            expect = Nothing
            continue end, rest, LongString(level(s))
          }
          (re"^['\"]" as c, after=rest) => {
            sink.push(at, at + 1, string)
            expect = Nothing
            continue at + 1, rest, Quoted(c.to_int().to_uint16())
          }
          (
            re"^(?:0[xX](?:[0-9a-fA-F]+(?:\.[0-9a-fA-F]*)?|\.[0-9a-fA-F]+)(?:[pP][+\-]?[0-9]+)?|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            expect = Nothing
            continue end, rest, state
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            if is_keyword(s) {
              sink.push(at, end, keyword)
              expect = match s {
                "function" => FunctionName
                "local" | "for" => Binding
                _ => Nothing
              }
              continue end, rest, state
            }
            let after_dot = at > 0 &&
              line[at - 1] is ('.' | ':') &&
              !(at > 1 && line[at - 2] == line[at - 1])
            let tag = match expect {
              FunctionName =>
                if rest is ['.' | ':', ..] {
                  if after_dot {
                    property
                  } else {
                    builtin(s).unwrap_or(variable)
                  }
                } else {
                  expect = Nothing
                  function.add(Declaration)
                }
              Binding => variable.add(Declaration)
              Nothing =>
                if after_dot {
                  if line[at - 1] == ':' || is_call(rest) {
                    function
                  } else {
                    property
                  }
                } else {
                  match builtin(s) {
                    Some(tag) => tag
                    None => if is_call(rest) { function } else { variable }
                  }
                }
            }
            sink.push(at, end, tag)
            continue end, rest, state
          }
          (re"^<[ \t]*(?:const|close)[ \t]*>" as s, after=rest) => {
            let end = at + s.length()
            if expect == Binding {
              sink.push(at, end, attribute)
              continue end, rest, state
            }
            sink.push(at, at + 1, operator)
            continue at + 1, view[1:], state
          }
          (re"^::[a-zA-Z_][a-zA-Z0-9_]*::" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, meta)
            continue end, rest, state
          }
          (re"^(?:\.\.\.)", after=rest) => {
            sink.push(at, at + 3, punctuation)
            continue at + 3, rest, state
          }
          (re"^(?:\.\.|//|<<|>>|==|~=|<=|>=|[+\-*/%^#&~|<>=])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            if s == "=" {
              expect = Nothing
            }
            continue end, rest, state
          }
          (re"^[.:]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^,", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^[(){}\[\];]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Nothing
            continue at + 1, rest, state
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            continue end, rest, state
          }
        }
    }
  }
}
