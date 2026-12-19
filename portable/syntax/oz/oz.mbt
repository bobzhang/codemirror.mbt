///|
/// Oz (Mozart) as a `Mode[State]`.
///
/// Block comments, strings and quoted atoms survive a line end; the state
/// says which one is open.
///
/// Within a line, the name after `proc {`, `fun {` and `meth` is a function
/// declaration and the name after `class` a type declaration; the first
/// name inside `{ }` is the procedure applied. Capitalized names are
/// variables and lowercase names atoms, quoted or not.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("oz", initial=Code, tokenize_line~)
}

///|
/// The Oz mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum State {
  Code
  Comment
  /// A `"` string.
  Str
  /// A `'` quoted atom.
  Atom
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
let atom : @syntax.Tag = variable.add(Readonly)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("andthen"
  | "at"
  | "attr"
  | "case"
  | "catch"
  | "choice"
  | "class"
  | "cond"
  | "declare"
  | "define"
  | "dis"
  | "div"
  | "do"
  | "else"
  | "elsecase"
  | "elseif"
  | "elseof"
  | "end"
  | "export"
  | "false"
  | "feat"
  | "finally"
  | "for"
  | "from"
  | "fun"
  | "functor"
  | "if"
  | "import"
  | "in"
  | "lazy"
  | "local"
  | "lock"
  | "meth"
  | "mod"
  | "nil"
  | "not"
  | "of"
  | "or"
  | "orelse"
  | "prepare"
  | "proc"
  | "prop"
  | "raise"
  | "require"
  | "self"
  | "skip"
  | "suchthat"
  | "then"
  | "thread"
  | "true"
  | "try"
  | "unit"
  | "with"
  // Gump scanners and parsers.
  | "lex"
  | "mode"
  | "parser"
  | "prod"
  | "scanner"
  | "syn"
  | "token")
}

///|
/// What the next name means.
priv enum Expect {
  Nothing
  /// After `proc` or `fun`, before `{`.
  Brace
  /// After `proc {` or `fun {`.
  ProcName
  /// After `meth`.
  MethodName
  /// After `class`.
  ClassName
  /// After `{`: the procedure applied.
  Callee
}

///|
fn quoted(
  view : StringView,
  at : Int32,
  close : UInt16,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let mut run = at
  for i = 0; i < view.length(); {
    let c = view[i]
    if c == close {
      sink.push(run, at + i + 1, tag)
      return (at + i + 1, true)
    }
    if c == '\\' {
      sink.push(run, at + i, tag)
      let n = if i + 1 < view.length() { 2 } else { 1 }
      sink.push(at + i, at + i + n, escape)
      run = at + i + n
      continue i + n
    }
    continue i + 1
  }
  sink.push(run, at + view.length(), tag)
  (at + view.length(), false)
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
      Str | Atom => {
        let (close, tag) : (UInt16, @syntax.Tag) = if state is Str {
          ('"', string)
        } else {
          ('\'', atom)
        }
        let (end, closed) = quoted(view, at, close, tag, sink)
        if !closed {
          break state
        }
        continue end, line[end:], Code
      }
      Code => {
        let callee = expect
        if !(view is [' ' | '\t', ..]) && expect is Callee {
          expect = Nothing
        }
        lexmatch view {
          re"^$" => break state
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, state
          (re"^%.*" as s, after=rest) => {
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
          (re"^'", after=rest) => {
            let tag = if callee is MethodName {
              function.add(Declaration)
            } else {
              atom
            }
            sink.push(at, at + 1, tag)
            let (end, closed) = quoted(rest, at + 1, '\'', tag, sink)
            expect = Nothing
            if !closed {
              break Atom
            }
            continue end, line[end:], state
          }
          (
            re"^~?(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]*)?(?:[eE]~?[0-9]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, state
          }
          (re"^(?:[A-Z][A-Za-z0-9_]*|`[^`]*`)" as s, after=rest) => {
            let end = at + s.length()
            let tag = match callee {
              ProcName | MethodName => function.add(Declaration)
              ClassName => type_.add(Declaration)
              Callee => function
              _ => variable
            }
            sink.push(at, end, tag)
            expect = Nothing
            continue end, rest, state
          }
          (re"^[a-z][A-Za-z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            if is_keyword(s) {
              sink.push(at, end, keyword)
              expect = match s {
                "proc" | "fun" => Brace
                "meth" => MethodName
                "class" => ClassName
                _ => Nothing
              }
              continue end, rest, state
            }
            let tag = match callee {
              MethodName => function.add(Declaration)
              Callee => function
              // A feature selected with `.`: `A.x`.
              _ if at > 0 && line[at - 1] == '.' => property
              _ =>
                lexmatch rest {
                  // A record feature: `x: 1`.
                  (re"^:[^:=]", after=_) => property
                  re"^:$" => property
                  _ => atom
                }
            }
            sink.push(at, end, tag)
            expect = Nothing
            continue end, rest, state
          }
          (re"^\[\]", after=rest) => {
            sink.push(at, at + 2, keyword)
            continue at + 2, rest, state
          }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = if callee is Brace { ProcName } else { Callee }
            continue at + 1, rest, state
          }
          (re"^\$", after=rest) => {
            sink.push(at, at + 1, operator)
            expect = Nothing
            continue at + 1, rest, state
          }
          (re"^[}()\[\],]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Nothing
            continue at + 1, rest, state
          }
          (
            re"^(?::::|\.\.\.|=<:|>=:|<-|:=|=<|>=|<=|<:|>:|=:|\\=|!!|==|::|[\^@!|<>#.*\-+\\/=:?~])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            expect = Nothing
            continue end, rest, state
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
}
