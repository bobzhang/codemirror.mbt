///|
/// Tcl as a `Mode[State]`.
///
/// A script is a list of commands separated by newlines and `;`. The first
/// word of a command is its name: a known core command is a keyword and any
/// other name is a function call. `#` starts a comment only where a command
/// may start. `$name` substitutes a variable, `[...]` a command, also inside
/// `"..."` strings. Braces quote without substitution, but most braced
/// words are script bodies or expressions, so their contents are lexed as
/// code. The state is what the next line continues: a command, a comment or
/// a command continued by a trailing backslash, or a quoted string.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("tcl", initial=Command, tokenize_line~)
}

///|
/// The Tcl mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
enum State {
  /// A new command starts.
  Command
  /// The command's arguments, after a line ending in a backslash.
  Continued
  /// A comment, after a comment line ending in a backslash.
  Comment
  /// A `"..."` string left open.
  Quoted
}

///|
/// Where a word is within a command.
priv enum Pos {
  /// Where a command may start: line start, after `;` or `[`.
  Start
  /// Just inside `{`: a script body, a list or an expression.
  Brace
  /// Among a command's arguments.
  Arg
  /// After `proc`: the procedure's name.
  ProcName
  /// After `set`, `incr` and the like: a variable's name.
  VarName
}

///|
/// How `code` stopped.
priv enum Exit {
  /// At the `]` closing a command substitution inside a string.
  Closed
  /// At the end of the line, with the state of the next one.
  End(State)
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
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let function_declaration : @syntax.Tag = function.add(Declaration)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// Tcl's core commands. Command names are case-sensitive.
let commands : Set[String] = Set([
  "after", "append", "apply", "array", "auto_execok", "auto_import", "auto_load",
  "auto_mkindex", "auto_qualify", "auto_reset", "bgerror", "binary", "break", "catch",
  "cd", "chan", "clock", "close", "concat", "continue", "coroutine", "dict", "else",
  "elseif", "encoding", "eof", "error", "eval", "exec", "exit", "expr", "fblocked",
  "fconfigure", "fcopy", "file", "fileevent", "flush", "for", "foreach", "format",
  "gets", "glob", "global", "history", "if", "incr", "info", "interp", "join", "lappend",
  "lassign", "lindex", "linsert", "list", "llength", "lmap", "load", "lrange", "lrepeat",
  "lreplace", "lreverse", "lsearch", "lset", "lsort", "namespace", "open", "package",
  "parray", "pid", "proc", "puts", "pwd", "read", "regexp", "regsub", "rename", "return",
  "scan", "seek", "set", "socket", "source", "split", "string", "subst", "switch",
  "tailcall", "tell", "then", "throw", "time", "trace", "try", "unknown", "unload",
  "unset", "update", "uplevel", "upvar", "variable", "vwait", "while", "yield", "yieldto",
  "zlib",
])

///|
/// Commands whose first argument names a variable.
fn takes_variable(word : StringView) -> Bool {
  word
  is ("set"
  | "append"
  | "lappend"
  | "incr"
  | "unset"
  | "global"
  | "variable"
  | "foreach"
  | "lmap"
  | "gets")
}

///|
fn is_number(word : StringView) -> Bool {
  lexmatch word {
    re"^(?:0[xX][0-9a-fA-F]+|0[bB][01]+|0[oO][0-7]+|[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?|\.[0-9]+(?:[eE][+\-]?[0-9]+)?)$" =>
      true
    _ => false
  }
}

///|
fn is_name(word : StringView) -> Bool {
  lexmatch word {
    re"^(?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*$" => true
    _ => false
  }
}

///|
/// The operators and numbers of an unspaced expression fragment such as
/// `+1` or `<=10`, or `None` when the word is anything else.
fn expression(
  word : StringView,
  from : Int32,
) -> Array[(Int32, Int32, @syntax.Tag)]? {
  let out = []
  for at = from, view = word {
    lexmatch view {
      re"^$" => break
      (
        re"^(?:[*][*]|<<|>>|<=|>=|==|!=|&&|[|][|]|[\-+*/%<>!~\^&|?:])" as s,
        after=rest,
      ) => {
        out.push((at, at + s.length(), operator))
        continue at + s.length(), rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]*)?(?:[eE][+\-]?[0-9]+)?|\.[0-9]+)" as s,
        after=rest,
      ) => {
        out.push((at, at + s.length(), number))
        continue at + s.length(), rest
      }
      _ => return None
    }
  }
  Some(out)
}

///|
/// Whether `line` ends in an odd number of backslashes, which joins the
/// next line to this one.
fn continues(line : StringView) -> Bool {
  let mut n = 0
  let mut i = line.length() - 1
  while i >= 0 && line[i] == '\\' {
    n += 1
    i -= 1
  }
  n % 2 == 1
}

///|
/// A variable substitution at the start of `view`, or `None` for a bare
/// `$`.
fn variable_length(view : StringView) -> Int32? {
  lexmatch view {
    (
      re"^\$(?:[{][^}]*[}]|(?:::)?[a-zA-Z0-9_]+(?:::[a-zA-Z0-9_]+)*)" as s,
      after=_,
    ) => Some(s.length())
    _ => None
  }
}

///|
/// The body of a `"..."` string from `at`, up to and including the closing
/// quote. Returns where it ends and whether it closed on this line.
fn quoted(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  for at = at {
    if at >= line.length() {
      break (at, false)
    }
    match line[at] {
      '"' => {
        sink.push(at, at + 1, string)
        break (at + 1, true)
      }
      '\\' => {
        let end = if at + 1 < line.length() { at + 2 } else { at + 1 }
        sink.push(at, end, escape)
        continue end
      }
      '$' =>
        match variable_length(line[at:]) {
          Some(n) => {
            sink.push(at, at + n, variable)
            continue at + n
          }
          None => {
            sink.push(at, at + 1, string)
            continue at + 1
          }
        }
      '[' => {
        sink.push(at, at + 1, punctuation)
        match code(line, at + 1, Start, sink, nested=true) {
          (end, Closed) => continue end
          (_, End(_)) => break (line.length(), false)
        }
      }
      _ => {
        let mut end = at + 1
        while end < line.length() && !(line[end] is ('"' | '\\' | '$' | '[')) {
          end += 1
        }
        sink.push(at, end, string)
        continue end
      }
    }
  }
}

///|
/// Lex code from `at` in position `pos`. Inside a string (`nested`), the
/// `]` that closes the substitution stops it.
fn code(
  line : StringView,
  at : Int32,
  pos : Pos,
  sink : @syntax.TokenSink,
  nested~ : Bool,
) -> (Int32, Exit) {
  let mut depth = 0
  let end_state = if continues(line) { Continued } else { Command }
  for at = at, pos = pos {
    if at >= line.length() {
      break (at, End(end_state))
    }
    let c = line[at]
    match c {
      ' ' | '\t' => continue at + 1, pos
      '#' if pos is Start ||
        (pos is Brace && at > 0 && line[at - 1] is (' ' | '\t')) => {
        sink.push(at, line.length(), comment)
        let next = if continues(line) { Comment } else { Command }
        break (line.length(), End(next))
      }
      '\\' => {
        let end = if at + 1 < line.length() { at + 2 } else { at + 1 }
        sink.push(at, end, escape)
        continue end, Arg
      }
      '"' => {
        sink.push(at, at + 1, string)
        match quoted(line, at + 1, sink) {
          (end, true) => continue end, Arg
          (end, false) => break (end, End(Quoted))
        }
      }
      '$' =>
        match variable_length(line[at:]) {
          Some(n) => {
            sink.push(at, at + n, variable)
            continue at + n, Arg
          }
          None => continue at + 1, Arg
        }
      '[' => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        continue at + 1, Start
      }
      ']' => {
        sink.push(at, at + 1, punctuation)
        if depth == 0 && nested {
          break (at + 1, Closed)
        }
        depth = if depth > 0 { depth - 1 } else { 0 }
        continue at + 1, Arg
      }
      ';' => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, Start
      }
      '{' => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, Brace
      }
      '}' | '(' | ')' => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, Arg
      }
      _ => {
        let mut end = at + 1
        while end < line.length() &&
              !(line[end]
              is (' '
              | '\t'
              | '['
              | ']'
              | '{'
              | '}'
              | '('
              | ')'
              | ';'
              | '"'
              | '$'
              | '\\')) {
          end += 1
        }
        let next = word(line[at:end], at, pos, sink)
        continue end, next
      }
    }
  }
}

///|
/// Tag a bare word in position `pos` and return the position after it.
fn word(w : StringView, at : Int32, pos : Pos, sink : @syntax.TokenSink) -> Pos {
  let end = at + w.length()
  if is_number(w) {
    sink.push(at, end, number)
    return Arg
  }
  match pos {
    ProcName => {
      sink.push(at, end, function_declaration)
      return Arg
    }
    VarName => {
      if is_name(w) {
        sink.push(at, end, variable)
      }
      return Arg
    }
    Start | Brace if commands.contains(w.to_owned()) => {
      sink.push(at, end, keyword)
      return if w == "proc" {
        ProcName
      } else if takes_variable(w) {
        VarName
      } else {
        Arg
      }
    }
    Start if !(expression(w, at) is Some(_)) => {
      sink.push(at, end, function)
      return Arg
    }
    _ => ()
  }
  if w is ("then" | "else" | "elseif" | "finally") {
    sink.push(at, end, keyword)
  } else if w is ("eq" | "ne" | "in" | "ni" | "lt" | "le" | "gt" | "ge") {
    sink.push(at, end, operator)
  } else if expression(w, at) is Some(parts) {
    for part in parts {
      sink.push(part.0, part.1, part.2)
    }
  }
  Arg
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Comment => {
      sink.push(0, line.length(), comment)
      if continues(line) {
        Comment
      } else {
        Command
      }
    }
    Quoted =>
      match quoted(line, 0, sink) {
        (end, true) =>
          match code(line, end, Arg, sink, nested=false) {
            (_, End(next)) => next
            (_, Closed) => Command
          }
        (_, false) => Quoted
      }
    Command | Continued => {
      let pos = if state is Continued { Arg } else { Start }
      match code(line, 0, pos, sink, nested=false) {
        (_, End(next)) => next
        (_, Closed) => Command
      }
    }
  }
}
