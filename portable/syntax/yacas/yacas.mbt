///|
/// Yacas as a `Mode[State]`.
///
/// Block comments and strings survive a line end; the state says which one
/// is open.
///
/// Within a line, a name before `(` is a call, built in when capitalized
/// (Yacas capitalizes its own functions), and the `n` of a pattern `_n` or
/// `n_IsInteger` is a declaration. `10 #` before a rule is its precedence.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("yacas", initial=Code, tokenize_line~)
}

///|
/// The Yacas mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  Comment
  Str
}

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
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// How much of the operator run `run`, a prefix of `view`, is operator: it
/// stops where a comment, a number `.5` or a pattern `_n` starts.
fn operator_length(run : StringView, view : StringView) -> Int32 {
  for i in 1..<run.length() {
    match view[i:] {
      ['/', '*' | '/', ..]
      | ['.', '0'..<='9', ..]
      | ['_', 'a'..<='z' | 'A'..<='Z' | '$' | '\'', ..] => return i
      _ => ()
    }
  }
  run.length()
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  for at = 0, view = line, state = state {
    match state {
      Comment =>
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
            continue at + 2, rest, Comment
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, Str
          }
          // A rule's precedence: `10 # f(_n) <-- ...`.
          (re"^[0-9]+ *#", after=rest) => {
            let end = line.length() - rest.length()
            sink.push(at, end, meta)
            continue end, rest, state
          }
          (
            re"^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          // A pattern variable, with an optional predicate: `_n`, `n_IsInteger`.
          (re"^_[a-zA-Z$'][a-zA-Z0-9$']*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, at + 1, operator)
            sink.push(at + 1, end, variable.add(Declaration))
            continue end, rest, state
          }
          (
            re"^[a-zA-Z$'][a-zA-Z0-9$']*_[a-zA-Z$'][a-zA-Z0-9$']*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let blank = at + s.find("_").unwrap()
            sink.push(at, blank, variable.add(Declaration))
            sink.push(blank, blank + 1, operator)
            sink.push(blank + 1, end, function)
            continue end, rest, state
          }
          (re"^[a-zA-Z$'][a-zA-Z0-9$']*" as s, after=rest) => {
            let end = at + s.length()
            let call = lexmatch rest {
              (re"^[ \t]*\(", after=_) => true
              _ => false
            }
            let tag = if !call {
              variable
            } else if s[0] is ('A'..<='Z') {
              function.add(Builtin)
            } else {
              function
            }
            sink.push(at, end, tag)
            continue end, rest, state
          }
          (re"^[\[\](){},;]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^[\\+\-*/.:@~=><&|`\^?!%#_]+" as s, after=_) => {
            let end = at + operator_length(s, view)
            sink.push(at, end, operator)
            continue end, line[end:], state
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
