///|
/// ECL (HPCC Systems) as a `Mode[State]`. ECL is case-insensitive.
///
/// Block comments survive a line end, and so does a string whose line ends
/// in a backslash; the state says which one is open.
///
/// Within a line, a name before `:=` is a definition, built-in functions
/// and actions before `(` are calls, and a data type with a size such as
/// `STRING20` or `UNSIGNED4` is a built-in type; the name after a type is a
/// declaration. `#option` and the other
/// template words are meta.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("ecl", initial=Code, tokenize_line~)
}

///|
/// The ECL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  Comment
  /// A string continued by a backslash, with its quote.
  Str(UInt16)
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
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// A data type followed by its size: `STRING20`, `UNSIGNED4`, `REAL8`.
fn is_sized_type(word : StringView) -> Bool {
  let mut stem = word.length()
  while stem > 0 && word[stem - 1] is ('0'..<='9' | '_') {
    stem -= 1
  }
  stem > 1 && stem < word.length() && word_class(word[:stem]) is Type
}

///|
/// The tag of a name, from its lowercase form and what follows it.
fn name_tag(lower : StringView, rest : StringView) -> @syntax.Tag {
  let call = lexmatch rest {
    (re"^[ \t]*\(", after=_) => true
    _ => false
  }
  let definition = lexmatch rest {
    (re"^[ \t]*:=", after=_) => true
    _ => false
  }
  if definition {
    return variable.add(Declaration)
  }
  match word_class(lower) {
    Type => type_.add(Builtin)
    Workflow | Reserved => keyword
    Action | Function => if call { function.add(Builtin) } else { keyword }
    Name if is_sized_type(lower) => type_.add(Builtin)
    Name => if call { function } else { variable }
  }
}

///|
/// Write the rest of a string after its opening quote and return where it
/// ends, with the state at that point.
fn quoted(
  view : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let mut run = at
  for i = 0; i < view.length(); {
    let c = view[i]
    if c == quote {
      sink.push(run, at + i + 1, string)
      return (at + i + 1, Code)
    }
    if c == '\\' {
      sink.push(run, at + i, string)
      if i + 1 == view.length() {
        sink.push(at + i, at + i + 1, escape)
        return (at + i + 1, Str(quote))
      }
      sink.push(at + i, at + i + 2, escape)
      run = at + i + 2
      continue i + 2
    }
    continue i + 1
  }
  sink.push(run, at + view.length(), string)
  (at + view.length(), Code)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  // Whether the token before is a data type: the name after it is the
  // field or parameter it declares, as in `STRING20 name;`.
  let mut after_type = false
  for at = 0, view = line, state = state {
    let typed = after_type
    if !(view is [' ' | '\t', ..]) {
      after_type = false
    }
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
      // A string continues only onto a line that is not empty: an empty
      // line has no backslash to continue it further.
      Str(_) if view.is_empty() => break if at == 0 { Code } else { state }
      Str(quote) => {
        let (end, next) = quoted(view, at, quote, sink)
        continue end, line[end:], next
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
          (re"^['\"]", after=rest) => {
            sink.push(at, at + 1, string)
            let (end, next) = quoted(rest, at + 1, view[0], sink)
            continue end, line[end:], next
          }
          (re"^#[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, meta)
            continue end, rest, state
          }
          (
            re"^(?:0[xX][0-9a-fA-F]+|[0-9][0-9a-fA-F]*[xX]|0[bB][01]+|[01]+[bB]|[0-9]+(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_$]*" as s, after=rest) => {
            let end = at + s.length()
            let tag = name_tag(s.to_lower(), rest)
            let tag = if typed && tag == variable {
              variable.add(Declaration)
            } else {
              tag
            }
            sink.push(at, end, tag)
            after_type = tag == type_.add(Builtin)
            continue end, rest, state
          }
          (re"^(?::=|<>|<=|>=|=>|!=|<<|>>|[+\-*&%=<>!?|/^])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            continue end, rest, state
          }
          (re"^[\[\]{}(),;:.]", after=rest) => {
            sink.push(at, at + 1, punctuation)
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
