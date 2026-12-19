///|
/// Perl 5 as a `Mode[State]`.
///
/// Quotes and the quote-like operators (`q`, `qq`, `qw`, `qx`, `m`, `qr`,
/// `s`, `tr`, `y`) may span lines, with any delimiter and nesting brackets;
/// POD blocks, heredoc bodies and everything after `__END__` are whole
/// lines. The state is the stack of open quotes plus the heredocs whose
/// bodies come next, each with its terminator.
///
/// Within a line, sigils make variables, `my`, `our`, `local` and `state`
/// declare them, `sub` declares a function, package names are types,
/// barewords before `=>` and in `{key}` subscripts are hash keys, and the
/// built-in functions are built in.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "perl",
    initial={ heredocs: @list.List([]), stack: @list.List([]), },
    tokenize_line~,
  )
}

///|
/// The Perl mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state at a line start.
#derive(Eq, Hash)
struct State {
  /// Heredocs whose bodies come next, first one first.
  heredocs : @list.List[Heredoc]
  /// Quotes open, innermost first.
  stack : @list.List[Frame]
}

///|
#derive(Eq, Hash)
priv struct Heredoc {
  terminator : String
  /// `<<~`: the terminator may be indented.
  indented : Bool
  interpolates : Bool
}

///|
#derive(Eq, Hash)
priv enum Frame {
  /// A quote closed by `close`. A bracket delimiter nests: `open` is its
  /// opening bracket (0 when it does not nest) and `depth` the brackets
  /// open inside. `parts` more delimited parts follow this one, as in
  /// `s/a/b/`, and the last part of a pattern operator ends with `flags`.
  /// The replacement of `s` is a string, so `regexp` is false there.
  Quote(
    regexp~ : Bool,
    flags~ : Bool,
    open~ : Int32,
    close~ : Int32,
    depth~ : Int32,
    interpolates~ : Bool,
    parts~ : Int32,
  )
  /// Between the parts of `s{a} {b}`: the next delimiter opens a part.
  Between(regexp~ : Bool, flags~ : Bool, interpolates~ : Bool, parts~ : Int32)
  /// Inside POD, until `=cut`.
  Pod
  /// After `__END__` or `__DATA__`.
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
let pattern : @syntax.Tag = @syntax.Tag::new(Regexp)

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
fn is_keyword(word : StringView) -> Bool {
  word
  is ("if"
  | "elsif"
  | "else"
  | "unless"
  | "while"
  | "until"
  | "for"
  | "foreach"
  | "do"
  | "last"
  | "next"
  | "redo"
  | "goto"
  | "return"
  | "sub"
  | "package"
  | "use"
  | "no"
  | "require"
  | "my"
  | "our"
  | "local"
  | "state"
  | "and"
  | "or"
  | "not"
  | "xor"
  | "eq"
  | "ne"
  | "lt"
  | "gt"
  | "le"
  | "ge"
  | "cmp"
  | "x"
  | "BEGIN"
  | "END"
  | "INIT"
  | "CHECK"
  | "UNITCHECK"
  | "AUTOLOAD"
  | "DESTROY"
  | "__PACKAGE__"
  | "__FILE__"
  | "__LINE__"
  | "__SUB__"
  | "undef"
  | "eval")
}

///|
fn is_builtin(word : StringView) -> Bool {
  word
  is ("abs"
  | "binmode"
  | "bless"
  | "caller"
  | "chdir"
  | "chmod"
  | "chomp"
  | "chop"
  | "chr"
  | "close"
  | "closedir"
  | "defined"
  | "delete"
  | "die"
  | "each"
  | "eof"
  | "exec"
  | "exists"
  | "exit"
  | "fork"
  | "getc"
  | "glob"
  | "gmtime"
  | "grep"
  | "hex"
  | "index"
  | "int"
  | "join"
  | "keys"
  | "kill"
  | "lc"
  | "lcfirst"
  | "length"
  | "localtime"
  | "lock"
  | "map"
  | "mkdir"
  | "oct"
  | "open"
  | "opendir"
  | "ord"
  | "pack"
  | "pop"
  | "pos"
  | "print"
  | "printf"
  | "push"
  | "quotemeta"
  | "rand"
  | "read"
  | "readdir"
  | "readline"
  | "ref"
  | "rename"
  | "reverse"
  | "rindex"
  | "rmdir"
  | "say"
  | "scalar"
  | "seek"
  | "shift"
  | "sleep"
  | "sort"
  | "splice"
  | "split"
  | "sprintf"
  | "sqrt"
  | "srand"
  | "stat"
  | "substr"
  | "system"
  | "tell"
  | "time"
  | "uc"
  | "ucfirst"
  | "unlink"
  | "unpack"
  | "unshift"
  | "utime"
  | "values"
  | "wait"
  | "waitpid"
  | "wantarray"
  | "warn"
  | "write")
}

///|
/// Names the language predefines.
fn is_special(name : StringView) -> Bool {
  name
  is ("_"
  | "ARGV"
  | "ENV"
  | "INC"
  | "STDIN"
  | "STDOUT"
  | "STDERR"
  | "ARGVOUT"
  | "DATA"
  | "a"
  | "b"
  | "0") ||
  (name.length() > 0 && name.iter().all(c => c is ('0'..<='9')))
}

///|
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `sub`.
  FunctionName
  /// After `package`, `use`, `no` and `require`.
  PackageName
  /// After `my`, `our`, `local` and `state`, until `=` or `;`.
  Declaration
}

///|
fn closing(open : Int32) -> Int32 {
  let close = match open {
    '(' => ')'
    '[' => ']'
    '{' => '}'
    '<' => '>'
    _ => return open
  }
  close.to_int()
}

///|
/// A quote opened by `delimiter`, with `parts` delimited parts.
fn quote(
  regexp~ : Bool,
  flags~ : Bool = regexp,
  interpolates~ : Bool,
  parts~ : Int32,
  delimiter : Int32,
) -> Frame {
  let close = closing(delimiter)
  let open = if close != delimiter { delimiter } else { 0 }
  Quote(regexp~, flags~, open~, close~, depth=0, interpolates~, parts=parts - 1)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  if state.heredocs is More(doc, tail~) {
    let body = if doc.indented { line.trim(chars=" \t") } else { line }
    if body == doc.terminator {
      let start = if doc.indented {
        line.length() - line.trim_start(chars=" \t").length()
      } else {
        0
      }
      sink.push(start, start + body.length(), string)
      return { ..state, heredocs: tail, }
    }
    if doc.interpolates {
      ignore(lex(line, @list.singleton(Body), sink))
    } else {
      sink.push(0, line.length(), string)
    }
    return state
  }
  match state.stack {
    More(Data, ..) => {
      sink.push(0, line.length(), comment)
      return state
    }
    More(Pod, tail~) => {
      sink.push(0, line.length(), comment.add(Doc))
      lexmatch line {
        (re"^=cut(?:[ \t].*)?$", after=_) => return { ..state, stack: tail, }
        _ => return state
      }
    }
    Empty =>
      lexmatch line {
        (re"^=[a-zA-Z].*", after=_) => {
          sink.push(0, line.length(), comment.add(Doc))
          let stack = if line.has_prefix("=cut") {
            state.stack
          } else {
            @list.singleton(Pod)
          }
          return { ..state, stack, }
        }
        (re"^__(?:END|DATA)__[ \t]*$", after=_) => {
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
  { heredocs, stack, }
}

///|
/// The quote-like operators: whether each is a regular expression, whether
/// it interpolates, and how many parts it has.
fn quote_like(word : StringView) -> (Bool, Bool, Int32)? {
  match word {
    "q" | "qw" => Some((false, false, 1))
    "qq" | "qx" => Some((false, true, 1))
    "m" | "qr" => Some((true, true, 1))
    "s" => Some((true, true, 2))
    "tr" | "y" => Some((true, false, 2))
    _ => None
  }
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
  // Whether an operand may start here: `/` and `%` then open a pattern and
  // a hash rather than dividing.
  let mut operand = true
  let next = for at = 0, view = line, stack = stack {
    match stack {
      More(Between(regexp~, flags~, interpolates~, parts~), tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
          (re"^#.*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, if regexp { pattern } else { string })
            continue end,
              rest,
              tail.prepend(
                quote(regexp~, flags~, interpolates~, parts~, c.to_int()),
              )
          }
        }
      More(
        Quote(regexp~, flags~, open~, close~, depth~, interpolates~, parts~),
        tail~,
      ) => {
        let tag = if regexp { pattern } else { string }
        lexmatch view with longest {
          re"^$" => break stack
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            let escaped = s[1].to_int()
            if !regexp &&
              (interpolates || escaped == '\\'.to_int() || escaped == close) {
              sink.push(at, end, escape)
            } else {
              sink.push(at, end, tag)
            }
            continue end, rest, stack
          }
          (
            re"^(?:\$#?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*|\$[{][a-zA-Z_][a-zA-Z0-9_]*[}]|\$[0-9&`'+!@/\\,;.]|@[a-zA-Z_][a-zA-Z0-9_]*)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            // `$` before the closing delimiter, as in `/a$/`, is an anchor.
            if !interpolates ||
              (regexp && s.length() == 2 && s[1].to_int() == close) {
              sink.push(at, at + 1, tag)
              continue at + 1, view[1:], stack
            }
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            let unit = c.to_int()
            sink.push(at, end, tag)
            if unit == close && depth == 0 {
              if parts > 0 {
                // The replacement of `s` interpolates like a string; the
                // lists of `tr` stay patterns.
                let regexp = regexp && !interpolates
                if open != 0 {
                  continue end,
                    rest,
                    tail.prepend(
                      Between(regexp~, flags~, interpolates~, parts~),
                    )
                }
                continue end,
                  rest,
                  tail.prepend(
                    Quote(
                      regexp~,
                      flags~,
                      open~,
                      close~,
                      depth=0,
                      interpolates~,
                      parts=parts - 1,
                    ),
                  )
              }
              operand = false
              if flags {
                lexmatch rest {
                  (re"^[a-zA-Z]+" as flags, after=more) => {
                    sink.push(end, end + flags.length(), pattern)
                    continue end + flags.length(), more, tail
                  }
                  _ => ()
                }
              }
              continue end, rest, tail
            }
            if open != 0 && unit == open {
              continue end,
                rest,
                tail.prepend(
                  Quote(
                    regexp~,
                    flags~,
                    open~,
                    close~,
                    depth=depth + 1,
                    interpolates~,
                    parts~,
                  ),
                )
            }
            if open != 0 && unit == close {
              continue end,
                rest,
                tail.prepend(
                  Quote(
                    regexp~,
                    flags~,
                    open~,
                    close~,
                    depth=depth - 1,
                    interpolates~,
                    parts~,
                  ),
                )
            }
            continue end, rest, stack
          }
        }
      }
      More(Body, ..) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            continue end, rest, stack
          }
          (
            re"^(?:\$#?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*|\$[{][a-zA-Z_][a-zA-Z0-9_]*[}]|\$[0-9&`'+!@/\\,;.]|@[a-zA-Z_][a-zA-Z0-9_]*)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^[^\\$@]+" as s, after=rest) => {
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
      _ =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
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
            re"^<<~?(?:[a-zA-Z_][a-zA-Z0-9_]*|'[^']*'|\"[^\"]*\")" as s,
            after=rest,
          ) => {
            if !operand && !(s[2:] is ['\'' | '"' | '~' | 'A'..<='Z', ..]) {
              sink.push(at, at + 2, operator)
              operand = true
              continue at + 2, view[2:], stack
            }
            let end = at + s.length()
            sink.push(at, end, string)
            let body = s[2:]
            let indented = body is ['~', ..]
            let body = if indented { body[1:] } else { body }
            let quoted = body is ['\'' | '"', ..]
            heredocs.push({
              terminator: if quoted {
                body[1:body.length() - 1].to_owned()
              } else {
                body.to_owned()
              },
              indented,
              interpolates: !(body is ['\'', ..]),
            })
            operand = false
            continue end, rest, stack
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1,
              rest,
              stack.prepend(
                quote(regexp=false, interpolates=true, parts=1, '"'.to_int()),
              )
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1,
              rest,
              stack.prepend(
                quote(regexp=false, interpolates=false, parts=1, '\''.to_int()),
              )
          }
          (re"^`", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1,
              rest,
              stack.prepend(
                quote(regexp=false, interpolates=true, parts=1, '`'.to_int()),
              )
          }
          (re"^/", after=rest) => {
            if operand {
              sink.push(at, at + 1, pattern)
              continue at + 1,
                rest,
                stack.prepend(
                  quote(regexp=true, interpolates=true, parts=1, '/'.to_int()),
                )
            }
            sink.push(at, at + 1, operator)
            operand = true
            continue at + 1, rest, stack
          }
          (
            re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9_]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            // `1..3` is a range, not `1.` and `.3`.
            let (end, rest) = if s.has_suffix(".") && rest is ['.', ..] {
              (end - 1, view[s.length() - 1:])
            } else {
              (end, rest)
            }
            sink.push(at, end, number)
            operand = false
            continue end, rest, stack
          }
          (
            re"^(?:\$#?|[@%&])(?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            if s[0] is ('%' | '&') && !operand {
              sink.push(at, at + 1, operator)
              operand = true
              continue at + 1, view[1:], stack
            }
            let sigil = if s is ['$', '#', ..] { 2 } else { 1 }
            let name = s[sigil:]
            let tag = if s[0] == '&' {
              function
            } else if expect == Declaration {
              variable.add(Declaration)
            } else if is_special(name) {
              variable.add(Builtin)
            } else {
              variable
            }
            sink.push(at, end, tag)
            operand = false
            continue end, rest, stack
          }
          (
            re"^\$(?:\^[A-Z]|[0-9]+|[&`'+!@/\\,;.|$<>()\[\]_0])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, variable.add(Builtin))
            operand = false
            continue end, rest, stack
          }
          (re"^\$[{](?:\^[A-Z_]+|[0-9]+)[}]" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable.add(Builtin))
            operand = false
            continue end, rest, stack
          }
          (re"^[$@%&]" as c, after=rest) => {
            // A dereference: `@{$ref}`, `%$ref`, `&$code`.
            if c != '$' && !operand {
              sink.push(at, at + 1, operator)
              operand = true
              continue at + 1, rest, stack
            }
            sink.push(at, at + 1, variable)
            continue at + 1, rest, stack
          }
          (
            re"^[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let after_arrow = at > 1 &&
              line[at - 1] == '>' &&
              line[at - 2] == '-'
            let key = rest.trim_start(chars=" \t") is ['=', '>', ..] ||
              (
                at > 0 &&
                line[at - 1] == '{' &&
                rest.trim_start(chars=" \t") is ['}', ..]
              ) ||
              (
                at > 1 &&
                line[at - 2] == '{' &&
                line[at - 1] == ' ' &&
                rest.trim_start(chars=" \t") is ['}', ..]
              )
            if key && !s.contains("::") {
              sink.push(at, end, property)
              operand = false
              continue end, rest, stack
            }
            if !after_arrow &&
              expect != FunctionName &&
              quote_like(s) is Some((regexp, interpolates, parts)) {
              // The delimiter: not a word character, and not `=` of `=>`
              // or `,` after a bareword.
              let spaced = rest.trim_start(chars=" \t")
              let gap = rest.length() - spaced.length()
              match spaced {
                [
                  '='
                  | ','
                  | ';'
                  | ')'
                  | 'a'..<='z'
                  | 'A'..<='Z'
                  | '0'..<='9'
                  | '_',
                  ..,
                ] => ()
                ['#', ..] if gap > 0 => ()
                [d, ..] => {
                  let open_end = end + gap + 1
                  sink.push(at, open_end, if regexp { pattern } else { string })
                  operand = false
                  continue open_end,
                    spaced[1:],
                    stack.prepend(
                      quote(regexp~, interpolates~, parts~, d.to_int()),
                    )
                }
                [] => ()
              }
            }
            if !after_arrow && is_keyword(s) {
              sink.push(at, end, keyword)
              expect = match s {
                "sub" => FunctionName
                "package" | "use" | "no" | "require" => PackageName
                "my" | "our" | "local" | "state" => Declaration
                _ => Nothing
              }
              operand = true
              continue end, rest, stack
            }
            let tag = match expect {
              FunctionName => function.add(Declaration)
              PackageName => type_
              _ =>
                if after_arrow {
                  function
                } else if rest is [':', ':', ..] || s.contains("::") {
                  // `Package::Name->new` names a class; `Foo::bar(1)` a
                  // function in a package.
                  match s.rev_find("::") {
                    Some(i) if !(s[i + 2:] is ['A'..<='Z', ..]) &&
                      rest.trim_start(chars=" \t") is ['(', ..] => {
                      sink.push(at, at + i, type_)
                      sink.push(at + i, at + i + 2, punctuation)
                      function
                    }
                    _ => type_
                  }
                } else if is_builtin(s) {
                  function.add(Builtin)
                } else if is_special(s) {
                  variable.add(Builtin)
                } else if s is ['A'..<='Z', ..] {
                  type_
                } else {
                  function
                }
            }
            if !(expect is Declaration) {
              expect = Nothing
            }
            let start = match s.rev_find("::") {
              Some(i) if tag == function && expect != FunctionName => at + i + 2
              _ => at
            }
            sink.push(start, end, tag)
            operand = !(tag == type_)
            continue end, rest, stack
          }
          (re"^(?:->|=>|=~|!~|::)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, if s == "::" { punctuation } else { operator })
            operand = true
            continue end, rest, stack
          }
          (re"^[+\-*/%=<>!&|^~?:.]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            if s is ("=" | "||=" | "//=") {
              expect = Nothing
            }
            operand = true
            continue end, rest, stack
          }
          (re"^[)\]}]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            operand = false
            continue at + 1, rest, stack
          }
          (re"^[;]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Nothing
            operand = true
            continue at + 1, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            operand = true
            continue end, rest, stack
          }
        }
    }
  }
  (next, heredocs)
}
