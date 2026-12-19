///|
/// Crystal as a `Mode[State]`.
///
/// The state between lines is the stack of constructs open at the end of a
/// line, innermost first: strings, symbols and regexps (with the nesting
/// depth of a `%(...)` delimiter), `#{ }` interpolations and `{{ }}` /
/// `{% %}` macros (with how many `{` are open inside them), and heredoc
/// bodies with their terminator. A heredoc opened by `<<-ID` starts on the
/// line after its opener, so the openers of a line are pushed at its end.
///
/// Within a line, a name after `.` is a property, a name before `(` is a
/// call, capitalized names are types, the name after `def`, `fun` and
/// `macro` (including operator names such as `[]=`) is a function being
/// declared, and the name after `class`, `module`, `struct` and the like is
/// a type being declared. Whether `/` and `%` start a literal depends on
/// whether an operand came before them.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("crystal", initial=Code, tokenize_line~)
}

///|
/// The Crystal mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at the end of a line: nothing, or a frame inside the rest.
#derive(Eq, Hash, Debug)
enum State {
  Code
  In(Frame, State)
}

///|
/// One open construct.
#derive(Eq, Hash, Debug)
priv enum Frame {
  /// Code inside `#{ }`, with `depth` unclosed `{` inside it.
  Interp(depth~ : Int32)
  /// Code inside `{{ }}` (`close` is `}`) or `{% %}` (`close` is `%`).
  Macro(close~ : UInt16, depth~ : Int32)
  /// A literal ending at `close`; `open` nests when it differs from
  /// `close`, `depth` deep. `interp` strings have escapes and `#{ }`.
  Quoted(
    kind~ : Kind,
    open~ : UInt16,
    close~ : UInt16,
    depth~ : Int32,
    interp~ : Bool,
  )
  /// A heredoc body, ending at a line whose trimmed text is `id`.
  Heredoc(id~ : String, interp~ : Bool)
}

///|
/// What a quoted literal is.
#derive(Eq, Hash, Debug)
priv enum Kind {
  Str
  Regex
  Symbol
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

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
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
/// Symbols are constants, as CodeMirror's `atom`.
let symbol : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
fn kind_tag(kind : Kind) -> @syntax.Tag {
  match kind {
    Str => string
    Regex => regexp
    Symbol => symbol
  }
}

///|
/// What the next name means, from the token before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `def`, `fun` and `macro`.
  FunctionName
  /// After `class`, `module`, `struct` and the like.
  TypeName
  /// Inside `@[`, before the annotation's arguments.
  Annotation
}

///|
/// What a lowercase word is when no context overrides it.
priv enum Word {
  Plain
  /// A keyword; `then` is what the next name means, `value` whether it
  /// ends an operand (`end`, `nil`).
  Key(Expect, value~ : Bool)
  /// `self`, `super` and `previous_def`.
  BuiltinName
  /// A method of the prelude or a macro of `Object`, such as `puts`.
  BuiltinFunction
}

///|
fn word(w : StringView) -> Word {
  match w {
    "def" | "fun" | "macro" => Key(FunctionName, value=false)
    "class"
    | "module"
    | "struct"
    | "lib"
    | "enum"
    | "union"
    | "annotation"
    | "alias"
    | "type" => Key(TypeName, value=false)
    "end"
    | "nil"
    | "true"
    | "false"
    | "__DIR__"
    | "__END_LINE__"
    | "__FILE__"
    | "__LINE__" => Key(Nothing, value=true)
    "abstract"
    | "alignof"
    | "as"
    | "asm"
    | "begin"
    | "break"
    | "case"
    | "do"
    | "else"
    | "elsif"
    | "ensure"
    | "extend"
    | "for"
    | "forall"
    | "if"
    | "in"
    | "include"
    | "instance_alignof"
    | "instance_sizeof"
    | "next"
    | "of"
    | "offsetof"
    | "out"
    | "pointerof"
    | "private"
    | "protected"
    | "rescue"
    | "require"
    | "return"
    | "select"
    | "sizeof"
    | "then"
    | "typeof"
    | "uninitialized"
    | "unless"
    | "until"
    | "verbatim"
    | "when"
    | "while"
    | "with"
    | "yield" => Key(Nothing, value=false)
    "self" | "super" | "previous_def" => BuiltinName
    "puts"
    | "p"
    | "pp"
    | "print"
    | "printf"
    | "sprintf"
    | "raise"
    | "loop"
    | "spawn"
    | "sleep"
    | "gets"
    | "exit"
    | "abort"
    | "at_exit"
    | "rand"
    | "caller"
    | "record"
    | "property"
    | "property?"
    | "property!"
    | "getter"
    | "getter?"
    | "getter!"
    | "setter"
    | "class_property"
    | "class_getter"
    | "class_setter"
    | "delegate"
    | "def_equals"
    | "def_hash"
    | "def_equals_and_hash"
    | "forward_missing_to" => BuiltinFunction
    _ => Plain
  }
}

///|
/// Whether `w` is a type of Crystal's prelude.
fn builtin_type_name(w : StringView) -> Bool {
  w
  is ("Int"
  | "Int8"
  | "Int16"
  | "Int32"
  | "Int64"
  | "Int128"
  | "UInt8"
  | "UInt16"
  | "UInt32"
  | "UInt64"
  | "UInt128"
  | "Float"
  | "Float32"
  | "Float64"
  | "Number"
  | "String"
  | "Char"
  | "Bool"
  | "Nil"
  | "Symbol"
  | "Array"
  | "Hash"
  | "Set"
  | "Tuple"
  | "NamedTuple"
  | "Proc"
  | "Pointer"
  | "Slice"
  | "Bytes"
  | "StaticArray"
  | "Deque"
  | "Range"
  | "Regex"
  | "Object"
  | "Reference"
  | "Value"
  | "Struct"
  | "Class"
  | "Enum"
  | "Union"
  | "Void"
  | "NoReturn"
  | "Exception"
  | "IO"
  | "Time"
  | "Channel"
  | "Fiber"
  | "Mutex")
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
/// The code unit at `i`, or 0 past the end.
fn at(line : StringView, i : Int32) -> UInt16 {
  if i >= 0 && i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
fn closing(open : UInt16) -> UInt16 {
  match open {
    '(' => ')'
    '[' => ']'
    '{' => '}'
    '<' => '>'
    _ => open
  }
}

///|
/// Whether a call follows a name ending at `end`.
fn is_call(line : StringView, end : Int32) -> Bool {
  at(line, end) == '('
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut stack = state
  // A heredoc ends at a line holding only its identifier.
  if stack is In(Heredoc(id~, ..), outer) {
    let start = skip_spaces(line, 0)
    let mut end = n
    while end > start && line[end - 1] is (' ' | '\t') {
      end -= 1
    }
    if end - start == id.length() && line[start:end].has_prefix(id) {
      sink.push(start, end, string)
      return outer
    }
  }
  // Heredocs opened on this line; their bodies start on the next one.
  let heredocs : Array[Frame] = []
  let mut pos = 0
  let mut expect = Nothing
  // Whether the token before ends an operand, and whether it was a name
  // (which may be a call without parentheses, as in `puts /x/`).
  let mut value = false
  let mut name = false
  // `[` open on this line, and how many were open at an `@[`.
  let mut brackets = 0
  let mut annotation = -1
  while pos < n {
    if stack is In(Quoted(..) | Heredoc(..) as frame, outer) {
      match string_body(line, pos, frame, sink) {
        Closed(end) => {
          pos = end
          stack = outer
          value = true
          name = false
          expect = Nothing
        }
        Opened(frame, inner, end) => {
          pos = end
          stack = In(inner, In(frame, outer))
          value = false
          name = false
          expect = Nothing
        }
        Open(frame) => {
          pos = n
          stack = In(frame, outer)
        }
      }
      continue
    }
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let space_before = pos > 0 && line[pos - 1] is (' ' | '\t')
    let next = at(line, pos + 1)
    // Whether `/` or `%` here starts a literal rather than an operator.
    let literal = !value ||
      (name && space_before && !(next is (' ' | '\t' | '=' | 0)))
    let was_value = value
    let was_expect = expect
    value = false
    name = false
    expect = Nothing
    // Macros open anywhere in code.
    if c == '{' && next is ('{' | '%') {
      sink.push(pos, pos + 2, meta)
      stack = In(
        Macro(close=if next == '{' { '}' } else { '%' }, depth=0),
        stack,
      )
      pos += 2
      continue
    }
    match (c, stack) {
      ('{', In(Interp(depth~), outer)) => {
        stack = In(Interp(depth=depth + 1), outer)
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        continue
      }
      ('{', In(Macro(close~, depth~), outer)) => {
        stack = In(Macro(close~, depth=depth + 1), outer)
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        continue
      }
      ('}', In(Interp(depth=0), outer)) => {
        sink.push(pos, pos + 1, escape)
        stack = outer
        pos += 1
        continue
      }
      ('}', In(Interp(depth~), outer)) => {
        stack = In(Interp(depth=depth - 1), outer)
        sink.push(pos, pos + 1, punctuation)
        value = true
        pos += 1
        continue
      }
      ('}' | '%', In(Macro(close~, depth=0), outer)) if c == close &&
        next == '}' => {
        sink.push(pos, pos + 2, meta)
        stack = outer
        pos += 2
        continue
      }
      ('}', In(Macro(close~, depth~), outer)) if depth > 0 => {
        stack = In(Macro(close~, depth=depth - 1), outer)
        sink.push(pos, pos + 1, punctuation)
        value = true
        pos += 1
        continue
      }
      _ => ()
    }
    let rest = line[pos:]
    // An operator method name: `def +`, `def []=`.
    if was_expect == FunctionName {
      lexmatch rest {
        (
          re"^(?:\[\][?=]?|<=>|===?|=~|!=|!~|<<|>>|<=|>=|\*\*|//|&\*\*|&[+\-*]|[+\-*/%&|\^~!<>])" as s,
          after=_,
        ) => {
          sink.push(pos, pos + s.length(), function.add(Declaration))
          pos += s.length()
          continue
        }
        _ => ()
      }
    }
    if literal && !(was_value && c == '/' && next == '/') {
      lexmatch rest {
        (
          re"^<<-(?:[a-zA-Z_][a-zA-Z0-9_]*|'[a-zA-Z_][a-zA-Z0-9_]*')" as s,
          after=_,
        ) => {
          sink.push(pos, pos + s.length(), string)
          let raw = s[3] == '\''
          let id = if raw { s[4:s.length() - 1] } else { s[3:] }
          heredocs.push(Heredoc(id=id.to_owned(), interp=!raw))
          value = true
          pos += s.length()
          continue
        }
        (re"^%[qQwirx]?[(\[{<|]" as s, after=_) => {
          let open = s[s.length() - 1]
          let (kind, interp) = match s[1] {
            'r' => (Regex, true)
            'i' => (Symbol, false)
            'q' | 'w' => (Str, false)
            _ => (Str, true)
          }
          sink.push(pos, pos + s.length(), kind_tag(kind))
          stack = In(
            Quoted(kind~, open~, close=closing(open), depth=0, interp~),
            stack,
          )
          pos += s.length()
          continue
        }
        (re"^%[a-zA-Z_][a-zA-Z0-9_]*" as s, after=_) => {
          // A fresh variable of a macro.
          sink.push(pos, pos + s.length(), meta)
          value = true
          pos += s.length()
          continue
        }
        (re"^/", after=_) => {
          sink.push(pos, pos + 1, regexp)
          stack = In(
            Quoted(kind=Regex, open='/', close='/', depth=0, interp=true),
            stack,
          )
          pos += 1
          continue
        }
        _ => ()
      }
    }
    lexmatch rest {
      (re"^#.*", after=_) => {
        sink.push(pos, n, comment)
        pos = n
      }
      (re"^@\[", after=_) => {
        sink.push(pos, pos + 2, meta)
        annotation = brackets
        brackets += 1
        expect = Annotation
        pos += 2
      }
      (
        re"^@@?[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), variable)
        value = true
        pos += s.length()
      }
      (re"^\"", after=_) => {
        sink.push(pos, pos + 1, string)
        stack = In(
          Quoted(kind=Str, open='"', close='"', depth=0, interp=true),
          stack,
        )
        pos += 1
      }
      (re"^:\"", after=_) => {
        sink.push(pos, pos + 2, symbol)
        stack = In(
          Quoted(kind=Symbol, open='"', close='"', depth=0, interp=true),
          stack,
        )
        pos += 2
      }
      (re"^::", after=_) => {
        let tag = if was_expect == Annotation { meta } else { punctuation }
        sink.push(pos, pos + 2, tag)
        if was_expect is (Annotation | TypeName) {
          expect = was_expect
        }
        pos += 2
      }
      (
        re"^:(?:[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*[?!]?|\[\][?=]?|<=>|===?|=~|!=|!~|<<|>>|<=|>=|\*\*|[+\-*/%&|\^~!<>])" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), symbol)
        value = true
        pos += s.length()
      }
      (
        re"^'(?:\\(?:u[{][0-9a-fA-F ]+[}]|u[0-9a-fA-F]{4}|x[0-9a-fA-F]{2}|[0-7]{1,3}|.)|[^\\'])'" as s,
        after=_,
      ) => {
        let end = pos + s.length()
        sink.push(pos, pos + 1, string)
        let tag = if s[1] == '\\' { escape } else { string }
        sink.push(pos + 1, end - 1, tag)
        sink.push(end - 1, end, string)
        value = true
        pos = end
      }
      (
        re"^(?:0x[0-9a-fA-F_]+|0o[0-7_]+|0b[01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)(?:_?(?:[iu](?:8|16|32|64|128)|f(?:32|64)))?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        value = true
        pos += s.length()
      }
      (re"^[A-Z][a-zA-Z0-9_]*" as s, after=_) => {
        let end = pos + s.length()
        let qualified = at(line, end) == ':' && at(line, end + 1) == ':'
        let tag = match was_expect {
          Annotation => {
            expect = Annotation
            meta
          }
          TypeName if qualified => {
            expect = TypeName
            type_
          }
          TypeName => type_.add(Declaration)
          _ if builtin_type_name(s) => builtin_type
          _ => type_
        }
        sink.push(pos, end, tag)
        value = true
        pos = end
      }
      (
        re"^[a-z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*[?!]?" as s,
        after=_,
      ) => {
        // `a!=b` and `a?==b` are not method names ending in `!` and `?`.
        let mut end = pos + s.length()
        if line[end - 1] is ('?' | '!') && at(line, end) == '=' {
          end -= 1
        }
        let w = line[pos:end]
        let after_dot = pos > 0 &&
          line[pos - 1] == '.' &&
          !(pos > 1 && line[pos - 2] == '.')
        // A named tuple key or named argument: `key: value`.
        let label = at(line, end) == ':' &&
          at(line, end + 1) != ':' &&
          !(line[end - 1] is ('?' | '!'))
        let tag = if was_expect == FunctionName {
          // `def name=(value)` declares a setter.
          if at(line, end) == '=' && at(line, end + 1) == '(' {
            end += 1
          }
          if w == "self" && at(line, end) == '.' {
            expect = FunctionName
            builtin_variable
          } else {
            function.add(Declaration)
          }
        } else if after_dot {
          name = true
          if is_call(line, end) {
            function
          } else {
            property
          }
        } else if label {
          property
        } else {
          match word(w) {
            Key(then, value=v) => {
              expect = then
              value = v
              keyword
            }
            BuiltinName => builtin_variable
            BuiltinFunction => {
              name = true
              builtin_function
            }
            Plain => {
              name = true
              if is_call(line, end) {
                function
              } else {
                variable
              }
            }
          }
        }
        if !(tag == keyword) {
          value = true
        }
        sink.push(pos, end, tag)
        pos = end
      }
      (re"^\.\.\.?" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
      }
      (re"^(?://?=?|[+\-*%=<>!&|\^~?]+)" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
      }
      (re"^\[", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        brackets += 1
        pos += 1
      }
      (re"^\]", after=_) => {
        // A `]` closing an earlier line's `[` keeps the depth at 0, away
        // from the -1 that marks no annotation.
        if brackets > 0 {
          brackets -= 1
        }
        let tag = if annotation == brackets {
          annotation = -1
          meta
        } else {
          punctuation
        }
        sink.push(pos, pos + 1, tag)
        value = true
        pos += 1
      }
      (re"^[)}]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        value = true
        pos += 1
      }
      (re"^\.", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        // `def self.name` still declares `name`.
        if was_expect == FunctionName {
          expect = FunctionName
        }
        pos += 1
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
      }
    }
  }
  for i = heredocs.length() - 1; i >= 0; i = i - 1 {
    stack = In(heredocs[i], stack)
  }
  stack
}

///|
/// How a literal's body ended on this line.
priv enum Step {
  /// It closed; code resumes at the offset.
  Closed(Int32)
  /// An interpolation or macro opened at the offset; the literal continues
  /// after it as the first frame.
  Opened(Frame, Frame, Int32)
  /// The line ended inside the literal.
  Open(Frame)
}

///|
/// Scan the body of a quoted literal or heredoc from `from`.
fn string_body(
  line : StringView,
  from : Int32,
  frame : Frame,
  sink : @syntax.TokenSink,
) -> Step {
  let n = line.length()
  let (kind, open, close, start_depth, interp) = match frame {
    Quoted(kind~, open~, close~, depth~, interp~) =>
      (kind, open, close, depth, interp)
    Heredoc(interp~, ..) => (Str, 0, 0, 0, interp)
    _ => abort("not a literal")
  }
  let tag = kind_tag(kind)
  fn with_depth(depth : Int32) -> Frame {
    match frame {
      Quoted(kind~, open~, close~, interp~, ..) =>
        Quoted(kind~, open~, close~, depth~, interp~)
      _ => frame
    }
  }

  let mut depth = start_depth
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    let next = at(line, i + 1)
    if interp && c == '\\' {
      let size = escape_size(line[i:])
      sink.push(run, i, tag)
      sink.push(i, i + size, escape)
      i += size
      run = i
      continue
    }
    if interp && c == '#' && next == '{' {
      sink.push(run, i, tag)
      sink.push(i, i + 2, escape)
      return Opened(with_depth(depth), Interp(depth=0), i + 2)
    }
    if interp && c == '{' && next is ('{' | '%') {
      sink.push(run, i, tag)
      sink.push(i, i + 2, meta)
      let close : UInt16 = if next == '{' { '}' } else { '%' }
      return Opened(with_depth(depth), Macro(close~, depth=0), i + 2)
    }
    if close != 0 && c == close && (open == close || depth == 0) {
      let mut end = i + 1
      if kind == Regex {
        while end < n && line[end] is ('i' | 'm' | 'x') {
          end += 1
        }
      }
      sink.push(run, end, tag)
      return Closed(end)
    }
    if close != 0 && c == close {
      depth -= 1
    } else if close != 0 && open != close && c == open {
      depth += 1
    }
    i += 1
  }
  sink.push(run, n, tag)
  Open(with_depth(depth))
}

///|
/// The length of the escape sequence at the start of `s`.
fn escape_size(s : StringView) -> Int32 {
  lexmatch s {
    (
      re"^\\(?:u[{][0-9a-fA-F ]*[}]|u[0-9a-fA-F]{4}|x[0-9a-fA-F]{2}|[0-7]{1,3})" as e,
      after=_,
    ) => e.length()
    _ => if s.length() > 1 { 2 } else { 1 }
  }
}
