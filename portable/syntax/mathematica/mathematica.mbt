///|
/// The Wolfram Language (Mathematica) as a `Mode[State]`.
///
/// Comments `(* ... *)` nest and survive a line end, and so do strings: the
/// state says which is open, with the comment's depth.
///
/// Within a line, a symbol before `[` is a call, a pattern name such as the
/// `x` of `x_` or `x : _` is a declaration, and capitalized and `$` symbols
/// are built in (the language reserves capitalized names for its own).
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("mathematica", initial=Code, tokenize_line~)
}

///|
/// The Mathematica mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  /// A comment, with its nesting depth (at least 1).
  Comment(Int32)
  /// A string.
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
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
/// Capitalized and `$` symbols belong to the system (`Sin`, `$Version`);
/// a context path such as `` System`Sin `` is judged by its last part.
fn is_system(symbol : StringView) -> Bool {
  let symbol = if symbol is [.. rest, '`'] { rest } else { symbol }
  let mut last = 0
  for i in 0..<symbol.length() {
    if symbol[i] == '`' {
      last = i + 1
    }
  }
  last < symbol.length() && symbol[last] is ('A'..<='Z' | '$')
}

///|
/// The tag of a symbol, from what follows it.
fn symbol_tag(symbol : StringView, rest : StringView) -> @syntax.Tag {
  let call = rest is ['[', ..] && !(rest is ['[', '[', ..])
  match (call, is_system(symbol)) {
    (true, true) => function.add(Builtin)
    (true, false) => function
    (false, true) => variable.add(Builtin)
    (false, false) => variable
  }
}

///|
/// Whether `rest` (after a symbol and spaces) starts a named pattern's `:`,
/// as in `n : _Integer`, rather than `::`, `:=`, `:>` or `:~`.
fn is_pattern_colon(rest : StringView) -> Bool {
  lexmatch rest {
    (re"^[ \t]*:[^:=>~]", after=_) => true
    (re"^[ \t]*:$", after=_) => true
    _ => false
  }
}

///|
/// How much of the operator run `run`, a prefix of `view`, is operator: it
/// stops where a blank `_`, a number `.5` or a named character `\[` starts.
fn operator_length(run : StringView, view : StringView) -> Int32 {
  for i in 1..<run.length() {
    match view[i:] {
      ['_', ..] | ['.', '0'..<='9', ..] | ['\\', '[', ..] => return i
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
      Comment(depth) =>
        lexmatch view {
          re"^$" => break state
          (re"^\(\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Comment(depth + 1)
          }
          (re"^\*\)", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2,
              rest,
              if depth == 1 {
                Code
              } else {
                Comment(depth - 1)
              }
          }
          (re"^[^(*]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, state
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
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
          (
            re"^\\(?:\[[A-Za-z0-9]+\]|:[0-9a-fA-F]{4}|[0-7]{3}|.)?" as s,
            after=rest,
          ) => {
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
          (re"^\(\*", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, Comment(1)
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, Str
          }
          // `2^^101`, with an optional precision and exponent.
          (
            re"^[0-9]+\^\^(?:[.][A-Za-z0-9]+|[A-Za-z0-9]+[.][A-Za-z0-9]*|[A-Za-z0-9]+)(?:`(?:`?(?:[.][0-9]+|[0-9]+[.][0-9]*|[0-9]+))?)?(?:\*\^[+\-]?[0-9]+)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          (
            re"^(?:[.][0-9]+|[0-9]+[.][0-9]*|[0-9]+)(?:`(?:`?(?:[.][0-9]+|[0-9]+[.][0-9]*|[0-9]+))?)?(?:\*\^[+\-]?[0-9]+)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          // `f::usage` documents `f`; `f::tag` is a message name.
          (
            re"^[a-zA-Z$][a-zA-Z0-9$]*(?:`[a-zA-Z0-9$]+)*::usage" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, meta)
            continue end, rest, state
          }
          (
            re"^[a-zA-Z$][a-zA-Z0-9$]*(?:`[a-zA-Z0-9$]+)*::[a-zA-Z$][a-zA-Z0-9$]*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, state
          }
          // A pattern: `x_`, `x__Integer`, `x_.`; the name is bound here.
          (
            re"^([a-zA-Z$][a-zA-Z0-9$]*)(_{1,3}\.?)([a-zA-Z$][a-zA-Z0-9$]*(?:`[a-zA-Z0-9$]+)*)?" as s,
            after=rest,
          ) => {
            let name = s.find("_").unwrap()
            let head = name +
              s[name:]
              .find_by(c => c != '_' && c != '.')
              .unwrap_or(s.length() - name)
            sink.push(at, at + name, declaration)
            sink.push(at + name, at + head, operator)
            sink.push(at + head, at + s.length(), type_)
            let end = at + s.length()
            continue end, rest, state
          }
          // A blank with a head: `_Integer`, `__`, `_.`.
          (
            re"^_{1,3}\.?[a-zA-Z$][a-zA-Z0-9$]*(?:`[a-zA-Z0-9$]+)*" as s,
            after=rest,
          ) => {
            let head = s.find_by(c => c != '_' && c != '.').unwrap()
            sink.push(at, at + head, operator)
            sink.push(at + head, at + s.length(), type_)
            let end = at + s.length()
            continue end, rest, state
          }
          (re"^\\\[[a-zA-Z$][a-zA-Z0-9$]*\]" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, state
          }
          // Slots: `#`, `#1`, `##`, `#name`.
          (re"^#[a-zA-Z$][a-zA-Z0-9$]*|^#+[0-9]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, state
          }
          (
            re"^`?[a-zA-Z$][a-zA-Z0-9$]*(?:`[a-zA-Z$][a-zA-Z0-9$]*)*`?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let tag = if is_pattern_colon(rest) {
              declaration
            } else {
              symbol_tag(s, rest)
            }
            sink.push(at, end, tag)
            continue end, rest, state
          }
          (re"^[\[\](){},]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, state
          }
          (re"^[\\+\-*/;.:@~=><&|`'\^?!%_]+" as s, after=_) => {
            let end = at + operator_length(s, view)
            sink.push(at, end, operator)
            continue end, line[end:], state
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest, state
        }
    }
  }
}
