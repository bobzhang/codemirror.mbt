///|
/// Dockerfiles as a `Mode[State]`.
///
/// A line starts with an instruction keyword, case-insensitive, or is a
/// comment. Its arguments are highlighted for what every instruction
/// shares: quoted strings, `$VAR` and `${VAR}` references, `--flag=` options,
/// the JSON form `["a", "b"]`, the names that `ARG`, `ENV` and `LABEL`
/// assign, and the stage name after `FROM ... AS`. A backslash at the end of
/// a line continues the instruction, so the state is which instruction, if
/// any, the line being started continues. Shell commands after `RUN` are not
/// highlighted as shell.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("dockerfile", initial=Start, tokenize_line~)
}

///|
/// The Dockerfile mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Whether the line being started continues an instruction, of which
/// kind, and whether in the JSON form.
#derive(Eq, Hash, Debug)
enum State {
  Start
  Continued(Kind, json~ : Bool)
}

///|
/// What an instruction's arguments hold, as far as highlighting cares.
#derive(Eq, Hash, Debug)
priv enum Kind {
  Plain
  /// `ARG` and `ENV`: `NAME=value` declares `NAME`.
  Declare
  /// `LABEL`: `key=value` pairs.
  Label
  /// `FROM image AS stage`.
  From
  /// `RUN`, `CMD`, `ENTRYPOINT` and `SHELL`, whose JSON (exec) form runs
  /// without a shell: variables in it are not expanded.
  Exec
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
let declaration : @syntax.Tag = variable.add(Declaration)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && is_space(line[i]) {
    i += 1
  }
  i
}

///|
fn is_name(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '.' | '-')
}

///|
/// The kind of an instruction keyword, or `None` for another word.
fn instruction(word : StringView) -> Kind? {
  match word.to_lower() {
    "arg" | "env" => Some(Declare)
    "label" => Some(Label)
    "from" => Some(From)
    "cmd" | "entrypoint" | "run" | "shell" => Some(Exec)
    "add"
    | "copy"
    | "expose"
    | "healthcheck"
    | "maintainer"
    | "onbuild"
    | "stopsignal"
    | "user"
    | "volume"
    | "workdir" => Some(Plain)
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = skip_spaces(line, 0)
  if start < line.length() && line[start] == '#' {
    // Comment lines are dropped even inside a continued instruction.
    sink.push(start, line.length(), comment)
    return state
  }
  match state {
    Continued(kind, json~) => args(line, start, kind, false, json, sink)
    Start => {
      let mut i = start
      // `ONBUILD` takes another instruction after it.
      while true {
        let mut end = i
        while end < line.length() && line[end] is ('a'..<='z' | 'A'..<='Z') {
          end += 1
        }
        guard end > i && instruction(line[i:end]) is Some(kind) else {
          return args(line, i, Plain, false, false, sink)
        }
        sink.push(i, end, keyword)
        if line[i:end].to_lower() == "onbuild" {
          i = skip_spaces(line, end)
          continue
        }
        return args(line, end, kind, true, false, sink)
      }
      Start
    }
  }
}

///|
/// Highlight arguments from `from`. `first` is whether no argument of the
/// instruction has been seen yet, and `json` whether an earlier line opened
/// the JSON form. Returns `Continued` when the line ends in a backslash.
fn args(
  line : StringView,
  from : Int32,
  kind : Kind,
  first : Bool,
  json : Bool,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let json = json ||
    (
      first &&
      skip_spaces(line, from) < n &&
      line[skip_spaces(line, from)] == '['
    )
  let mut i = from
  let mut word_start = true
  let mut first_word = first
  // After `AS` in `FROM`: the next word names the stage.
  let mut stage = false
  while i < n {
    let c = line[i]
    if is_space(c) {
      i += 1
      word_start = true
      continue
    }
    if c == '\\' && skip_spaces(line, i + 1) == n {
      sink.push(i, i + 1, escape)
      return Continued(kind, json~)
    }
    let at_word = word_start
    word_start = false
    match c {
      '"' | '\'' => {
        i = quoted(line, i, !(json && kind is Exec), sink)
        continue
      }
      '$' => {
        i = reference(line, i, sink)
        continue
      }
      '[' | ']' | ',' if json => {
        sink.push(i, i + 1, punctuation)
        i += 1
        continue
      }
      _ => ()
    }
    guard at_word else {
      i += 1
      continue
    }
    let was_first = first_word
    first_word = false
    // `--flag` or `--flag=value`.
    if c == '-' && i + 1 < n && line[i + 1] == '-' {
      let mut end = i + 2
      while end < n && is_name(line[end]) {
        end += 1
      }
      sink.push(i, end, attribute)
      if end < n && line[end] == '=' {
        sink.push(end, end + 1, operator)
        end += 1
      }
      i = end
      continue
    }
    let mut end = i
    while end < n && is_name(line[end]) {
      end += 1
    }
    let ends_word = end == n || is_space(line[end])
    if stage && end > i {
      sink.push(i, end, declaration)
      stage = false
      i = end
      continue
    }
    match kind {
      Declare | Label if end > i && end < n && line[end] == '=' => {
        sink.push(i, end, if kind is Label { property } else { declaration })
        sink.push(end, end + 1, operator)
        i = end + 1
        continue
      }
      // `ENV NAME value` and `ARG NAME`, the forms without `=`.
      Declare if was_first && end > i && ends_word => {
        sink.push(i, end, declaration)
        i = end
        continue
      }
      From if end == i + 2 && ends_word && line[i:end].to_lower() == "as" => {
        sink.push(i, end, keyword)
        stage = true
        i = end
        continue
      }
      _ => ()
    }
    // A port or a count: digits, then optionally `/tcp` and the like.
    let mut digits = i
    while digits < n && line[digits] is ('0'..<='9') {
      digits += 1
    }
    if digits > i &&
      (digits == n || is_space(line[digits]) || line[digits] == '/') {
      sink.push(i, digits, number)
      i = digits
      continue
    }
    i += 1
  }
  Start
}

///|
/// A quoted string from `start`, which holds the quote. Double-quoted
/// strings honor backslashes, and expand variables when `expand`. Returns where it ends.
fn quoted(
  line : StringView,
  start : Int32,
  expand : Bool,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let quote = line[start]
  let mut i = start + 1
  let mut run = start
  while i < n {
    let c = line[i]
    if c == quote {
      sink.push(run, i + 1, string)
      return i + 1
    }
    if quote == '"' && c == '$' && expand {
      sink.push(run, i, string)
      i = reference(line, i, sink)
      run = i
      continue
    }
    if quote == '"' && c == '\\' && i + 1 < n {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
      continue
    }
    i += 1
  }
  // Unterminated: a final backslash still continues the line, unless an
  // escape or a reference already took it.
  if run < n && line[n - 1] == '\\' {
    sink.push(run, n - 1, string)
    return n - 1
  }
  sink.push(run, n, string)
  n
}

///|
/// `$NAME` or `${NAME...}` from `start`, which holds the `$`. A `$` that
/// names nothing is left plain. Returns where it ends.
fn reference(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  if start + 1 < n && line[start + 1] == '{' {
    let mut end = start + 2
    while end < n && line[end] != '}' {
      end += 1
    }
    let end = if end < n { end + 1 } else { end }
    sink.push(start, end, variable)
    return end
  }
  let mut end = start + 1
  while end < n && line[end] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') {
    end += 1
  }
  if end > start + 1 {
    sink.push(start, end, variable)
  }
  end
}
