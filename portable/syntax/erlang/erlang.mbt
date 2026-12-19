///|
/// Erlang as a `Mode[State]`. A string or a quoted atom can span lines;
/// the state says which is open.
///
/// Within a line: `-module` and the other attributes at column 0 are meta,
/// the name a `-type`, `-record` or `-define` declares is a declaration, a
/// clause head at column 0 is a function declaration, a name before `(`
/// or `/arity` is a function, `mod:` before one is a module qualifier,
/// `?MACRO` is meta, `#rec` is a record type and `.field` a property.
/// Atoms are read-only variables; `true` and `false` are keywords.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("erlang", initial=Code, tokenize_line~)
}

///|
/// The Erlang mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `"` string.
  Text
  /// Inside a `'` quoted atom.
  Atom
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
let atom : @syntax.Tag = variable.add(Readonly)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// The length of the escape sequence at the start of `view`, a backslash.
fn escape_length(view : StringView) -> Int32 {
  lexmatch view with longest {
    (
      re"^\\(?:[0-7]{1,3}|x[0-9a-fA-F]{2}|x[{][0-9a-fA-F]+[}]|\^[a-zA-Z@\[\\\]\^_?])" as s,
      after=_,
    ) => s.length()
    (re"^\\." as s, after=_) => s.length()
    _ => 1
  }
}

///|
/// Scan a string or quoted atom from `at` up to `quote` with `tag`.
/// Returns where the code resumes and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  quote : UInt16,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let size = escape_length(line[i:])
      sink.push(i, i + size, escape)
      i += size
      continue
    }
    sink.push(i, i + 1, tag)
    i += 1
    if line[i - 1] == quote {
      return (i, true)
    }
  }
  (n, false)
}

///|
/// Where the quote that closes a literal starting at `at` ends, if it
/// closes on this line.
fn closing(line : StringView, at : Int32, quote : UInt16) -> Int32? {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      i += 2
    } else if line[i] == quote {
      return Some(i + 1)
    } else {
      i += 1
    }
  }
  None
}

///|
fn keyword_word(word : StringView) -> Bool {
  word
  is ("after"
  | "begin"
  | "case"
  | "catch"
  | "cond"
  | "end"
  | "fun"
  | "if"
  | "let"
  | "of"
  | "query"
  | "receive"
  | "try"
  | "when"
  | "maybe"
  | "else"
  | "true"
  | "false")
}

///|
fn operator_word(word : StringView) -> Bool {
  word
  is ("and"
  | "andalso"
  | "band"
  | "bnot"
  | "bor"
  | "bsl"
  | "bsr"
  | "bxor"
  | "div"
  | "not"
  | "or"
  | "orelse"
  | "rem"
  | "xor")
}

///|
/// What follows a name, past spaces: a call, a `/arity` reference or a
/// `mod:` qualifier.
priv enum Follow {
  Call
  Arity
  Qualifier
  Other
}

///|
fn follow(rest : StringView) -> Follow {
  lexmatch rest {
    (re"^[ \t]*\(", after=_) => Call
    (re"^/[0-9]", after=_) => Arity
    (re"^[ \t]*:[^:=]", after=_) => Qualifier
    re"^[ \t]*:$" => Qualifier
    _ => Other
  }
}

///|
/// What the attribute before the next name asks of it.
#derive(Eq)
priv enum Expect {
  Nothing
  TypeName
  MacroName
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Text =>
      match quoted(line, 0, '"', string, sink) {
        (end, true) => end
        _ => return Text
      }
    Atom =>
      match quoted(line, 0, '\'', atom, sink) {
        (end, true) => end
        _ => return Atom
      }
  }
  let mut expect = Nothing
  // The module before `:` was `erlang`.
  let mut erlang_module = false
  for at = start, view = line[start:] {
    let after_erlang = erlang_module
    erlang_module = false
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => {
        erlang_module = after_erlang
        continue at + s.length(), rest
      }
      (re"^%.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^-[ \t]*[a-z][a-zA-Z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        if at != 0 {
          sink.push(at, at + 1, operator)
          continue at + 1, view[1:]
        }
        sink.push(at, end, meta)
        let name = s[1:].trim_start()
        expect = if name is ("type" | "opaque" | "record") {
          TypeName
        } else if name is "define" {
          MacroName
        } else {
          Nothing
        }
        continue end, rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, closed) = quoted(line, at + 1, '"', string, sink)
        guard closed else { return Text }
        continue end, line[end:]
      }
      (re"^'", after=_) => {
        // `'f'(` and `'f'/1` name functions.
        let tag = match closing(line, at + 1, '\'') {
          Some(end) if follow(line[end:]) is (Call | Arity) => function
          _ => atom
        }
        sink.push(at, at + 1, tag)
        let (end, closed) = quoted(line, at + 1, '\'', tag, sink)
        guard closed else { return Atom }
        continue end, line[end:]
      }
      (
        re"^\$(?:\\(?:[0-7]{1,3}|x[0-9a-fA-F]{2}|x[{][0-9a-fA-F]+[}]|\^.|.)|.)" as s,
        after=rest,
      ) => {
        // A character is a number.
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (
        re"^(?:[0-9]+#[0-9a-zA-Z]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*(?:[eE][+\-]?[0-9]+)?)?)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (re"^\?\??[a-zA-Z_][a-zA-Z0-9_@]*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (re"^#[ \t]*[a-z][a-zA-Z0-9_@]*" as s, after=rest) => {
        // A record name.
        let end = at + s.length()
        sink.push(at, at + 1, punctuation)
        sink.push(end - s[1:].trim_start().length(), end, type_)
        continue end, rest
      }
      (re"^[A-Z_][a-zA-Z0-9_@]*" as s, after=rest) => {
        let end = at + s.length()
        if expect == MacroName {
          sink.push(at, end, meta.add(Declaration))
        } else {
          sink.push(at, end, variable)
        }
        expect = Nothing
        continue end, rest
      }
      (re"^[a-z][a-zA-Z0-9_@]*" as s, after=rest) => {
        let end = at + s.length()
        let tag = if keyword_word(s) {
          keyword
        } else if operator_word(s) {
          operator
        } else if expect == TypeName {
          type_.add(Declaration)
        } else if expect == MacroName {
          meta.add(Declaration)
        } else {
          match follow(rest) {
            Call if at == 0 => function.add(Declaration)
            Call | Arity =>
              if builtin_function(s) &&
                (after_erlang || !(at > 0 && line[at - 1] == ':')) {
                function.add(Builtin)
              } else {
                function
              }
            Qualifier => {
              erlang_module = s == "erlang"
              meta
            }
            Other => if at > 0 && line[at - 1] == '.' { property } else { atom }
          }
        }
        expect = Nothing
        sink.push(at, end, tag)
        continue end, rest
      }
      (
        re"^(?:=:=|=/=|==|/=|=<|>=|<-|<=|->|=>|:=|::|\|\||\+\+|--|[+\-*/=<>!|])" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^:", after=rest) => {
        sink.push(at, at + 1, punctuation)
        erlang_module = after_erlang
        continue at + 1, rest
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
