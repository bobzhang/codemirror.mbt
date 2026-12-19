///|
/// Ruby as a `Mode[State]`.
///
/// Strings, `%` literals and regular expressions may span lines, and so may
/// the `#{...}` interpolations inside them; `=begin` comments, heredoc
/// bodies and everything after `__END__` are whole lines. The state is the
/// stack of open literals and interpolations plus the heredocs whose bodies
/// come next, each with its terminator.
///
/// Within a line, the name after `def`, `class` and `module` is a
/// declaration, as are block parameters; constants are types, or read-only
/// when written in capitals; symbols are read-only names; a name after `.`
/// is a property unless a call follows. Kernel methods are built in.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "ruby",
    initial={
      heredocs: @list.List([]),
      stack: @list.List([]),
      body: @list.List([]),
    },
    tokenize_line~,
  )
}

///|
/// The Ruby mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state at a line start.
#derive(Eq, Hash)
struct State {
  /// Heredocs whose bodies come next, first one first.
  heredocs : @list.List[Heredoc]
  /// Literals and interpolations open, innermost first.
  stack : @list.List[Frame]
  /// Literals and interpolations open inside the current heredoc's body,
  /// above its `Body` frame; empty when none is.
  body : @list.List[Frame]
}

///|
#derive(Eq, Hash)
priv struct Heredoc {
  terminator : String
  /// `<<~` or `<<-`: the terminator may be indented.
  indented : Bool
  /// The body interpolates `#{...}`.
  interpolates : Bool
}

///|
#derive(Eq, Hash)
priv enum Kind {
  Str
  Regexp
  Symbol
}

///|
#derive(Eq, Hash)
priv enum Frame {
  /// A literal closed by `close`. A bracket delimiter nests: `open` is its
  /// opening bracket (0 when it does not nest) and `depth` the brackets
  /// open inside.
  Literal(
    kind~ : Kind,
    open~ : Int32,
    close~ : Int32,
    depth~ : Int32,
    interpolates~ : Bool,
  )
  /// Inside `#{...}`, at this brace depth.
  Interpolation(Int32)
  /// Inside `=begin ... =end`.
  BlockComment
  /// After `__END__`.
  Data
  /// An interpolating heredoc body, for one line.
  Body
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
let constant : @syntax.Tag = variable.add(Readonly)

///|
/// A symbol is a read-only name.
let symbol : @syntax.Tag = constant

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("BEGIN"
  | "END"
  | "alias"
  | "and"
  | "begin"
  | "break"
  | "case"
  | "class"
  | "def"
  | "defined?"
  | "do"
  | "else"
  | "elsif"
  | "end"
  | "ensure"
  | "false"
  | "for"
  | "if"
  | "in"
  | "module"
  | "next"
  | "nil"
  | "not"
  | "or"
  | "redo"
  | "rescue"
  | "retry"
  | "return"
  | "super"
  | "then"
  | "true"
  | "undef"
  | "unless"
  | "until"
  | "when"
  | "while"
  | "yield"
  | "__FILE__"
  | "__LINE__"
  | "__ENCODING__"
  | "__method__")
}

///|
/// Kernel and Module methods called without a receiver.
fn is_builtin(word : StringView) -> Bool {
  word
  is ("puts"
  | "print"
  | "printf"
  | "pp"
  | "sprintf"
  | "format"
  | "require"
  | "require_relative"
  | "load"
  | "attr_reader"
  | "attr_writer"
  | "attr_accessor"
  | "include"
  | "extend"
  | "prepend"
  | "raise"
  | "fail"
  | "loop"
  | "lambda"
  | "proc"
  | "private"
  | "public"
  | "protected"
  | "private_constant"
  | "module_function"
  | "define_method"
  | "catch"
  | "throw"
  | "gets"
  | "sleep"
  | "rand"
  | "srand"
  | "exit"
  | "abort"
  | "at_exit"
  | "block_given?"
  | "binding"
  | "caller"
  | "freeze"
  | "frozen?"
  | "Integer"
  | "Float"
  | "String"
  | "Array"
  | "Hash"
  | "Rational"
  | "Complex")
}

///|
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `def`.
  MethodName
  /// After `class` or `module`.
  TypeName
  /// Between the bars of `{ |a, b|` or `do |a, b|`.
  Parameters
  /// After `{` or `do`, where `|` opens the parameters.
  Block
}

///|
fn closing(open : UInt16) -> Int32 {
  match open {
    '(' => ')'.to_int()
    '[' => ']'.to_int()
    '{' => '}'.to_int()
    '<' => '>'.to_int()
    c => c.to_int()
  }
}

///|
fn is_word_unit(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') || c >= 0x80
}

///|
fn is_word_char(c : Char) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') || c.to_int() >= 0x80
}

///|
/// The tag of a constant: `CamelCase` is a type, `ALL_CAPS` a constant.
fn constant_tag(word : StringView) -> @syntax.Tag {
  for c in word.code_units() {
    if c is ('a'..<='z') {
      return type_
    }
  }
  if word.length() > 1 {
    constant
  } else {
    type_
  }
}

///|
/// Whether a call follows.
fn is_call(after : StringView) -> Bool {
  after is ['(', ..]
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  if state.heredocs is More(doc, tail~) {
    if state.body is Empty {
      let text = if doc.indented { line.trim(chars=" \t") } else { line }
      if text == doc.terminator {
        let start = if doc.indented {
          line.length() - line.trim_start(chars=" \t").length()
        } else {
          0
        }
        sink.push(start, start + text.length(), string)
        return { ..state, heredocs: tail, }
      }
      if !doc.interpolates {
        sink.push(0, line.length(), string)
        return state
      }
    }
    // An interpolation opened in the body may span lines.
    let from = if state.body is Empty {
      @list.singleton(Body)
    } else {
      state.body
    }
    let (stack, _) = lex(line, from, sink)
    let body = match stack {
      More(Body, tail=Empty) => @list.List([])
      _ => stack
    }
    return { ..state, body, }
  }
  match state.stack {
    More(Data, ..) => {
      sink.push(0, line.length(), comment)
      return state
    }
    More(BlockComment, tail~) => {
      sink.push(0, line.length(), comment)
      lexmatch line {
        (re"^=end(?:[ \t].*)?$", after=_) => return { ..state, stack: tail, }
        _ => return state
      }
    }
    Empty =>
      lexmatch line {
        (re"^=begin(?:[ \t].*)?$", after=_) => {
          sink.push(0, line.length(), comment)
          return { ..state, stack: @list.singleton(BlockComment), }
        }
        (re"^__END__$", after=_) => {
          sink.push(0, line.length(), comment)
          return { ..state, stack: @list.singleton(Data), }
        }
        _ => ()
      }
    _ => ()
  }
  let (stack, heredocs) = lex(line, state.stack, sink)
  let heredocs = if heredocs.is_empty() {
    state.heredocs
  } else {
    @list.List(heredocs)
  }
  { ..state, heredocs, stack, }
}

///|
/// Tokenize `line` from `stack`; return the stack at its end and the
/// heredocs it opened.
fn lex(
  line : StringView,
  stack : @list.List[Frame],
  sink : @syntax.TokenSink,
) -> (@list.List[Frame], Array[Heredoc]) {
  let heredocs = []
  let mut expect = Nothing
  // Whether an operand may start here, where `/` opens a regular
  // expression rather than dividing.
  let mut operand = true
  // The token before was a name with a space after it: `puts /x/`.
  let mut spaced_name = false
  fn after_value() {
    operand = false
    spaced_name = false
  }

  fn open_literal(
    at : Int32,
    prefix : Int32,
    kind : Kind,
    delimiter : UInt16,
    interpolates : Bool,
  ) -> Frame {
    sink.push(
      at,
      at + prefix + 1,
      match kind {
        Regexp => regexp
        Symbol => symbol
        Str => string
      },
    )
    let close = closing(delimiter)
    let open = if close != delimiter.to_int() { delimiter.to_int() } else { 0 }
    Literal(kind~, open~, close~, depth=0, interpolates~)
  }

  let next = for at = 0, view = line, stack = stack {
    match stack {
      More(Literal(kind~, open~, close~, depth~, interpolates~), tail~) => {
        let tag = match kind {
          Regexp => regexp
          Symbol => symbol
          Str => string
        }
        lexmatch view with longest {
          re"^$" => break stack
          (re"^#[{]", after=rest) => {
            if interpolates {
              sink.push(at, at + 2, escape)
              continue at + 2, rest, stack.prepend(Interpolation(0))
            }
            sink.push(at, at + 1, tag)
            continue at + 1, view[1:], stack
          }
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            let escaped = s[1].to_int()
            if kind is Regexp {
              sink.push(at, end, regexp)
            } else if interpolates ||
              escaped == '\\'.to_int() ||
              escaped == close ||
              escaped == open {
              sink.push(at, end, escape)
            } else {
              sink.push(at, end, tag)
            }
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            let unit = c.to_int()
            if unit == close && depth == 0 {
              if kind is Regexp {
                // Flags after the closing slash.
                lexmatch rest {
                  (re"^[imxounse]+" as flags, after=more) => {
                    let end = end + flags.length()
                    sink.push(at, end, regexp)
                    after_value()
                    continue end, more, tail
                  }
                  _ => ()
                }
              }
              sink.push(at, end, tag)
              after_value()
              continue end, rest, tail
            }
            sink.push(at, end, tag)
            if open != 0 && unit == open {
              continue end,
                rest,
                tail.prepend(
                  Literal(kind~, open~, close~, depth=depth + 1, interpolates~),
                )
            }
            if open != 0 && unit == close {
              continue end,
                rest,
                tail.prepend(
                  Literal(kind~, open~, close~, depth=depth - 1, interpolates~),
                )
            }
            continue end, rest, stack
          }
        }
      }
      More(Body, ..) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^#[{]", after=rest) => {
            sink.push(at, at + 2, escape)
            continue at + 2, rest, stack.prepend(Interpolation(0))
          }
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, stack
          }
          (re"^[^#\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, string)
            continue end, rest, stack
          }
        }
      _ => {
        let was_spaced_name = spaced_name
        spaced_name = false
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) => {
            spaced_name = was_spaced_name ||
              (at > 0 && is_word_unit(line[at - 1]) && !operand)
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
            re"^<<[~\-]?(?:[a-zA-Z_][a-zA-Z0-9_]*|'[^']*'|\"[^\"]*\"|`[^`]*`)" as s,
            after=rest,
          ) => {
            let body = s[2:]
            let indented = body is ['~' | '-', ..]
            let body = if indented { body[1:] } else { body }
            // `x <<y` appends; a heredoc needs `<<~`, `<<-`, quotes, a
            // capital, or an operand position.
            let heredoc = indented ||
              operand ||
              was_spaced_name ||
              body is ['\'' | '"' | '`' | 'A'..<='Z', ..]
            if !heredoc {
              sink.push(at, at + 2, operator)
              operand = true
              continue at + 2, view[2:], stack
            }
            let end = at + s.length()
            sink.push(at, end, string)
            let quoted = body is ['\'' | '"' | '`', ..]
            heredocs.push({
              terminator: if quoted {
                body[1:body.length() - 1].to_owned()
              } else {
                body.to_owned()
              },
              indented,
              interpolates: !(body is ['\'', ..]),
            })
            after_value()
            continue end, rest, stack
          }
          (re"^\"", after=rest) =>
            continue at + 1,
              rest,
              stack.prepend(open_literal(at, 0, Str, '"', true))
          (re"^'", after=rest) =>
            continue at + 1,
              rest,
              stack.prepend(open_literal(at, 0, Str, '\'', false))
          (re"^`", after=rest) =>
            continue at + 1,
              rest,
              stack.prepend(open_literal(at, 0, Str, '`', true))
          (re"^%[qQwWiIrsx]?[^a-zA-Z0-9 \t=]" as s, after=rest) => {
            // `x % y`, `x %= y` and `n%i+1` divide; a literal needs an
            // operand position, or a name and a space: `puts %w[a]`.
            let lettered = s.length() >= 3 && s[1] is ('a'..<='z' | 'A'..<='Z')
            if !(operand || was_spaced_name) {
              sink.push(at, at + 1, operator)
              operand = true
              continue at + 1, view[1:], stack
            }
            let letter = if lettered { s[1] } else { 'Q' }
            let kind = match letter {
              'r' => Regexp
              's' | 'i' | 'I' => Symbol
              _ => Str
            }
            let interpolates = letter is ('Q' | 'W' | 'I' | 'r' | 'x')
            let frame = open_literal(
              at,
              s.length() - 1,
              kind,
              s[s.length() - 1],
              interpolates,
            )
            continue at + s.length(), rest, stack.prepend(frame)
          }
          (re"^/", after=rest) => {
            let regex = operand ||
              (was_spaced_name && !(rest is [' ' | '=', ..]))
            if regex {
              continue at + 1,
                rest,
                stack.prepend(open_literal(at, 0, Regexp, '/', true))
            }
            sink.push(at, at + 1, operator)
            operand = true
            continue at + 1, rest, stack
          }
          (re"^\?(?:\\.|[^ \t\\])" as s, after=rest) => {
            // `?a` is a character; `x ? a : b` is a conditional.
            let end = at + s.length()
            if (operand || was_spaced_name) &&
              !(rest is [c, ..] && is_word_char(c)) {
              sink.push(at, end, string)
              after_value()
              continue end, rest, stack
            }
            sink.push(at, at + 1, operator)
            operand = true
            continue at + 1, view[1:], stack
          }
          (
            re"^:(?:[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*[?!=]?|@@?[a-zA-Z_][a-zA-Z0-9_]*|\$[a-zA-Z_][a-zA-Z0-9_]*|\[\]=?|<=>|===?|=~|!=|!~|\*\*|[+\-*/%<>!~^&|]|<<|>>|<=|>=|[+\-]@)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            if at > 0 && line[at - 1] == ':' {
              // The second colon of `::`.
              sink.push(at, at + 1, punctuation)
              continue at + 1, view[1:], stack
            }
            // `a ? b :c` is rare; `x ? y : z` has spaces.
            let end = if s.has_suffix("=") && rest is ['>', ..] {
              end - 1
            } else {
              end
            }
            sink.push(at, end, symbol)
            after_value()
            continue end, line[end:], stack
          }
          (re"^:[\"']", after=rest) => {
            let delimiter = view[1]
            continue at + 2,
              rest,
              stack.prepend(
                open_literal(at, 1, Symbol, delimiter, delimiter == '"'),
              )
          }
          (
            re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|0[oO]?[0-7_]+|0[dD][0-9_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)r?i?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            after_value()
            continue end, rest, stack
          }
          (re"^(?:@@?|\$)[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            after_value()
            expect = Nothing
            continue end, rest, stack
          }
          (
            re"^\$(?:[0-9]+|[!@&`'+~=/\\,;.<>_*$?:\"]|-[a-zA-Z0-9_])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, variable.add(Builtin))
            after_value()
            continue end, rest, stack
          }
          (
            re"^[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
            after=rest,
          ) => {
            // A trailing `?` or `!` belongs to a method name, unless an
            // `=` follows (`x!=y`) or it starts a symbol or character.
            let (s, rest) = match rest {
              ['?' | '!', '=', '=' | '~', ..] | ['?' | '!', ':', ':', ..] =>
                (line[at:at + s.length() + 1], rest[1:])
              ['?' | '!', '=', ..] => (s, rest)
              ['?' | '!', ':', ..] => (s, rest)
              ['?' | '!', ..] if !(rest is ['?', c, ..] && is_word_char(c)) =>
                (line[at:at + s.length() + 1], rest[1:])
              _ => (s, rest)
            }
            let end = at + s.length()
            let after_dot = at > 0 &&
              line[at - 1] == '.' &&
              !(at > 1 && line[at - 2] == '.')
            let after_scope = at > 1 &&
              line[at - 1] == ':' &&
              line[at - 2] == ':'
            // `key: value` is a symbol key.
            if !after_dot &&
              expect != MethodName &&
              rest is [':', ..] &&
              !(rest is [':', ':', ..]) &&
              !(rest is [':', c, ..] && is_word_char(c)) &&
              (
                operand ||
                at == 0 ||
                line[at - 1] is (' ' | '(' | '{' | ',' | '|')
              ) {
              sink.push(at, end + 1, symbol)
              operand = true
              continue end + 1, rest[1:], stack
            }
            if !after_dot && is_keyword(s) {
              sink.push(at, end, keyword)
              expect = match s {
                "def" => MethodName
                "class" | "module" => TypeName
                "do" => Block
                _ => Nothing
              }
              operand = !(s
                is ("end" | "true" | "false" | "nil" | "__FILE__" | "__LINE__"))
              continue end, rest, stack
            }
            let tag = match expect {
              MethodName =>
                if rest is ['.', ..] {
                  // `def self.name`: the receiver, then the name.
                  if s == "self" {
                    variable.add(Builtin)
                  } else {
                    variable
                  }
                } else {
                  expect = Nothing
                  function.add(Declaration)
                }
              TypeName =>
                if rest is [':', ':', ..] {
                  constant_tag(s)
                } else if s is ['A'..<='Z', ..] {
                  expect = Nothing
                  type_.add(Declaration)
                } else {
                  expect = Nothing
                  if s == "self" {
                    variable.add(Builtin)
                  } else {
                    variable
                  }
                }
              Parameters => variable.add(Declaration)
              _ => {
                expect = Nothing
                if s is ['A'..<='Z', ..] {
                  if !after_dot && is_builtin(s) && is_call(rest) {
                    function.add(Builtin)
                  } else if is_call(rest) && after_dot {
                    function
                  } else {
                    constant_tag(s)
                  }
                } else if after_dot || after_scope {
                  if is_call(rest) {
                    function
                  } else {
                    property
                  }
                } else if s == "self" {
                  variable.add(Builtin)
                } else if is_builtin(s) {
                  function.add(Builtin)
                } else if is_call(rest) {
                  function
                } else {
                  variable
                }
              }
            }
            sink.push(at, end, tag)
            operand = false
            continue end, rest, stack
          }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Block
            operand = true
            match stack {
              More(Interpolation(depth), tail~) =>
                continue at + 1, rest, tail.prepend(Interpolation(depth + 1))
              _ => continue at + 1, rest, stack
            }
          }
          (re"^[}]", after=rest) => {
            after_value()
            expect = Nothing
            match stack {
              More(Interpolation(0), tail~) => {
                sink.push(at, at + 1, escape)
                continue at + 1, rest, tail
              }
              More(Interpolation(depth), tail~) => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, tail.prepend(Interpolation(depth - 1))
              }
              _ => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, stack
              }
            }
          }
          (re"^\|", after=rest) => {
            match expect {
              Block => {
                sink.push(at, at + 1, punctuation)
                expect = Parameters
              }
              Parameters => {
                sink.push(at, at + 1, punctuation)
                expect = Nothing
              }
              _ => {
                sink.push(at, at + 1, operator)
                operand = true
              }
            }
            continue at + 1, rest, stack
          }
          (re"^::", after=rest) => {
            sink.push(at, at + 2, punctuation)
            continue at + 2, rest, stack
          }
          (re"^(?:&\.|\.)", after=_) => {
            let size = if view is ['&', ..] { 2 } else { 1 }
            sink.push(at, at + size, punctuation)
            continue at + size, view[size:], stack
          }
          (re"^[)\]]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            after_value()
            continue at + 1, rest, stack
          }
          (re"^[(\[,;]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            if !(expect is (MethodName | Parameters)) {
              expect = Nothing
            }
            operand = true
            continue at + 1, rest, stack
          }
          (re"^(?:\.\.\.?|=>|->|[+\-*/%=<>!&|^~?]+|:)" as s, after=rest) => {
            let end = at + s.length()
            // `def ==(other)` defines an operator.
            sink.push(
              at,
              end,
              if expect is MethodName {
                function.add(Declaration)
              } else {
                operator
              },
            )
            if !(expect is Parameters) {
              expect = Nothing
            }
            operand = true
            continue end, rest, stack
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
  (next, heredocs)
}
