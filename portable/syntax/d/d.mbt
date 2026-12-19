///|
/// D as a `Mode[State]`.
///
/// The state between lines is the construct left open at the end of a
/// line: a `/* */` comment, a nesting `/+ +/` comment with its depth, a
/// string (D strings may span lines), a delimited `q"(...)"` or token
/// `q{...}` string with its nesting depth, or a `q"ID` heredoc with its
/// identifier.
///
/// Within a line, a name after `.` is a property, a name before `(` or `!`
/// is a call, capitalized names are types, and the name after a type
/// (`int n`, `T x`, `void main(`) or after `class`, `struct` and the like
/// is a declaration. `/**`, `/++` and `///` comments are doc comments.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("d", initial=Code, tokenize_line~)
}

///|
/// The D mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `/* */`.
  Block(doc~ : Bool)
  /// Inside `/+ +/`, nested `depth` deep.
  Nested(depth~ : Int32, doc~ : Bool)
  /// Inside a string that ends at `close`. Raw strings have no escapes.
  Str(close~ : UInt16, raw~ : Bool)
  /// Inside `q"(...)"` (`quoted`) or `q{...}`, nested `depth` deep.
  Delimited(open~ : UInt16, close~ : UInt16, depth~ : Int32, quoted~ : Bool)
  /// Inside a `q"ID` heredoc, which ends at a line starting with `ID"`.
  Heredoc(String)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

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
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
/// What a word is when no context overrides it.
priv enum Word {
  Plain
  /// A keyword; `then` is what the next name means.
  Key(Expect)
  /// A built-in type.
  BuiltinType
  /// `this`, `super` and `$`-like names the language provides.
  BuiltinName
}

///|
/// What the next name means, from the token before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After a type: a name that is not itself a type is being declared.
  Declaration
  /// After `class`, `struct` and the like.
  TypeName
  /// After `module` and `import`, up to `;`: a module path.
  Path
}

///|
fn word(w : StringView) -> Word {
  match w {
    "class"
    | "struct"
    | "interface"
    | "union"
    | "enum"
    | "template"
    | "mixin"
    | "alias" => Key(TypeName)
    "module" | "import" => Key(Path)
    "auto" | "immutable" | "shared" | "__gshared" => Key(Declaration)
    "abstract"
    | "align"
    | "asm"
    | "assert"
    | "body"
    | "break"
    | "case"
    | "cast"
    | "catch"
    | "const"
    | "continue"
    | "debug"
    | "default"
    | "delegate"
    | "delete"
    | "deprecated"
    | "do"
    | "else"
    | "export"
    | "extern"
    | "false"
    | "final"
    | "finally"
    | "for"
    | "foreach"
    | "foreach_reverse"
    | "function"
    | "goto"
    | "if"
    | "in"
    | "inout"
    | "invariant"
    | "is"
    | "lazy"
    | "macro"
    | "new"
    | "nothrow"
    | "null"
    | "out"
    | "override"
    | "package"
    | "pragma"
    | "private"
    | "protected"
    | "public"
    | "pure"
    | "ref"
    | "return"
    | "scope"
    | "static"
    | "switch"
    | "synchronized"
    | "throw"
    | "true"
    | "try"
    | "typedef"
    | "typeid"
    | "typeof"
    | "unittest"
    | "version"
    | "volatile"
    | "while"
    | "with"
    | "__FILE__"
    | "__FILE_FULL_PATH__"
    | "__MODULE__"
    | "__LINE__"
    | "__FUNCTION__"
    | "__PRETTY_FUNCTION__"
    | "__traits"
    | "__vector"
    | "__parameters" => Key(Nothing)
    "bool"
    | "byte"
    | "ubyte"
    | "short"
    | "ushort"
    | "int"
    | "uint"
    | "long"
    | "ulong"
    | "cent"
    | "ucent"
    | "char"
    | "wchar"
    | "dchar"
    | "float"
    | "double"
    | "real"
    | "ifloat"
    | "idouble"
    | "ireal"
    | "cfloat"
    | "cdouble"
    | "creal"
    | "void"
    | "string"
    | "wstring"
    | "dstring"
    | "size_t"
    | "ptrdiff_t"
    | "sizediff_t"
    | "noreturn" => BuiltinType
    "this" | "super" => BuiltinName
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
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let (start, state) = reopen(line, state, sink)
  guard state is Code else { return state }
  let mut pos = start
  let mut expect = Nothing
  // Whether the token before is `scope (`, which makes `exit` a keyword.
  let mut after_scope = false
  while pos < n {
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let was_scope = after_scope
    after_scope = false
    lexmatch rest {
      (re"^//.*" as s, after=_) => {
        let tag = if s.has_prefix("///") { doc_comment } else { comment }
        sink.push(pos, n, tag)
        return Code
      }
      (re"^/\*\*/", after=_) => {
        sink.push(pos, pos + 4, comment)
        pos += 4
        continue
      }
      (re"^/[*+]", after=_) => {
        let kind = rest[1]
        let doc = rest.length() > 2 &&
          rest[2] == kind &&
          !(rest.length() > 3 && rest[3] == '/')
        let inner = if kind == '*' {
          Block(doc~)
        } else {
          Nested(depth=1, doc~)
        }
        let (end, next) = comment_body(line, pos, pos + 2, inner, sink)
        guard next is Code else { return next }
        pos = end
        continue
      }
      (re"^(?:r\"|`)", after=_) => {
        let open = if c == '`' { 1 } else { 2 }
        sink.push(pos, pos + open, string)
        let next = Str(close=line[pos + open - 1], raw=true)
        let (end, after) = string_body(line, pos + open, next, sink)
        guard after is Code else { return after }
        pos = end
        expect = Nothing
        continue
      }
      (re"^x?\"", after=_) => {
        let open = if c == 'x' { 2 } else { 1 }
        sink.push(pos, pos + open, string)
        let next = Str(close='"', raw=c == 'x')
        let (end, after) = string_body(line, pos + open, next, sink)
        guard after is Code else { return after }
        pos = end
        expect = Nothing
        continue
      }
      (re"^q\"[a-zA-Z_][a-zA-Z0-9_]*$" as s, after=_) => {
        sink.push(pos, n, string)
        return Heredoc(s[2:].to_owned())
      }
      (re"^q\"[^ \t]", after=_) => {
        let open = line[pos + 2]
        let close : UInt16 = match open {
          '(' => ')'
          '[' => ']'
          '{' => '}'
          '<' => '>'
          _ => open
        }
        sink.push(pos, pos + 3, string)
        let next = Delimited(open~, close~, depth=1, quoted=true)
        let (end, after) = string_body(line, pos + 3, next, sink)
        guard after is Code else { return after }
        pos = end
        expect = Nothing
        continue
      }
      (re"^q[{]", after=_) => {
        sink.push(pos, pos + 2, string)
        let next = Delimited(open='{', close='}', depth=1, quoted=false)
        let (end, after) = string_body(line, pos + 2, next, sink)
        guard after is Code else { return after }
        pos = end
        expect = Nothing
        continue
      }
      (
        re"^'(?:\\(?:&[a-zA-Z]+;|x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|[0-7]{1,3}|.)|[^\\'])'" as s,
        after=_,
      ) => {
        let end = pos + s.length()
        sink.push(pos, pos + 1, string)
        let tag = if s[1] == '\\' { escape } else { string }
        sink.push(pos + 1, end - 1, tag)
        sink.push(end - 1, end, string)
        pos = end
        expect = Nothing
        continue
      }
      (
        re"^(?:0[xX][0-9a-fA-F_]+(?:\.[0-9a-fA-F_]*)?(?:[pP][+\-]?[0-9_]+)?|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)(?:[uU]?L|L[uU]?|[uU]|[fF]i?|Li|i)?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^@[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
        sink.push(pos, pos + s.length(), meta)
        pos += s.length()
        continue
      }
      (re"^#line\b.*", after=_) => {
        sink.push(pos, n, meta)
        return Code
      }
      (
        re"^[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
        after=_,
      ) => {
        let end = pos + s.length()
        let after_dot = pos > 0 &&
          line[pos - 1] == '.' &&
          !(pos > 1 && line[pos - 2] == '.')
        let next = next_char(line, end)
        if !after_dot {
          match word(s) {
            Key(then) => {
              sink.push(pos, end, keyword)
              if expect != Path {
                expect = then
              }
              after_scope = s == "scope"
              pos = end
              continue
            }
            BuiltinType => {
              sink.push(pos, end, builtin_type)
              expect = Declaration
              pos = end
              continue
            }
            BuiltinName => {
              sink.push(pos, end, builtin_variable)
              expect = Nothing
              pos = end
              continue
            }
            Plain => ()
          }
        }
        let capitalized = s[0] is ('A'..<='Z')
        let tag = match expect {
          Path => variable
          TypeName => {
            expect = Nothing
            type_.add(Declaration)
          }
          Declaration if !capitalized && next == '(' => {
            expect = Nothing
            function.add(Declaration)
          }
          Declaration if !capitalized &&
            next is ('=' | ';' | ',' | ')' | ':' | 0) => {
            expect = Nothing
            variable.add(Declaration)
          }
          _ if was_scope && s is ("exit" | "success" | "failure") => keyword
          _ if capitalized => {
            expect = Declaration
            type_
          }
          _ if is_call(line, end) => {
            expect = Nothing
            function
          }
          _ if after_dot => {
            expect = Nothing
            property
          }
          _ => {
            expect = Nothing
            variable
          }
        }
        sink.push(pos, end, tag)
        pos = end
        continue
      }
      (re"^(?:\.\.\.?|=>)" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        expect = Nothing
        continue
      }
      (re"^[+\-*/%=<>!&|\^~?$]+" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
        // `T* p` and `T[] a` still declare `p` and `a`.
        if !(expect == Declaration && s == "*") {
          expect = if expect == Path { Path } else { Nothing }
        }
        continue
      }
      (re"^[\[\]]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if expect != Declaration {
          expect = Nothing
        }
        continue
      }
      (re"^[(]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        after_scope = was_scope
        expect = Nothing
        continue
      }
      (re"^[.,]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        if expect != Path {
          expect = Nothing
        }
        continue
      }
      (re"^;", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        continue
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        expect = Nothing
        continue
      }
    }
  }
  Code
}

///|
/// Whether a call or template instantiation follows: `f(`, `f!(`, `f!int`,
/// but not `f != g`, `f !is g` or `f !in g`.
fn is_call(line : StringView, end : Int32) -> Bool {
  let i = skip_spaces(line, end)
  guard i < line.length() else { return false }
  match line[i] {
    '(' => true
    '!' => {
      let rest = line[i + 1:]
      lexmatch rest {
        (re"^(?:is|in)\b", after=_) => false
        (re"^[(a-zA-Z_]", after=_) => true
        _ => false
      }
    }
    _ => false
  }
}

///|
/// Continue the construct open at the start of a line. Returns where code
/// resumes and the state, which is `Code` when the construct closed.
fn reopen(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  match state {
    Code => (0, Code)
    Block(..) | Nested(..) => comment_body(line, 0, 0, state, sink)
    Heredoc(id) => {
      let size = id.length()
      if line.has_prefix(id) && n > size && line[size] == '"' {
        sink.push(0, size + 1, string)
        (size + 1, Code)
      } else {
        sink.push(0, n, string)
        (n, state)
      }
    }
    Str(..) | Delimited(..) => string_body(line, 0, state, sink)
  }
}

///|
/// Scan a comment from `from`, styling it from `start`, until it closes.
fn comment_body(
  line : StringView,
  start : Int32,
  from : Int32,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let tag = match state {
    Block(doc~) | Nested(doc~, ..) if doc => doc_comment
    _ => comment
  }
  let mut state = state
  let mut i = from
  while i < n {
    let c = line[i]
    let next = if i + 1 < n { line[i + 1] } else { 0 }
    match state {
      Block(..) if c == '*' && next == '/' => {
        sink.push(start, i + 2, tag)
        return (i + 2, Code)
      }
      Nested(depth~, doc~) if c == '+' && next == '/' => {
        if depth == 1 {
          sink.push(start, i + 2, tag)
          return (i + 2, Code)
        }
        state = Nested(depth=depth - 1, doc~)
        i += 2
        continue
      }
      Nested(depth~, doc~) if c == '/' && next == '+' => {
        state = Nested(depth=depth + 1, doc~)
        i += 2
        continue
      }
      _ => ()
    }
    i += 1
  }
  sink.push(start, n, tag)
  (n, state)
}

///|
/// Scan a string body from `from` until it closes, styling escapes.
fn string_body(
  line : StringView,
  from : Int32,
  state : State,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut state = state
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    match state {
      Str(close~, raw=false) if c == '\\' => {
        let rest = line[i:]
        let size = lexmatch rest {
          (
            re"^\\(?:&[a-zA-Z]+;|x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|[0-7]{1,3})" as s,
            after=_,
          ) => s.length()
          _ => if i + 1 < n { 2 } else { 1 }
        }
        ignore(close)
        sink.push(run, i, string)
        sink.push(i, i + size, escape)
        i += size
        run = i
        continue
      }
      Str(close~, ..) if c == close => {
        let end = postfix(line, i + 1)
        sink.push(run, end, string)
        return (end, Code)
      }
      Delimited(open~, close~, depth~, quoted~) if c == close => {
        let at_quote = i + 1 < n && line[i + 1] == '"'
        // A nesting delimiter closes at depth 1, and a quoted string only
        // where `"` follows it.
        let closes = if open == close {
          at_quote
        } else {
          depth == 1 && (!quoted || at_quote)
        }
        if closes {
          let end = if quoted {
            postfix(line, i + 2)
          } else {
            postfix(line, i + 1)
          }
          sink.push(run, end, string)
          return (end, Code)
        }
        if open != close && depth > 1 {
          state = Delimited(open~, close~, depth=depth - 1, quoted~)
        }
      }
      Delimited(open~, close~, depth~, quoted~) if c == open && open != close =>
        state = Delimited(open~, close~, depth=depth + 1, quoted~)
      _ => ()
    }
    i += 1
  }
  sink.push(run, n, string)
  (n, state)
}

///|
/// Skip a string's `c`, `w` or `d` postfix.
fn postfix(line : StringView, end : Int32) -> Int32 {
  if end < line.length() && line[end] is ('c' | 'w' | 'd') {
    end + 1
  } else {
    end
  }
}
