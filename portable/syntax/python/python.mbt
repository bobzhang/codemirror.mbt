///|
/// Python 3 as a `Mode[State]`.
///
/// Only strings survive a line end: a triple-quoted string, a one-quote
/// string whose line ends in a backslash, and the replacement fields of an
/// f-string inside either. The state is the stack of those open strings and
/// fields; in plain code it is empty.
///
/// Within a line the mode adds the context CodeMirror's Python mode colors
/// (the name after `def` and `class`, decorators, properties after `.`)
/// and some it does not: calls, built-in functions and types, escapes and
/// f-string fields, `match`/`case`/`type` as soft keywords, and the naming
/// conventions for classes (`CapWords`) and constants (`ALL_CAPS`).
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("python", initial=State(@list.List([])), tokenize_line~)
}

///|
/// The Python mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The strings and f-string fields open at a line start, innermost first.
#derive(Eq, Hash)
struct State(@list.List[Frame])

///|
#derive(Eq, Hash)
priv enum Frame {
  /// Inside a string literal.
  Str(Quote)
  /// Inside an f-string replacement field `{...}`, at this bracket depth.
  Field(Int32)
  /// Inside a replacement field's format spec, after its `:`.
  Spec
}

///|
#derive(Eq, Hash)
priv struct Quote {
  /// `'` or `"`, as a code unit.
  mark : Int32
  triple : Bool
  raw : Bool
  format : Bool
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
let constant : @syntax.Tag = variable.add(Readonly)

///|
/// What the next identifier means, from the keyword before it.
priv enum Expect {
  Nothing
  FunctionName
  ClassName
}

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("False"
  | "None"
  | "True"
  | "and"
  | "as"
  | "assert"
  | "async"
  | "await"
  | "break"
  | "class"
  | "continue"
  | "def"
  | "del"
  | "elif"
  | "else"
  | "except"
  | "finally"
  | "for"
  | "from"
  | "global"
  | "if"
  | "import"
  | "in"
  | "is"
  | "lambda"
  | "nonlocal"
  | "not"
  | "or"
  | "pass"
  | "raise"
  | "return"
  | "try"
  | "while"
  | "with"
  | "yield")
}

///|
/// Names the language provides, or `None`.
fn builtin(word : StringView) -> @syntax.Tag? {
  match word {
    "bool"
    | "bytearray"
    | "bytes"
    | "classmethod"
    | "complex"
    | "dict"
    | "float"
    | "frozenset"
    | "int"
    | "list"
    | "memoryview"
    | "object"
    | "property"
    | "range"
    | "set"
    | "slice"
    | "staticmethod"
    | "str"
    | "super"
    | "tuple"
    | "type"
    | "BaseException"
    | "BaseExceptionGroup"
    | "Exception"
    | "ExceptionGroup"
    | "ArithmeticError"
    | "AssertionError"
    | "AttributeError"
    | "BlockingIOError"
    | "BrokenPipeError"
    | "BufferError"
    | "ChildProcessError"
    | "ConnectionAbortedError"
    | "ConnectionError"
    | "ConnectionRefusedError"
    | "ConnectionResetError"
    | "EOFError"
    | "EnvironmentError"
    | "FileExistsError"
    | "FileNotFoundError"
    | "FloatingPointError"
    | "GeneratorExit"
    | "IOError"
    | "ImportError"
    | "IndentationError"
    | "IndexError"
    | "InterruptedError"
    | "IsADirectoryError"
    | "KeyError"
    | "KeyboardInterrupt"
    | "LookupError"
    | "MemoryError"
    | "ModuleNotFoundError"
    | "NameError"
    | "NotADirectoryError"
    | "NotImplementedError"
    | "OSError"
    | "OverflowError"
    | "PermissionError"
    | "ProcessLookupError"
    | "RecursionError"
    | "ReferenceError"
    | "RuntimeError"
    | "StopAsyncIteration"
    | "StopIteration"
    | "SyntaxError"
    | "SystemError"
    | "SystemExit"
    | "TabError"
    | "TimeoutError"
    | "TypeError"
    | "UnboundLocalError"
    | "UnicodeDecodeError"
    | "UnicodeEncodeError"
    | "UnicodeError"
    | "UnicodeTranslateError"
    | "ValueError"
    | "ZeroDivisionError"
    | "Warning"
    | "BytesWarning"
    | "DeprecationWarning"
    | "EncodingWarning"
    | "FutureWarning"
    | "ImportWarning"
    | "PendingDeprecationWarning"
    | "ResourceWarning"
    | "RuntimeWarning"
    | "SyntaxWarning"
    | "UnicodeWarning"
    | "UserWarning" => Some(type_.add(Builtin))
    "abs"
    | "aiter"
    | "all"
    | "anext"
    | "any"
    | "ascii"
    | "bin"
    | "breakpoint"
    | "callable"
    | "chr"
    | "compile"
    | "delattr"
    | "dir"
    | "divmod"
    | "enumerate"
    | "eval"
    | "exec"
    | "filter"
    | "format"
    | "getattr"
    | "globals"
    | "hasattr"
    | "hash"
    | "help"
    | "hex"
    | "id"
    | "input"
    | "isinstance"
    | "issubclass"
    | "iter"
    | "len"
    | "locals"
    | "map"
    | "max"
    | "min"
    | "next"
    | "oct"
    | "open"
    | "ord"
    | "pow"
    | "print"
    | "repr"
    | "reversed"
    | "round"
    | "setattr"
    | "sorted"
    | "sum"
    | "vars"
    | "zip"
    | "__import__" => Some(function.add(Builtin))
    "self" | "cls" => Some(variable.add(Builtin))
    "NotImplemented" | "Ellipsis" | "__debug__" => Some(constant.add(Builtin))
    "__name__"
    | "__file__"
    | "__doc__"
    | "__spec__"
    | "__loader__"
    | "__package__"
    | "__builtins__"
    | "__path__"
    | "__dict__"
    | "__class__"
    | "__all__" => Some(variable.add(Builtin))
    _ => None
  }
}

///|
/// The tag the naming conventions give: `ALL_CAPS` is a constant,
/// `CapWords` a class.
fn by_case(word : StringView) -> @syntax.Tag? {
  guard word[0] is ('A'..<='Z') else { return None }
  let mut lower = false
  for c in word.code_units() {
    if c is ('a'..<='z') {
      lower = true
    }
  }
  if lower {
    Some(type_)
  } else if word.length() > 1 {
    Some(constant)
  } else {
    None
  }
}

///|
/// Whether a call follows, spaces allowed.
fn is_call(after : StringView) -> Bool {
  lexmatch after {
    (re"^[ \t]*\(", after=_) => true
    _ => false
  }
}

///|
/// Whether `match`, `case` or `type` at the start of a line is the soft
/// keyword rather than a name: a name is followed by an assignment, an
/// attribute, a call's closing parts or the end of the line.
fn is_soft_keyword(word : StringView, rest : StringView) -> Bool {
  let rest = rest.trim_start(chars=" \t")
  match word {
    "type" => rest is ['a'..<='z' | 'A'..<='Z' | '_', ..]
    _ =>
      rest is ([_, ..] as r) &&
      !(r is [':' | ',' | ')' | ']' | '}' | '.' | ';' | '=' | '#', ..]) &&
      !(r
      is [
        '+'
        | '-'
        | '*'
        | '/'
        | '%'
        | '&'
        | '|'
        | '^'
        | '<'
        | '>'
        | '@',
        '=',
        ..,
      ])
  }
}

///|
/// The state at the start of the next line. A one-quote string ends with
/// its line unless the line ended inside it with a backslash; the fields
/// inside such a string end with it.
fn carry(stack : @list.List[Frame], continued : Bool) -> @list.List[Frame] {
  if stack is Empty {
    return stack
  }
  let frames = stack.to_array()
  frames.rev_in_place()
  let kept = []
  for i, frame in frames {
    if frame is Str(q) && !q.triple && !(continued && i == frames.length() - 1) {
      break
    }
    kept.push(frame)
  }
  if kept.length() == frames.length() {
    return stack
  }
  kept.rev_in_place()
  @list.List(kept)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect : Expect = Nothing
  // Whether no token came before on this line.
  let mut first = true
  // Whether the line ended right after a backslash inside a string.
  let mut continued = false
  let next = for at = 0, view = line, stack = state.0 {
    match stack {
      More(Str(q), tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^\\$", after=rest) => {
            sink.push(at, at + 1, if q.raw { string } else { escape })
            continued = true
            continue at + 1, rest, stack
          }
          (
            re"^\\(?:x[0-9a-fA-F][0-9a-fA-F]|u[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]|U[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]|N[{][^}]*[}]|[0-7][0-7]?[0-7]?|.)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            if q.raw {
              // A backslash still keeps the next quote in the string.
              sink.push(at, at + 2, string)
              continue at + 2, view[2:], stack
            }
            sink.push(at, end, escape)
            continue end, rest, stack
          }
          (re"^(?:[{][{]|[}][}])", after=rest) => {
            sink.push(at, at + 2, if q.format { escape } else { string })
            continue at + 2, rest, stack
          }
          (re"^[{]", after=rest) => {
            if q.format {
              sink.push(at, at + 1, escape)
              continue at + 1, rest, stack.prepend(Field(0))
            }
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack
          }
          (re"^[}]", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack
          }
          (re"^(?:'''|\"\"\")" as s, after=_) => {
            if q.triple && s[0].to_int() == q.mark {
              sink.push(at, at + 3, string)
              continue at + 3, view[3:], tail
            }
            sink.push(at, at + 1, string)
            if !q.triple && s[0].to_int() == q.mark {
              continue at + 1, view[1:], tail
            }
            continue at + 1, view[1:], stack
          }
          (re"^['\"]" as s, after=rest) => {
            sink.push(at, at + 1, string)
            if !q.triple && s.to_int() == q.mark {
              continue at + 1, rest, tail
            }
            continue at + 1, rest, stack
          }
          (re"^[^'\"\\{}]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
        }
      More(Spec, tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, escape)
            continue at + 1, rest, stack.prepend(Field(0))
          }
          (re"^[}]", after=rest) => {
            sink.push(at, at + 1, escape)
            continue at + 1, rest, tail
          }
          (re"^[^{}]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
        }
      _ => {
        let was_first = first
        first = false
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t\f]+" as s, after=rest) => {
            first = was_first
            continue at + s.length(), rest, stack
          }
          (re"^#.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(
              at,
              end,
              if at == 0 && s.has_prefix("#!") {
                meta
              } else {
                comment
              },
            )
            continue end, rest, stack
          }
          (
            re"^(?:[rRbBuUfF]|[rR][bBfF]|[bBfF][rR])?(?:'''|\"\"\"|'|\")" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, string)
            let mut raw = false
            let mut format = false
            for c in s.code_units() {
              if c is ('r' | 'R') {
                raw = true
              }
              if c is ('f' | 'F') {
                format = true
              }
            }
            let mark = s[s.length() - 1].to_int()
            let triple = s.length() >= 3 &&
              s[s.length() - 2].to_int() == mark &&
              s[s.length() - 3].to_int() == mark
            expect = Nothing
            continue end,
              rest,
              stack.prepend(Str({ mark, triple, raw, format, }))
          }
          (
            re"^(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9_]+)?[jJ]?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            expect = Nothing
            continue end, rest, stack
          }
          (
            re"^@[ \t]*[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*(?:[ \t]*\.[ \t]*[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*)*" as s,
            after=rest,
          ) => {
            if !was_first {
              // `a @ b` is matrix multiplication.
              sink.push(at, at + 1, operator)
              continue at + 1, view[1:], stack
            }
            let end = at + s.length()
            sink.push(at, end, meta)
            continue end, rest, stack
          }
          (
            re"^[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let after_dot = previous_is_dot(line, at)
            let tag = if after_dot {
              if is_call(rest) {
                function
              } else {
                property
              }
            } else if is_keyword(s) ||
              (
                was_first &&
                s is ("match" | "case" | "type") &&
                is_soft_keyword(s, rest)
              ) {
              expect = match s {
                "def" => FunctionName
                "class" => ClassName
                _ => Nothing
              }
              sink.push(at, end, keyword)
              continue end, rest, stack
            } else {
              match expect {
                FunctionName => function.add(Declaration)
                ClassName => type_.add(Declaration)
                Nothing =>
                  match builtin(s) {
                    Some(tag) => tag
                    None =>
                      match by_case(s) {
                        Some(tag) => tag
                        None => if is_call(rest) { function } else { variable }
                      }
                  }
              }
            }
            expect = Nothing
            sink.push(at, end, tag)
            continue end, rest, stack
          }
          (re"^\.\.\.", after=rest) => {
            sink.push(at, at + 3, operator)
            continue at + 3, rest, stack
          }
          (
            re"^(?:->|[+\-*/%&|^~<>=!@:]=?|\*\*=?|//=?|<<=?|>>=?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            match (stack, s) {
              // A field's format spec starts at its top-level `:`, even
              // when it begins with `=`, as in `{x:=10}`.
              (More(Field(0), tail~), [':', ..]) => {
                sink.push(at, at + 1, escape)
                continue at + 1, view[1:], tail.prepend(Spec)
              }
              (_, ":") => sink.push(at, end, punctuation)
              _ => sink.push(at, end, operator)
            }
            expect = Nothing
            continue end, rest, stack
          }
          (re"^[(\[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Nothing
            match stack {
              More(Field(depth), tail~) =>
                continue at + 1, rest, tail.prepend(Field(depth + 1))
              _ => continue at + 1, rest, stack
            }
          }
          (re"^[)\]}]", after=rest) => {
            expect = Nothing
            match stack {
              More(Field(0), tail~) => {
                sink.push(at, at + 1, escape)
                continue at + 1, rest, tail
              }
              More(Field(depth), tail~) => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, tail.prepend(Field(depth - 1))
              }
              _ => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, stack
              }
            }
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            continue end, rest, stack
          }
        }
      }
    }
  }
  State(carry(next, continued))
}

///|
/// Whether the last non-space character before `at` is a single `.`.
fn previous_is_dot(line : StringView, at : Int32) -> Bool {
  let mut i = at - 1
  while i >= 0 && line[i] is (' ' | '\t') {
    i -= 1
  }
  i >= 0 && line[i] == '.' && (i == 0 || line[i - 1] != '.')
}
