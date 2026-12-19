///|
/// Pascal (Object Pascal, Delphi and Free Pascal) as a `Mode[State]`.
///
/// The state between lines is the comment left open, `{ }` or `(* *)`,
/// and the declaration section the line is in: inside `var`, `const` and
/// `type` sections a name at the start of a declaration is being declared.
/// A section ends at `begin`, a routine heading and the other keywords that
/// start a new part of a unit.
///
/// Keywords are case-insensitive. `{$...}` and `(*$...*)` compiler
/// directives are meta, `$FF`, `&17` and `%101` are numbers, `#13` is a
/// character literal, and the name after `program`, `procedure`, `function`
/// and the like is a declaration.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "pascal",
    initial={ comment: NoComment, section: Body, },
    tokenize_line~,
  )
}

///|
/// The Pascal mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
struct State {
  comment : Comment
  section : Section
}

///|
#derive(Eq, Hash, Debug)
priv enum Comment {
  NoComment
  /// Inside `{ }`; `directive` for `{$...}`.
  Brace(directive~ : Bool)
  /// Inside `(* *)`; `directive` for `(*$...*)`.
  Paren(directive~ : Bool)
}

///|
/// The declaration section a line is in.
#derive(Eq, Hash, Debug)
priv enum Section {
  Body
  Var
  Const
  Type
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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// What the next name means, from the keyword before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `program`, `unit` and `library`.
  UnitName
  /// After `procedure`, `function` and the like: `TFoo.Name` or `Name`.
  RoutineName
  /// After `uses`, up to `;`.
  Uses
}

///|
/// What a lowercased word is.
priv enum Word {
  Plain
  /// A keyword, with what it does to the next name and to the section.
  Key(Expect, Section?)
  /// A keyword operator: `and`, `div`, `mod` and the like.
  WordOperator
  BuiltinType
  BuiltinFunction
  BuiltinConstant
  /// `Self` and `Result`.
  BuiltinVariable
}

///|
fn classify(w : String) -> Word {
  match w {
    "program" | "unit" | "library" | "package" => Key(UnitName, Some(Body))
    "procedure" | "function" | "constructor" | "destructor" | "operator" =>
      Key(RoutineName, Some(Body))
    "uses" => Key(Uses, Some(Body))
    "var" | "threadvar" | "out" => Key(Nothing, Some(Var))
    "const" | "resourcestring" => Key(Nothing, Some(Const))
    "type" => Key(Nothing, Some(Type))
    "begin"
    | "implementation"
    | "initialization"
    | "finalization"
    | "label"
    | "exports" => Key(Nothing, Some(Body))
    "and"
    | "or"
    | "xor"
    | "not"
    | "div"
    | "mod"
    | "shl"
    | "shr"
    | "in"
    | "is"
    | "as" => WordOperator
    "absolute"
    | "abstract"
    | "alias"
    | "array"
    | "asm"
    | "assembler"
    | "bitpacked"
    | "break"
    | "case"
    | "cdecl"
    | "class"
    | "continue"
    | "cppdecl"
    | "cvar"
    | "default"
    | "deprecated"
    | "dispinterface"
    | "do"
    | "downto"
    | "dynamic"
    | "else"
    | "end"
    | "enumerator"
    | "except"
    | "experimental"
    | "export"
    | "external"
    | "far"
    | "file"
    | "finally"
    | "for"
    | "forward"
    | "generic"
    | "goto"
    | "helper"
    | "if"
    | "implements"
    | "index"
    | "inherited"
    | "inline"
    | "interface"
    | "interrupt"
    | "message"
    | "name"
    | "near"
    | "nil"
    | "nodefault"
    | "noreturn"
    | "object"
    | "of"
    | "on"
    | "otherwise"
    | "overload"
    | "override"
    | "packed"
    | "platform"
    | "private"
    | "property"
    | "protected"
    | "public"
    | "published"
    | "raise"
    | "read"
    | "record"
    | "register"
    | "reintroduce"
    | "repeat"
    | "safecall"
    | "set"
    | "specialize"
    | "static"
    | "stdcall"
    | "stored"
    | "strict"
    | "string"
    | "then"
    | "to"
    | "try"
    | "unaligned"
    | "until"
    | "varargs"
    | "virtual"
    | "while"
    | "with"
    | "write" => Key(Nothing, None)
    "integer"
    | "cardinal"
    | "shortint"
    | "smallint"
    | "longint"
    | "int64"
    | "byte"
    | "word"
    | "longword"
    | "qword"
    | "nativeint"
    | "nativeuint"
    | "boolean"
    | "bytebool"
    | "wordbool"
    | "longbool"
    | "char"
    | "ansichar"
    | "widechar"
    | "real"
    | "single"
    | "double"
    | "extended"
    | "currency"
    | "comp"
    | "ansistring"
    | "widestring"
    | "unicodestring"
    | "shortstring"
    | "rawbytestring"
    | "pchar"
    | "pansichar"
    | "pwidechar"
    | "pointer"
    | "variant"
    | "text"
    | "textfile"
    | "tobject"
    | "tclass" => BuiltinType
    "writeln"
    | "readln"
    | "inc"
    | "dec"
    | "length"
    | "setlength"
    | "high"
    | "low"
    | "ord"
    | "chr"
    | "succ"
    | "pred"
    | "assigned"
    | "sizeof"
    | "new"
    | "dispose"
    | "getmem"
    | "freemem"
    | "exit"
    | "halt"
    | "copy"
    | "pos"
    | "delete"
    | "insert"
    | "abs"
    | "sqr"
    | "sqrt"
    | "round"
    | "trunc"
    | "odd"
    | "assign"
    | "reset"
    | "rewrite"
    | "close"
    | "eof"
    | "include"
    | "exclude"
    | "freeandnil"
    | "inttostr"
    | "strtoint"
    | "format" => BuiltinFunction
    "true" | "false" | "maxint" => BuiltinConstant
    "self" | "result" => BuiltinVariable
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
/// The first non-blank code unit at or after `pos`, or 0 at the end.
fn next_char(line : StringView, pos : Int32) -> UInt16 {
  let i = skip_spaces(line, pos)
  if i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
/// Scan a comment from `from`, styling it from `start`, until it closes.
fn comment_body(
  line : StringView,
  start : Int32,
  from : Int32,
  open : Comment,
  sink : @syntax.TokenSink,
) -> (Int32, Comment) {
  let n = line.length()
  let (tag, paren) = match open {
    Brace(directive~) => (if directive { meta } else { comment }, false)
    Paren(directive~) => (if directive { meta } else { comment }, true)
    NoComment => return (from, NoComment)
  }
  for i = from; i < n; i = i + 1 {
    if paren && line[i] == '*' && i + 1 < n && line[i + 1] == ')' {
      sink.push(start, i + 2, tag)
      return (i + 2, NoComment)
    }
    if !paren && line[i] == '}' {
      sink.push(start, i + 1, tag)
      return (i + 1, NoComment)
    }
  }
  sink.push(start, n, tag)
  (n, open)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut section = state.section
  let (start, open) = comment_body(line, 0, 0, state.comment, sink)
  guard open is NoComment else { return { comment: open, section, } }
  let mut pos = start
  let mut expect = Nothing
  // Whether the next name starts a declaration in a `var`, `const` or
  // `type` section.
  let mut at_start = true
  // Parenthesis depth, and whether the parentheses are a routine's
  // parameter list, where `a, b: T` declares parameters.
  let mut depth = 0
  let mut heading = false
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let starts = at_start
    at_start = false
    lexmatch rest {
      (re"^//.*", after=_) => {
        sink.push(pos, n, comment)
        at_start = starts
        break
      }
      (re"^(?:[{]|[(][*])\$?" as s, after=_) => {
        let directive = s.has_suffix("$")
        let open = if c == '{' { Brace(directive~) } else { Paren(directive~) }
        let from = pos + (if c == '{' { 1 } else { 2 })
        let (end, still) = comment_body(line, pos, from, open, sink)
        guard still is NoComment else { return { comment: still, section, } }
        pos = end
        at_start = starts
        continue
      }
      (re"^'(?:[^']|'')*'?" as s, after=_) => {
        let end = pos + s.length()
        // `''` inside a string is an escaped quote.
        let mut run = pos
        let mut i = pos + 1
        while i + 1 < end {
          if line[i] == '\'' && line[i + 1] == '\'' {
            sink.push(run, i, string)
            sink.push(i, i + 2, escape)
            i += 2
            run = i
          } else {
            i += 1
          }
        }
        sink.push(run, end, string)
        pos = end
        expect = Nothing
        continue
      }
      (re"^\"[^\"]*\"?" as s, after=_) => {
        sink.push(pos, pos + s.length(), string)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^#(?:[0-9]+|\$[0-9a-fA-F]+)" as s, after=_) => {
        sink.push(pos, pos + s.length(), string)
        pos += s.length()
        continue
      }
      (
        re"^(?:\$[0-9a-fA-F]+|&[0-7]+|%[01]+|[0-9]+(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?)" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^&?[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
        let end = pos + s.length()
        let after_dot = pos > 0 && line[pos - 1] == '.'
        let next = next_char(line, end)
        let lower = s.to_owned().to_lower()
        let word = if after_dot || c == '&' { Plain } else { classify(lower) }
        match word {
          Key(then, change) => {
            sink.push(pos, end, keyword)
            expect = then
            if change is Some(s) && depth == 0 {
              section = s
            }
            heading = heading || then == RoutineName
            // A section keyword may be followed by a declaration.
            at_start = change is Some(Var | Const | Type)
            pos = end
            continue
          }
          WordOperator => {
            sink.push(pos, end, operator)
            expect = Nothing
            pos = end
            continue
          }
          _ => ()
        }
        let tag = match expect {
          Uses => variable
          UnitName => {
            expect = Nothing
            variable.add(Declaration)
          }
          RoutineName if next == '.' => type_
          RoutineName => {
            expect = Nothing
            function.add(Declaration)
          }
          Nothing if depth > 0 && heading && starts && next is (':' | ',') =>
            variable.add(Declaration)
          Nothing if starts &&
            next is (':' | ',' | '=') &&
            !next_is_assign(line, end) =>
            match section {
              Var => variable.add(Declaration)
              Const => variable.add(Declaration).add(Readonly)
              Type if next == '=' => type_.add(Declaration)
              Type => property.add(Declaration)
              Body => reference(word, after_dot, next)
            }
          _ => reference(word, after_dot, next)
        }
        // `a, b: T` declares both names.
        at_start = starts && next == ','
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^(?::=|\.\.|<>|<=|>=|\*\*|[+\-*/=<>@\^])" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        if expect != Uses {
          expect = Nothing
        }
        continue
      }
      (re"^;", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        at_start = true
        if depth == 0 {
          heading = false
        }
        continue
      }
      (re"^[(]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        depth += 1
        at_start = heading && depth == 1
        continue
      }
      (re"^[)]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        if depth > 0 {
          depth -= 1
        }
        continue
      }
      (re"^,", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        at_start = starts
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if !(expect is (Uses | RoutineName) && c == '.') {
          expect = Nothing
        }
        continue
      }
    }
  }
  { comment: NoComment, section, }
}

///|
/// Whether `:=` follows, an assignment rather than a declaration.
fn next_is_assign(line : StringView, end : Int32) -> Bool {
  let i = skip_spaces(line, end)
  i + 1 < line.length() && line[i] == ':' && line[i + 1] == '='
}

///|
/// The tag of a name that no keyword governs.
fn reference(word : Word, after_dot : Bool, next : UInt16) -> @syntax.Tag {
  match word {
    BuiltinType => type_.add(Builtin)
    BuiltinFunction => function.add(Builtin)
    BuiltinConstant => variable.add(Builtin).add(Readonly)
    BuiltinVariable => variable.add(Builtin)
    _ if next == '(' => function
    _ if after_dot => property
    _ => variable
  }
}
