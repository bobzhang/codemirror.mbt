///|
/// CMake as a `Mode[State]`.
///
/// A CMake file is a list of command invocations, `name(arguments)`. The
/// command name is a function, or a keyword for the commands that make
/// control flow and definitions. Arguments are bracket arguments, quoted
/// strings or unquoted words, with `${VAR}`, `$ENV{VAR}` and `$CACHE{VAR}`
/// references and `$<...>` generator expressions. Arguments, quoted strings,
/// bracket arguments `[=[ ]=]` and bracket comments `#[[ ]]` may span lines,
/// which is what the state holds.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "cmake",
    initial={
      depth: 0,
      condition: false,
      declaring: false,
      genex: 0,
      inner: Code,
    },
    tokenize_line~,
  )
}

///|
/// The CMake mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next line starts.
#derive(Eq, Hash, Debug)
struct State {
  /// Open parentheses: 0 between commands, 1 or more among arguments.
  depth : Int32
  /// The arguments are a condition, of `if`, `elseif`, `while` and the like.
  condition : Bool
  /// The next argument names the function or macro being defined.
  declaring : Bool
  /// Open `$<...>` generator expressions.
  genex : Int32
  /// A construct left open at the end of the line.
  inner : Inner
}

///|
#derive(Eq, Hash, Debug)
priv enum Inner {
  Code
  /// Inside a quoted argument.
  Quoted
  /// Inside a bracket argument with this many `=`.
  Bracket(Int32)
  /// Inside a bracket comment with this many `=`.
  Comment(Int32)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let function_declaration : @syntax.Tag = @syntax.Tag::new(Function).add(
  Declaration,
)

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
let constant : @syntax.Tag = @syntax.Tag::new(Variable)
  .add(Readonly)
  .add(Builtin)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// What a command name means for its arguments.
priv enum Command {
  /// A command that is control flow or a definition: a keyword.
  Control
  /// `if`, `elseif`, `while` and their closers: the arguments are a
  /// condition.
  Condition
  /// `function` and `macro`: the first argument is the name defined.
  Definition
  /// Any other command: a function call.
  Call
}

///|
fn command(name : StringView) -> Command {
  match name.to_lower() {
    "if" | "elseif" | "else" | "endif" | "while" | "endwhile" => Condition
    "function" | "macro" => Definition
    "foreach"
    | "endforeach"
    | "endfunction"
    | "endmacro"
    | "return"
    | "break"
    | "continue"
    | "block"
    | "endblock" => Control
    _ => Call
  }
}

///|
/// The unary and binary operators of a condition.
fn is_condition_operator(word : StringView) -> Bool {
  word
  is ("NOT"
  | "AND"
  | "OR"
  | "COMMAND"
  | "POLICY"
  | "TARGET"
  | "TEST"
  | "DEFINED"
  | "EXISTS"
  | "IS_READABLE"
  | "IS_WRITABLE"
  | "IS_EXECUTABLE"
  | "IS_NEWER_THAN"
  | "IS_DIRECTORY"
  | "IS_SYMLINK"
  | "IS_ABSOLUTE"
  | "PATH_EQUAL"
  | "MATCHES"
  | "LESS"
  | "GREATER"
  | "EQUAL"
  | "LESS_EQUAL"
  | "GREATER_EQUAL"
  | "STRLESS"
  | "STRGREATER"
  | "STREQUAL"
  | "STRLESS_EQUAL"
  | "STRGREATER_EQUAL"
  | "VERSION_LESS"
  | "VERSION_GREATER"
  | "VERSION_EQUAL"
  | "VERSION_LESS_EQUAL"
  | "VERSION_GREATER_EQUAL"
  | "IN_LIST")
}

///|
fn is_constant(word : StringView) -> Bool {
  word.to_lower() is ("on" | "off" | "true" | "false" | "yes" | "no")
}

///|
fn is_name(word : StringView) -> Bool {
  lexmatch word {
    re"^[A-Za-z_][A-Za-z0-9_]*$" => true
    _ => false
  }
}

///|
fn is_number(word : StringView) -> Bool {
  lexmatch word {
    re"^-?[0-9]+(?:\.[0-9]+)*$" => true
    _ => false
  }
}

///|
/// The end of the variable reference `${...}`, `$ENV{...}` or
/// `$CACHE{...}` at `from`, nested references included, or `None` when
/// none starts there or it is not closed on this line.
fn reference_end(line : StringView, from : Int32) -> Int32? {
  let open = lexmatch line[from:] {
    (re"^\$(?:ENV|CACHE)?[{]" as s, after=_) => from + s.length()
    _ => return None
  }
  for i = open; i < line.length(); {
    match line[i] {
      '}' => return if i > open { Some(i + 1) } else { None }
      '$' =>
        match reference_end(line, i) {
          Some(end) => continue end
          None => return None
        }
      'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '/' | '.' | '+' | '-' =>
        continue i + 1
      '\\' if i + 1 < line.length() => continue i + 2
      _ => return None
    }
  }
  None
}

///|
/// The end of the closing `]==]` of a bracket with `equals` signs, from
/// `from`, or `None` when it does not close on this line.
fn bracket_end(line : StringView, from : Int32, equals : Int32) -> Int32? {
  for i in from..<line.length() {
    guard line[i] == ']' else { continue }
    let mut j = i + 1
    while j < line.length() && line[j] == '=' {
      j += 1
    }
    if j - i - 1 == equals && j < line.length() && line[j] == ']' {
      return Some(j + 1)
    }
  }
  None
}

///|
/// The tokens of a quoted argument from `at`, up to and including the
/// closing quote. Returns where the string ends, or `None` when it runs to
/// the end of the line.
fn quoted(line : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32? {
  for at = at, view = line[at:] {
    lexmatch view {
      re"^$" => break None
      (re"^\\.?" as s, after=rest) => {
        // `\` at the end of a line joins it to the next.
        let end = at + s.length()
        sink.push(at, end, escape)
        continue end, rest
      }
      (re"^\$", after=rest) =>
        match reference_end(line, at) {
          Some(end) => {
            sink.push(at, end, variable)
            continue end, line[end:]
          }
          None => {
            sink.push(at, at + 1, string)
            continue at + 1, rest
          }
        }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        break Some(at + 1)
      }
      (re"^[^\\$\"]+" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, string)
        continue end, rest
      }
    }
  }
}

///|
/// The end of the unquoted word at `from`: up to a space, a parenthesis, a
/// quote, a comment, a reference, an escape or a generator expression's
/// `>`.
fn word_end(line : StringView, from : Int32) -> Int32 {
  let mut end = from
  while end < line.length() {
    match line[end] {
      ' ' | '\t' | '(' | ')' | '"' | '\\' | '>' | '#' => break
      '$' if end > from => break
      _ => end += 1
    }
  }
  if end == from {
    from + 1
  } else {
    end
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state.inner {
    Code => 0
    Quoted =>
      match quoted(line, 0, sink) {
        Some(end) => end
        None => return state
      }
    Bracket(equals) =>
      match bracket_end(line, 0, equals) {
        Some(end) => {
          sink.push(0, end, string)
          end
        }
        None => {
          sink.push(0, line.length(), string)
          return state
        }
      }
    Comment(equals) =>
      match bracket_end(line, 0, equals) {
        Some(end) => {
          sink.push(0, end, comment)
          end
        }
        None => {
          sink.push(0, line.length(), comment)
          return state
        }
      }
  }
  let mut depth = state.depth
  let mut condition = state.condition
  // The command named on this line, until its `(` opens.
  let mut pending = Call
  let mut declaring = state.declaring
  let mut genex = state.genex
  fn here(inner : Inner) -> State {
    { depth, condition, declaring, genex, inner, }
  }

  for at = start, view = line[start:] {
    lexmatch view {
      re"^$" => break here(Code)
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#\[=*\[" as s, after=_) => {
        let equals = s.length() - 3
        match bracket_end(line, at + s.length(), equals) {
          Some(end) => {
            sink.push(at, end, comment)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), comment)
            break here(Comment(equals))
          }
        }
      }
      (re"^#", after=_) => {
        sink.push(at, line.length(), comment)
        break here(Code)
      }
      (re"^\(", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if depth == 0 {
          condition = pending is Condition
          declaring = pending is Definition
        }
        depth += 1
        continue at + 1, rest
      }
      (re"^\)", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth = if depth > 0 { depth - 1 } else { 0 }
        if depth == 0 {
          condition = false
          pending = Call
        }
        declaring = false
        continue at + 1, rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        declaring = false
        match quoted(line, at + 1, sink) {
          Some(end) => continue end, line[end:]
          None => break here(Quoted)
        }
      }
      (re"^\[=*\[" as s, after=_) => {
        let equals = s.length() - 2
        declaring = false
        match bracket_end(line, at + s.length(), equals) {
          Some(end) => {
            sink.push(at, end, string)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), string)
            break here(Bracket(equals))
          }
        }
      }
      (re"^\$<[A-Za-z0-9_]*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        genex += 1
        declaring = false
        continue end, rest
      }
      (re"^>", after=rest) => {
        if genex > 0 {
          sink.push(at, at + 1, meta)
          genex -= 1
        }
        continue at + 1, rest
      }
      (re"^\\.?" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, escape)
        continue end, rest
      }
      (re"^\$", after=rest) =>
        match reference_end(line, at) {
          Some(end) => {
            sink.push(at, end, variable)
            declaring = false
            continue end, line[end:]
          }
          None => continue at + 1, rest
        }
      _ => {
        let end = word_end(line, at)
        let word = line[at:end]
        // A word glued to a reference, as in `lib${NAME}.so`, is text.
        let glued = (at > 0 && line[at - 1] == '}') ||
          (end < line.length() && line[end] == '$')
        if depth == 0 {
          if is_name(word) {
            pending = command(word)
            sink.push(at, end, if pending is Call { function } else { keyword })
          }
        } else if glued {
          ()
        } else if declaring && is_name(word) {
          sink.push(at, end, function_declaration)
        } else if is_number(word) {
          sink.push(at, end, number)
        } else if condition && is_condition_operator(word) {
          sink.push(at, end, keyword)
        } else if is_constant(word) {
          sink.push(at, end, constant)
        }
        declaring = false
        continue end, line[end:]
      }
    }
  }
}
