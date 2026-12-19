///|
/// The ML family as a `Mode[State]`: OCaml, F# and Standard ML, chosen by
/// `dialect` when the mode is built. A nested `(* *)` comment and a string
/// can span lines; so can OCaml's `{id| |id}` and F#'s `"""` and `@""`
/// strings. The state says which is open.
///
/// Within a line: the name after `let`, `and`, `val`, `fun` or `member` is
/// a declaration (a function when parameters follow it), the name after
/// `type`, `module`, `exception` and the like is a type declaration,
/// `Module.` before a name is a qualifier, `~label` and `?label` are
/// labelled arguments, and `'a` is a type variable.
pub fn mode(dialect~ : Dialect = OCaml) -> @syntax.Mode[State] {
  let name = match dialect {
    OCaml => "ocaml"
    FSharp => "fsharp"
    SML => "sml"
  }
  @syntax.Mode::new(name, initial=Code, tokenize_line=(line, state, sink) => {
    tokenize_line(dialect, line, state, sink)
  })
}

///|
/// The OCaml mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Which language of the family to highlight.
#derive(Eq, Hash, Debug)
pub(all) enum Dialect {
  OCaml
  FSharp
  SML
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `(* *)` comment, `depth` levels deep.
  Comment(doc~ : Bool, depth~ : Int32)
  /// Inside a `"` string.
  Text
  /// Inside an OCaml `{id|` string, closed by `|id}`.
  Quoted(String)
  /// Inside an F# `"""` string.
  Triple
  /// Inside an F# `@"` string.
  Verbatim
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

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
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
/// What a word is in a dialect.
priv enum Word {
  Keyword
  /// A keyword after which a name is bound.
  Binder
  /// A keyword after which a type or module name is declared.
  TypeBinder
  /// `and`, which repeats the binder before it.
  And
  /// A keyword that may stand between a binder and its name.
  Modifier
  WordOperator
  BuiltinType
  BuiltinFunction
  Name
}

///|
fn classify(dialect : Dialect, word : StringView) -> Word {
  match word {
    "let" | "val" => return Binder
    "fun" if dialect == SML => return Binder
    "type" | "exception" => return TypeBinder
    "and" if dialect != FSharp => return And
    "rec" => return Modifier
    "as"
    | "do"
    | "else"
    | "end"
    | "fun"
    | "functor"
    | "if"
    | "in"
    | "include"
    | "of"
    | "open"
    | "struct"
    | "then"
    | "while"
    | "with"
    | "true"
    | "false" => return Keyword
    _ => ()
  }
  match dialect {
    OCaml =>
      match word {
        "module" | "class" | "method" => TypeBinder
        "external" => Binder
        "mutable" | "private" | "virtual" | "nonrec" => Modifier
        "assert"
        | "begin"
        | "constraint"
        | "done"
        | "downto"
        | "for"
        | "function"
        | "initializer"
        | "inherit"
        | "lazy"
        | "match"
        | "new"
        | "object"
        | "sig"
        | "to"
        | "try"
        | "value"
        | "when" => Keyword
        "asr" | "land" | "lor" | "lsl" | "lsr" | "lxor" | "mod" | "or" =>
          WordOperator
        "int"
        | "float"
        | "bool"
        | "char"
        | "string"
        | "unit"
        | "bytes"
        | "list"
        | "array"
        | "option"
        | "exn"
        | "ref" => BuiltinType
        "raise"
        | "raise_notrace"
        | "failwith"
        | "invalid_arg"
        | "ignore"
        | "fst"
        | "snd"
        | "not"
        | "exit"
        | "print_string"
        | "print_endline"
        | "print_int"
        | "print_newline"
        | "string_of_int"
        | "int_of_string" => BuiltinFunction
        _ => Name
      }
    FSharp =>
      match word {
        "member"
        | "override"
        | "abstract"
        | "default"
        | "use"
        | "let!"
        | "use!" => Binder
        "module" | "namespace" | "interface" | "class" | "inherit" | "new" =>
          TypeBinder
        "mutable" | "inline" | "private" | "internal" | "public" | "static" =>
          Modifier
        "and" => And
        "assert"
        | "base"
        | "begin"
        | "delegate"
        | "do!"
        | "done"
        | "downcast"
        | "downto"
        | "elif"
        | "extern"
        | "finally"
        | "for"
        | "function"
        | "global"
        | "lazy"
        | "match"
        | "match!"
        | "null"
        | "return"
        | "return!"
        | "select"
        | "to"
        | "try"
        | "upcast"
        | "void"
        | "when"
        | "yield"
        | "yield!"
        | "const"
        | "fixed"
        | "sig" => Keyword
        "not"
        | "raise"
        | "failwith"
        | "printfn"
        | "printf"
        | "sprintf"
        | "ignore" => BuiltinFunction
        "int"
        | "string"
        | "float"
        | "bool"
        | "char"
        | "unit"
        | "obj"
        | "byte"
        | "decimal"
        | "list"
        | "seq"
        | "option"
        | "List"
        | "Seq"
        | "Map"
        | "Set"
        | "Option"
        | "Array"
        | "Async" => BuiltinType
        _ => Name
      }
    SML =>
      match word {
        "fn" => Keyword
        "datatype"
        | "abstype"
        | "eqtype"
        | "structure"
        | "signature"
        | "functor" => TypeBinder
        "andalso"
        | "case"
        | "handle"
        | "infix"
        | "infixr"
        | "local"
        | "nonfix"
        | "op"
        | "orelse"
        | "raise"
        | "withtype"
        | "sharing"
        | "sig"
        | "where" => Keyword
        "int"
        | "real"
        | "string"
        | "char"
        | "bool"
        | "unit"
        | "list"
        | "option"
        | "exn" => BuiltinType
        "div" | "mod" | "o" | "before" => WordOperator
        _ => Name
      }
  }
}

///|
/// Scan a `(* *)` comment from `at`, `depth` levels deep.
fn block(
  line : StringView,
  at : Int32,
  doc : Bool,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let tag = if doc { doc_comment } else { comment }
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '(' && i + 1 < n && line[i + 1] == '*' {
      depth += 1
      i += 2
    } else if line[i] == '*' && i + 1 < n && line[i + 1] == ')' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, tag)
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, tag)
  (n, Comment(doc~, depth~))
}

///|
/// The length of the escape sequence at the start of `view`, a backslash.
fn escape_length(view : StringView) -> Int32 {
  lexmatch view with longest {
    (
      re"^\\(?:[0-9]{3}|x[0-9a-fA-F]{2}|o[0-7]{3}|u[{][0-9a-fA-F]+[}]|u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8})" as s,
      after=_,
    ) => s.length()
    (re"^\\." as s, after=_) => s.length()
    _ => 1
  }
}

///|
/// How a string writes the characters it cannot hold.
priv enum Escapes {
  /// `\n`, `\"` and the like.
  Backslash
  /// `""` for a quote, as in F#'s `@""` strings.
  Doubled
  /// Nothing can be escaped.
  Raw
}

///|
/// Scan a string from `at` to `close`. Returns where the code resumes and
/// whether the string closed.
fn quoted(
  line : StringView,
  at : Int32,
  close : StringView,
  escapes : Escapes,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if escapes is Doubled && line[i:].has_prefix("\"\"") {
      sink.push(i, i + 2, escape)
      i += 2
      continue
    }
    if escapes is Backslash && line[i] == '\\' {
      let size = escape_length(line[i:])
      sink.push(i, i + size, escape)
      i += size
      continue
    }
    if line[i:].has_prefix(close) {
      sink.push(i, i + close.length(), string)
      return (i + close.length(), true)
    }
    sink.push(i, i + 1, string)
    i += 1
  }
  (n, false)
}

///|
/// Resume a multi-line string or comment from the start of a line.
fn resume_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  match state {
    Code => (0, Code)
    Comment(doc~, depth~) => block(line, 0, doc, depth, sink)
    Text => close(quoted(line, 0, "\"", Backslash, sink), state)
    Triple => close(quoted(line, 0, "\"\"\"", Raw, sink), state)
    Verbatim => close(quoted(line, 0, "\"", Doubled, sink), state)
    Quoted(id) => close(quoted(line, 0, "|\{id}}", Raw, sink), state)
  }
}

///|
fn close(result : (Int32, Bool), open : State) -> (Int32, State) {
  let (end, closed) = result
  (end, if closed { Code } else { open })
}

///|
/// Whether a binding's name is a function: something other than `=` or
/// `:` follows it.
fn has_parameters(rest : StringView) -> Bool {
  lexmatch rest {
    (re"^[ \t]*(?:[=:,)]|->)", after=_) => false
    re"^[ \t]*$" => false
    _ => true
  }
}

///|
/// What a dialect-specific token did.
priv enum Step {
  /// No dialect-specific token here.
  Skip
  /// A token ends at this offset.
  Next(Int32)
  /// A token runs past the end of the line, leaving this state.
  Stop(State)
  /// A token runs to the end of the line.
  EndLine
}

///|
/// The tokens only some dialects have, at `at`.
fn special(
  dialect : Dialect,
  line : StringView,
  at : Int32,
  view : StringView,
  sink : @syntax.TokenSink,
) -> Step {
  match dialect {
    FSharp => {
      if view.has_prefix("//") {
        let tag = if view.has_prefix("///") { doc_comment } else { comment }
        sink.push(at, line.length(), tag)
        return EndLine
      }
      if at == 0 && view is ['#', 'a'..<='z', ..] {
        sink.push(at, line.length(), meta)
        return EndLine
      }
      if view.has_prefix("\"\"\"") {
        sink.push(at, at + 3, string)
        let (end, closed) = quoted(line, at + 3, "\"\"\"", Raw, sink)
        return if closed { Next(end) } else { Stop(Triple) }
      }
      if view.has_prefix("@\"") {
        sink.push(at, at + 2, string)
        let (end, closed) = quoted(line, at + 2, "\"", Doubled, sink)
        return if closed { Next(end) } else { Stop(Verbatim) }
      }
    }
    SML =>
      if view.has_prefix("#\"") {
        sink.push(at, at + 2, string)
        let (end, _) = quoted(line, at + 2, "\"", Backslash, sink)
        return Next(end)
      }
    OCaml =>
      lexmatch view with longest {
        (re"^[{][a-z_]*\|" as s, after=_) => {
          let id = s[1:s.length() - 1].to_owned()
          let end = at + s.length()
          sink.push(at, end, string)
          let (end, closed) = quoted(line, end, "|\{id}}", Raw, sink)
          return if closed { Next(end) } else { Stop(Quoted(id)) }
        }
        (re"^[~?][a-z_][a-zA-Z0-9_']*" as s, after=_) => {
          // A labelled argument.
          sink.push(at, at + s.length(), attribute)
          return Next(at + s.length())
        }
        (re"^`[A-Za-z_][a-zA-Z0-9_']*" as s, after=_) => {
          // A polymorphic variant.
          sink.push(at, at + s.length(), type_)
          return Next(at + s.length())
        }
        _ => ()
      }
  }
  Skip
}

///|
/// What the keyword before the next name asks of it.
#derive(Eq)
priv enum Expect {
  Nothing
  Binding
  TypeName
}

///|
fn tokenize_line(
  dialect : Dialect,
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let (start, state) = resume_line(line, state, sink)
  guard state is Code else { return state }
  let mut expect = Nothing
  // The binder `and` repeats.
  let mut last = Nothing
  for at = start, view = line[start:] {
    match special(dialect, line, at, view, sink) {
      Skip => ()
      Next(end) => {
        expect = Nothing
        continue end, line[end:]
      }
      Stop(state) => return state
      EndLine => break
    }
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => continue at + s.length(), rest
      (re"^[(][*][)]", after=rest) => {
        // `(*)` is the multiplication operator.
        sink.push(at, at + 1, punctuation)
        sink.push(at + 1, at + 2, operator)
        sink.push(at + 2, at + 3, punctuation)
        continue at + 3, rest
      }
      (re"^[(][*]" as s, after=_) => {
        // `(**` opens a doc comment, even at the end of a line; `(**)` and
        // `(***` do not.
        let doc = line[at:] is ['(', '*', '*', .. rest] &&
          !(rest is [')' | '*', ..])
        ignore(s)
        let (end, next) = block(line, at, doc, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, closed) = quoted(line, at + 1, "\"", Backslash, sink)
        guard closed else { return Text }
        continue end, line[end:]
      }
      (
        re"^'(?:[^'\\]|\\(?:[0-9]{3}|x[0-9a-fA-F]{2}|o[0-7]{3}|u[{][0-9a-fA-F]+[}]|u[0-9a-fA-F]{4}|.))'B?" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, at + 1, string)
        if s[1] == '\\' {
          sink.push(at + 1, at + s.length() - 1, escape)
        } else {
          sink.push(at + 1, at + s.length() - 1, string)
        }
        sink.push(at + s.length() - 1, end, string)
        continue end, rest
      }
      (re"^''?[a-zA-Z_][a-zA-Z0-9_']*" as s, after=rest) => {
        // A type variable.
        let end = at + s.length()
        sink.push(at, end, type_)
        continue end, rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)(?:[lLnsuyUYmMfF]+)?" as s,
        after=rest,
      ) => {
        // `1..2` is a range, not `1.` then `.2`.
        if s.has_suffix(".") && rest is ['.', ..] {
          let size = s.length() - 1
          sink.push(at, at + size, number)
          continue at + size, view[size:]
        }
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (re"^[a-zA-Z_][a-zA-Z0-9_']*!?" as s, after=rest) => {
        // `let!` and friends are F# words; elsewhere `!` is an operator.
        let (s, rest) = if s.has_suffix("!") &&
          (dialect != FSharp || classify(dialect, s) is Name) {
          (s[:s.length() - 1], view[s.length() - 1:])
        } else {
          (s, rest)
        }
        let end = at + s.length()
        let after_dot = at > 0 && line[at - 1] == '.'
        let word = if after_dot { Name } else { classify(dialect, s) }
        match word {
          Binder => {
            sink.push(at, end, keyword)
            expect = Binding
            last = Binding
            continue end, rest
          }
          TypeBinder => {
            sink.push(at, end, keyword)
            expect = TypeName
            last = TypeName
            continue end, rest
          }
          And => {
            sink.push(at, end, keyword)
            expect = last
            continue end, rest
          }
          Modifier => {
            sink.push(at, end, keyword)
            continue end, rest
          }
          Keyword => {
            sink.push(at, end, keyword)
            expect = Nothing
            continue end, rest
          }
          WordOperator => {
            sink.push(at, end, operator)
            expect = Nothing
            continue end, rest
          }
          _ => ()
        }
        let capital = s[0] is ('A'..<='Z')
        // `Module.name`: a qualifier, not a constructor.
        if capital &&
          rest is ['.', c, ..] &&
          c is ('a'..<='z' | 'A'..<='Z' | '_') {
          sink.push(at, end + 1, meta)
          continue end + 1, rest[1:]
        }
        // F#'s `member this.Name`: the self name, then the member.
        if expect == Binding && rest is ['.', ..] {
          sink.push(at, end, variable)
          continue end, rest
        }
        let tag = match (expect, word) {
          (Binding, _) =>
            if has_parameters(rest) {
              function.add(Declaration)
            } else {
              variable.add(Declaration)
            }
          (TypeName, _) => type_.add(Declaration)
          (_, BuiltinType) => type_.add(Builtin)
          (_, BuiltinFunction) => function.add(Builtin)
          _ => if capital { type_ } else { variable }
        }
        expect = Nothing
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^(?:[.][.]?|[,;]+|[(){}\[\]])" as s, after=rest) => {
        let end = at + s.length()
        let tag = if s == ".." { operator } else { punctuation }
        sink.push(at, end, tag)
        // `this.Name` keeps the binding open.
        if s != "." {
          expect = Nothing
        }
        continue end, rest
      }
      (re"^[+\-*/&%=<>!?|@.~:\^$#]+" as s, after=rest) => {
        let end = at + s.length()
        let tag = if s == ":" { punctuation } else { operator }
        sink.push(at, end, tag)
        expect = Nothing
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        expect = Nothing
        continue end, rest
      }
    }
  }
  Code
}
