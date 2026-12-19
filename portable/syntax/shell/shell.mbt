///|
/// POSIX shell and Bash as a `Mode[State]`.
///
/// Quotes, command substitutions and here-documents survive a line end.
/// The state holds the stack of open quotes and substitutions, the
/// here-documents still to be read with their terminators, and whether the
/// line ended in a backslash, which makes the next line continue a command
/// rather than start one.
///
/// Within a line, the first word of a command is a function (a built-in
/// one for the shell's own commands), options are attributes, and `NAME=`
/// declares a variable. Other arguments are plain text.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "shell",
    initial={
      heredocs: @list.List([]),
      stack: @list.List([]),
      start: Command,
      body: @list.List([]),
    },
    tokenize_line~,
  )
}

///|
/// The shell mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state at a line start.
#derive(Eq, Hash)
struct State {
  /// Here-documents whose bodies come next, first one first.
  heredocs : @list.List[Heredoc]
  /// Quotes and substitutions open, innermost first.
  stack : @list.List[Frame]
  /// How the line starts: with a command, continuing one after a
  /// backslash, or with a `case` pattern.
  start : Start
  /// Substitutions and quotes open inside the current here-document's
  /// body, above its `Body` frame; empty when none is.
  body : @list.List[Frame]
}

///|
#derive(Eq, Hash)
priv enum Start {
  Command
  Continued
  Pattern
}

///|
#derive(Eq, Hash)
priv struct Heredoc {
  /// The line that ends the body.
  terminator : String
  /// `<<-`: leading tabs are stripped from the body and terminator.
  strip_tabs : Bool
  /// An unquoted terminator: the body expands `$` and backquotes.
  expand : Bool
}

///|
#derive(Eq, Hash)
priv enum Frame {
  /// `"..."`.
  Double
  /// `'...'`, or `$'...'` with backslash escapes.
  Single(ansi~ : Bool)
  /// `$(...)` at this parenthesis depth, inside a string or not.
  /// `assign`: opened inside the value of `NAME=`, which resumes after it.
  Substitution(depth~ : Int32, quoted~ : Bool, assign~ : Bool)
  /// `$((...))` at this parenthesis depth.
  Arithmetic(depth~ : Int32, quoted~ : Bool)
  /// `` `...` ``.
  Backquote(quoted~ : Bool, assign~ : Bool)
  /// The elements of `NAME=(...)`.
  Elements
  /// `${...}`; past its operator, the rest is a word.
  Parameter(quoted~ : Bool, word~ : Bool)
  /// The body of an expanding here-document, for one line.
  Body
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
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
/// Reserved words, and whether a command may follow them.
fn reserved(word : StringView) -> Bool? {
  match word {
    "if"
    | "then"
    | "else"
    | "elif"
    | "while"
    | "until"
    | "do"
    | "time"
    | "!"
    | "{" => Some(true)
    "fi"
    | "done"
    | "esac"
    | "case"
    | "for"
    | "select"
    | "function"
    | "in"
    | "[["
    | "]]"
    | "}" => Some(false)
    _ => None
  }
}

///|
/// The shell's own commands.
fn is_builtin(word : StringView) -> Bool {
  word
  is ("."
  | ":"
  | "["
  | "alias"
  | "bg"
  | "bind"
  | "break"
  | "builtin"
  | "caller"
  | "cd"
  | "command"
  | "compgen"
  | "complete"
  | "continue"
  | "declare"
  | "dirs"
  | "disown"
  | "echo"
  | "enable"
  | "eval"
  | "exec"
  | "exit"
  | "export"
  | "false"
  | "fc"
  | "fg"
  | "getopts"
  | "hash"
  | "help"
  | "history"
  | "jobs"
  | "kill"
  | "let"
  | "local"
  | "logout"
  | "mapfile"
  | "popd"
  | "printf"
  | "pushd"
  | "pwd"
  | "read"
  | "readarray"
  | "readonly"
  | "return"
  | "set"
  | "shift"
  | "shopt"
  | "source"
  | "suspend"
  | "test"
  | "times"
  | "trap"
  | "true"
  | "type"
  | "typeset"
  | "ulimit"
  | "umask"
  | "unalias"
  | "unset"
  | "wait")
}

///|
/// Commands whose arguments may be assignments.
fn declares(word : StringView) -> Bool {
  word is ("export" | "local" | "declare" | "readonly" | "typeset")
}

///|
/// What the next word means.
#derive(Eq)
priv enum Expect {
  /// A command name, or an assignment before one.
  Command
  /// An argument.
  Argument
  /// An argument of `export` and the like: assignments declare.
  Declaration
  /// The variable after `for` or `select`.
  LoopName
  /// The `in` after `for x`.
  In
  /// The `in` after `case word`.
  CaseIn
  /// A `case` pattern, up to its `)`.
  Pattern
  /// The word after `case`.
  CaseWord
  /// The name after `function`.
  FunctionName
}

///|
fn is_word_break(c : UInt16) -> Bool {
  c is (' ' | '\t' | ';' | '&' | '|' | '(' | ')' | '<' | '>')
}

///|
/// The parts of a here-document opener after `<<`: `-`, then a word,
/// possibly quoted.
fn heredoc(opener : StringView) -> Heredoc {
  let strip_tabs = opener is ['-', ..]
  let buf = StringBuilder()
  let mut expand = true
  for c in opener.iter() {
    match c {
      '-' | ' ' | '\t' if buf.is_empty() => ()
      '\'' | '"' | '\\' => expand = false
      c => buf.write_char(c)
    }
  }
  { terminator: buf.to_string(), strip_tabs, expand, }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  // A here-document body line. The body starts after the line that opened
  // it ends, which a backslash or an open quote postpones.
  let in_quote = state.stack is More(Double | Single(..) | Parameter(..), ..)
  if state.start != Continued && !in_quote && state.heredocs is More(doc, tail~) {
    if state.body is Empty {
      let text = if doc.strip_tabs { line.trim_start(chars="\t") } else { line }
      if text == doc.terminator {
        sink.push(line.length() - text.length(), line.length(), string)
        return { ..state, heredocs: tail, }
      }
      if !doc.expand {
        sink.push(0, line.length(), string)
        return state
      }
    }
    // A substitution opened in the body may span lines.
    let from = if state.body is Empty {
      @list.singleton(Body)
    } else {
      state.body
    }
    let start : Expect = if from is More(Substitution(..) | Backquote(..), ..) {
      Command
    } else {
      Argument
    }
    let (stack, _, _, _) = lex(line, from, start, sink)
    let body = match stack {
      More(Body, tail=Empty) => @list.List([])
      _ => stack
    }
    return { ..state, body, }
  }
  let start : Expect = match state.start {
    Command => Command
    Continued => Argument
    Pattern => Pattern
  }
  let (stack, heredocs, continued, expect) = lex(line, state.stack, start, sink)
  let start : Start = if expect is (Pattern | CaseIn) {
    Pattern
  } else if continued {
    Continued
  } else {
    Command
  }
  let heredocs = if heredocs.is_empty() {
    state.heredocs
  } else {
    @list.List([..state.heredocs, ..heredocs])
  }
  { ..state, heredocs, stack, start, }
}

///|
/// Tokenize `line` from `stack`. Returns the stack at the end, the
/// here-documents opened, whether the line ended in a backslash, and what
/// the next word would be.
fn lex(
  line : StringView,
  stack : @list.List[Frame],
  start : Expect,
  sink : @syntax.TokenSink,
) -> (@list.List[Frame], Array[Heredoc], Bool, Expect) {
  let heredocs = []
  let mut continued = false
  let mut expect = start
  // Inside the value of an assignment, until the word ends.
  let mut value = false
  // After a substitution closes: the value of `NAME=` it sat in resumes,
  // or else the word it is part of was an argument.
  fn resume(assign : Bool) {
    if assign {
      value = true
      expect = Command
    } else {
      expect = Argument
    }
  }

  // An argument word read so far, to keep its parts together.
  fn argument() {
    if !value {
      expect = match expect {
        Declaration => Declaration
        CaseWord => CaseIn
        LoopName => In
        Pattern => Pattern
        _ => Argument
      }
    }
  }

  let next = for at = 0, view = line, stack = stack {
    let at_word_start = at == 0 || is_word_break(line[at - 1])
    match stack {
      More(Double | Body as frame, tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^\\[$`\"\\]" as s, after=rest) => {
            let end = at + s.length()
            if frame is Body && s == "\\\"" {
              sink.push(at, end, string)
            } else {
              sink.push(at, end, escape)
            }
            continue end, rest, stack
          }
          (re"^\\$", after=rest) => {
            sink.push(at, at + 1, escape)
            continue at + 1, rest, stack
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            if frame is Double {
              continue at + 1, rest, tail
            }
            continue at + 1, rest, stack
          }
          (re"^\$\(\(", after=rest) => {
            sink.push(at, at + 3, escape)
            continue at + 3,
              rest,
              stack.prepend(Arithmetic(depth=0, quoted=true))
          }
          (re"^\$\(", after=rest) => {
            sink.push(at, at + 2, escape)
            let assign = value
            value = false
            expect = Command
            continue at + 2,
              rest,
              stack.prepend(Substitution(depth=0, quoted=true, assign~))
          }
          (re"^`", after=rest) => {
            sink.push(at, at + 1, escape)
            let assign = value
            value = false
            expect = Command
            continue at + 1,
              rest,
              stack.prepend(Backquote(quoted=true, assign~))
          }
          (re"^\$[{]", after=rest) => {
            sink.push(at, at + 2, variable)
            continue at + 2,
              rest,
              stack.prepend(Parameter(quoted=true, word=false))
          }
          (re"^\$(?:[a-zA-Z_][a-zA-Z0-9_]*|[0-9]|[@*#?$!\-])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^[^\\\"$`]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
          (re"^[\\$]", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack
          }
        }
      More(Single(ansi~), tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, tail
          }
          (
            re"^\\(?:x[0-9a-fA-F][0-9a-fA-F]?|u[0-9a-fA-F]+|U[0-9a-fA-F]+|[0-7][0-7]?[0-7]?|c.|.)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            if ansi {
              sink.push(at, end, escape)
              continue end, rest, stack
            }
            sink.push(at, at + 1, string)
            continue at + 1, view[1:], stack
          }
          (re"^[^'\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
          (re"^\\", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack
          }
        }
      More(Parameter(quoted~, word~), tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[}]", after=rest) => {
            sink.push(at, at + 1, variable)
            if !quoted {
              argument()
            }
            continue at + 1, rest, tail
          }
          (re"^(?::?[\-=+?]|##?|%%?|//?|\^\^?|,,?|@|:)" as s, after=rest) => {
            let end = at + s.length()
            if word {
              continue end, rest, stack
            }
            if s == "#" && at > 0 && line[at - 1] == '{' {
              // `${#name}`: the length of the name that follows.
              sink.push(at, end, operator)
              continue end, rest, stack
            }
            sink.push(at, end, operator)
            continue end, rest, tail.prepend(Parameter(quoted~, word=true))
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(Double)
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(Single(ansi=false))
          }
          (re"^\$[{]", after=rest) => {
            sink.push(at, at + 2, variable)
            continue at + 2,
              rest,
              stack.prepend(Parameter(quoted=true, word=false))
          }
          (re"^\$(?:[a-zA-Z_][a-zA-Z0-9_]*|[0-9]|[@*#?$!\-])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^[^}:#%/^,@?=+\-\"'$!]+" as s, after=rest) => {
            let end = at + s.length()
            // The name right after `${`, `${#` or `${!`.
            if starts_parameter(line, at) {
              sink.push(at, end, variable)
            }
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            // `${#name}`, `${!name}`: the name follows its operator.
            if c is ('#' | '!') && at > 0 && line[at - 1] == '{' {
              sink.push(at, end, operator)
            }
            continue end, rest, stack
          }
        }
      More(Arithmetic(depth~, quoted~), tail~) =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
          (re"^\)\)", after=rest) => {
            if depth > 0 {
              sink.push(at, at + 1, punctuation)
              continue at + 1,
                view[1:],
                tail.prepend(Arithmetic(depth=depth - 1, quoted~))
            }
            sink.push(at, at + 2, if quoted { escape } else { punctuation })
            if !quoted {
              argument()
            }
            continue at + 2, rest, tail
          }
          (re"^\(", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1,
              rest,
              tail.prepend(Arithmetic(depth=depth + 1, quoted~))
          }
          (re"^\)", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1,
              rest,
              tail.prepend(
                Arithmetic(depth=if depth > 0 { depth - 1 } else { 0 }, quoted~),
              )
          }
          (
            re"^(?:0[xX][0-9a-fA-F]+|[0-9]+(?:#[0-9a-zA-Z@_]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, stack
          }
          (re"^\$?[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^\$[{]", after=rest) => {
            sink.push(at, at + 2, variable)
            continue at + 2,
              rest,
              stack.prepend(Parameter(quoted=true, word=false))
          }
          (re"^\$\(", after=rest) => {
            sink.push(at, at + 2, escape)
            let assign = value
            value = false
            expect = Command
            continue at + 2,
              rest,
              stack.prepend(Substitution(depth=0, quoted=true, assign~))
          }
          (re"^\$(?:[0-9]|[@*#?$!\-])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (re"^[+\-*/%<>=!&|^~?:,]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            continue end, rest, stack
          }
        }
      _ =>
        lexmatch view with longest {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) => {
            value = false
            continue at + s.length(), rest, stack
          }
          (re"^#.*" as s, after=rest) => {
            if !at_word_start {
              continue at + 1, view[1:], stack
            }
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
          (re"^\\$", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continued = true
            continue at + 1, rest, stack
          }
          (re"^\\." as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, escape)
            argument()
            continue end, rest, stack
          }
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, string)
            argument()
            continue at + 1, rest, stack.prepend(Double)
          }
          (re"^\$'", after=rest) => {
            sink.push(at, at + 2, string)
            argument()
            continue at + 2, rest, stack.prepend(Single(ansi=true))
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            argument()
            continue at + 1, rest, stack.prepend(Single(ansi=false))
          }
          (re"^\$\(\(", after=rest) => {
            sink.push(at, at + 3, punctuation)
            continue at + 3,
              rest,
              stack.prepend(Arithmetic(depth=0, quoted=false))
          }
          (re"^\(\(", after=rest) => {
            if !(expect is (Command | LoopName)) {
              sink.push(at, at + 1, punctuation)
              expect = Command
              continue at + 1, view[1:], stack
            }
            sink.push(at, at + 2, punctuation)
            continue at + 2,
              rest,
              stack.prepend(Arithmetic(depth=0, quoted=false))
          }
          (re"^\$\(", after=rest) => {
            sink.push(at, at + 2, punctuation)
            argument()
            let assign = value
            value = false
            expect = Command
            continue at + 2,
              rest,
              stack.prepend(Substitution(depth=0, quoted=false, assign~))
          }
          (re"^`", after=rest) =>
            match stack {
              More(Backquote(quoted~, assign~), tail~) => {
                sink.push(at, at + 1, if quoted { escape } else { punctuation })
                resume(assign)
                continue at + 1, rest, tail
              }
              _ => {
                sink.push(at, at + 1, punctuation)
                argument()
                let assign = value
                value = false
                expect = Command
                continue at + 1,
                  rest,
                  stack.prepend(Backquote(quoted=false, assign~))
              }
            }
          (re"^\$[{]", after=rest) => {
            sink.push(at, at + 2, variable)
            continue at + 2,
              rest,
              stack.prepend(Parameter(quoted=false, word=false))
          }
          (re"^\$(?:[a-zA-Z_][a-zA-Z0-9_]*|[0-9]|[@*#?$!\-])" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            argument()
            continue end, rest, stack
          }
          (
            re"^<<-?[ \t]*(?:'[^']*'|\"[^\"]*\"|\\?[a-zA-Z0-9_\-.]+)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, string)
            heredocs.push(heredoc(s[2:]))
            continue end, rest, stack
          }
          (
            re"^(?:[0-9]*(?:>>?|<<<|<>|<|>&|<&|>\|)|&>>?|\|\||&&|;;&?|;&|[|&;])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            value = false
            if s is (";" | ";;" | ";;&" | ";&") {
              sink.push(at, end, punctuation)
            } else {
              sink.push(at, end, operator)
            }
            expect = if s is (";;" | ";;&" | ";&") {
              Pattern
            } else if expect == Pattern && s == "|" {
              Pattern
            } else if s is ("|" | "||" | "&&" | ";" | "&" | "|&") {
              Command
            } else {
              Argument
            }
            continue end, rest, stack
          }
          (re"^\(", after=rest) => {
            sink.push(at, at + 1, punctuation)
            if value {
              // `NAME=(a b)` assigns an array.
              value = false
              continue at + 1, rest, stack.prepend(Elements)
            }
            if expect != Pattern {
              expect = Command
            }
            match stack {
              More(Substitution(depth~, quoted~, assign~), tail~) =>
                continue at + 1,
                  rest,
                  tail.prepend(Substitution(depth=depth + 1, quoted~, assign~))
              _ => continue at + 1, rest, stack
            }
          }
          (re"^\)", after=rest) =>
            match stack {
              More(Substitution(depth=0, quoted~, assign~), tail~) => {
                sink.push(at, at + 1, if quoted { escape } else { punctuation })
                resume(assign)
                continue at + 1, rest, tail
              }
              More(Substitution(depth~, quoted~, assign~), tail~) => {
                sink.push(at, at + 1, punctuation)
                expect = Command
                continue at + 1,
                  rest,
                  tail.prepend(Substitution(depth=depth - 1, quoted~, assign~))
              }
              More(Elements, tail~) => {
                sink.push(at, at + 1, punctuation)
                value = true
                expect = Command
                continue at + 1, rest, tail
              }
              _ => {
                sink.push(at, at + 1, punctuation)
                // After a `case` pattern a command follows.
                if expect == Pattern {
                  expect = Command
                }
                continue at + 1, rest, stack
              }
            }
          (re"^[^ \t;&|()<>\"'`$\\]+" as s, after=rest) => {
            let end = at + s.length()
            if value {
              continue end, rest, stack
            }
            if stack is More(Elements, ..) {
              ignore(word(line, at, s, rest, Argument, sink))
              continue end, rest, stack
            }
            match word(line, at, s, rest, expect, sink) {
              Some(next) => expect = next
              None => {
                value = true
                expect = if expect == Declaration {
                  Declaration
                } else {
                  Command
                }
              }
            }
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
  (next, heredocs, continued, expect)
}

///|
/// Tokenize one unquoted word `s` at `at`, and return what the next word
/// is, or `None` after an assignment, whose value runs to the end of the
/// word.
fn word(
  line : StringView,
  at : Int32,
  s : StringView,
  rest : StringView,
  expect : Expect,
  sink : @syntax.TokenSink,
) -> Expect? {
  let end = at + s.length()
  let whole = at == 0 || is_word_break(line[at - 1])
  let whole = whole && (rest.is_empty() || is_word_break(rest[0]))
  match expect {
    Command | Declaration =>
      // `NAME=value`, `NAME+=value`, `NAME[i]=value`.
      lexmatch s {
        (re"^[a-zA-Z_][a-zA-Z0-9_]*" as name, after=tail) => {
          guard tail is (['=', ..] | ['+', '=', ..] | ['[', ..]) &&
            s.contains("=") else {
            ()
          }
          let name_end = at + name.length()
          sink.push(at, name_end, variable.add(Declaration))
          let eq = at + s.find("=").unwrap()
          let op_start = if line[eq - 1] == '+' { eq - 1 } else { eq }
          sink.push(op_start, eq + 1, operator)
          return None
        }
        _ => ()
      }
    _ => ()
  }
  match expect {
    Command if whole && reserved(s) is Some(command) => {
      sink.push(at, end, keyword)
      return Some(
        match s {
          "for" | "select" => LoopName
          "case" => CaseWord
          "function" => FunctionName
          _ => if command { Command } else { Argument }
        },
      )
    }
    Command => {
      // `name()` defines a function.
      let defines = rest.trim_start(chars=" \t") is ['(', ..] &&
        rest.trim_start(chars=" \t")[1:].trim_start(chars=" \t") is [')', ..]
      let tag = if defines {
        function.add(Declaration)
      } else if is_builtin(s) {
        function.add(Builtin)
      } else {
        function
      }
      sink.push(at, end, tag)
      return Some(if declares(s) { Declaration } else { Argument })
    }
    FunctionName => {
      sink.push(at, end, function.add(Declaration))
      return Some(Argument)
    }
    LoopName => {
      sink.push(at, end, variable.add(Declaration))
      return Some(In)
    }
    In if whole && s == "in" => {
      sink.push(at, end, keyword)
      return Some(Argument)
    }
    CaseIn if whole && s == "in" => {
      sink.push(at, end, keyword)
      return Some(Pattern)
    }
    Pattern if whole && s == "esac" => {
      sink.push(at, end, keyword)
      return Some(Argument)
    }
    Pattern => return Some(Pattern)
    In if whole && s == "do" => {
      sink.push(at, end, keyword)
      return Some(Command)
    }
    _ => ()
  }
  if whole && s is ("]" | "]]" | "}") {
    sink.push(at, end, if s == "]]" { keyword } else { punctuation })
    return Some(Argument)
  }
  if whole && s.iter().all(c => c is ('0'..<='9')) {
    sink.push(at, end, number)
  } else if (at == 0 || is_word_break(line[at - 1])) && s is ['-', ..] {
    // An option, up to an `=`.
    let option_end = match s.find("=") {
      Some(i) => at + i
      None => end
    }
    sink.push(at, option_end, attribute)
  }
  Some(
    match expect {
      Declaration => Declaration
      CaseWord => CaseIn
      _ => Argument
    },
  )
}

///|
/// Whether a parameter's name starts at `at`: right after `${`, or after
/// the `#` or `!` of `${#name}` and `${!name}`.
fn starts_parameter(line : StringView, at : Int32) -> Bool {
  at > 0 &&
  (
    line[at - 1] == '{' ||
    (line[at - 1] is ('#' | '!') && at > 1 && line[at - 2] == '{')
  )
}
