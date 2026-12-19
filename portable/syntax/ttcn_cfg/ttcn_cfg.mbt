///|
/// TITAN's TTCN-3 runtime configuration files as a `Mode[State]`.
///
/// A `[SECTION]` header is a heading in punctuation brackets. A name before
/// `:=` or `=` is a property, except the option names the runtime defines,
/// which are keywords, as are the external-command names; the logging mask
/// values (`TTCN_ERROR`, `LOG_ALL`) are built-in constants. Comments are
/// `#`, `//` and `/* */`; block comments and strings may span lines.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("ttcn-cfg", initial=Code, tokenize_line~)
}

///|
/// The TTCN-3 configuration mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  BlockComment
  /// Inside a string opened by this quote.
  Quoted(Char)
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
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("Yes"
  | "No"
  | "LogFile"
  | "FileMask"
  | "ConsoleMask"
  | "AppendFile"
  | "TimeStampFormat"
  | "LogEventTypes"
  | "SourceInfoFormat"
  | "LogEntityName"
  | "LogSourceInfo"
  | "DiskFullAction"
  | "LogFileNumber"
  | "LogFileSize"
  | "MatchingHints"
  | "Detailed"
  | "Compact"
  | "SubCategories"
  | "Stack"
  | "Single"
  | "None"
  | "Seconds"
  | "DateTime"
  | "Time"
  | "Stop"
  | "Error"
  | "Retry"
  | "Delete"
  | "TCPPort"
  | "KillTimer"
  | "NumHCs"
  | "UnixSocketsEnabled"
  | "LocalAddress"
  | "BeginControlPart"
  | "EndControlPart"
  | "BeginTestCase"
  | "EndTestCase")
}

///|
/// The logging event classes; a mask value is one of these, maybe with a
/// `TTCN_` prefix or a `_SUBCATEGORY` suffix.
let mask_classes : ReadOnlyArray[String] = [
  "EXECUTOR", "ERROR", "WARNING", "PORTEVENT", "TIMEROP", "VERDICTOP", "DEFAULTOP",
  "TESTCASE", "ACTION", "USER", "FUNCTION", "STATISTICS", "PARALLEL", "MATCHING",
  "DEBUG",
]

///|
fn is_mask(word : StringView) -> Bool {
  if word is ("LOG_ALL" | "LOG_NOTHING") {
    return true
  }
  let word = if word.has_prefix("TTCN_") { word[5:] } else { word }
  for class in mask_classes {
    if word == class[:] ||
      (
        word.has_prefix(class[:]) &&
        word.length() > class.length() + 1 &&
        word[class.length()] == '_'
      ) {
      return true
    }
  }
  false
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$')
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The rest of a string from `start`, after its opening quote.
fn quoted(
  line : StringView,
  start : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> Int32? {
  let n = line.length()
  let q = quote.to_int().to_uint16()
  let mut i = start
  let mut run = start
  while i < n {
    let c = line[i]
    if c == '\\' && i + 1 < n {
      sink.push(run, i, string)
      sink.push(i, i + 2, escape)
      i += 2
      run = i
    } else if c == q {
      let end = if i + 1 < n &&
        line[i + 1] is ('B' | 'H' | 'O' | 'b' | 'h' | 'o') {
        i + 2
      } else {
        i + 1
      }
      sink.push(run, end, string)
      return Some(end)
    } else {
      i += 1
    }
  }
  sink.push(run, n, string)
  None
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = 0
  match state {
    Code => ()
    BlockComment =>
      match line.find("*/") {
        Some(end) => {
          sink.push(0, end + 2, comment)
          i = end + 2
        }
        None => {
          sink.push(0, n, comment)
          return state
        }
      }
    Quoted(q) =>
      match quoted(line, 0, q, sink) {
        Some(end) => i = end
        None => return state
      }
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '#' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match line[i + 2:].find("*/") {
          Some(end) => {
            sink.push(i, i + end + 4, comment)
            i += end + 4
          }
          None => {
            sink.push(i, n, comment)
            return BlockComment
          }
        }
      '[' if skip_spaces(line, 0) == i => {
        // A section header: `[LOGGING]`.
        let close = match line[i:].find("]") {
          Some(j) => i + j
          None => n
        }
        sink.push(i, i + 1, punctuation)
        sink.push(i + 1, close, heading)
        if close < n {
          sink.push(close, close + 1, punctuation)
          i = close + 1
        } else {
          i = n
        }
      }
      '"' | '\'' => {
        let q = c.to_int().unsafe_to_char()
        sink.push(i, i + 1, string)
        match quoted(line, i + 1, q, sink) {
          Some(end) => i = end
          None => return Quoted(q)
        }
      }
      '0'..<='9' => {
        let end = lexmatch line[i:] {
          (re"^[0-9]+(\.[0-9]+)?([eE][+\-]?[0-9]+)?" as s, after=_) =>
            s.length()
          _ => 1
        }
        sink.push(i, i + end, number)
        i += end
      }
      'a'..<='z' | 'A'..<='Z' | '_' => {
        let mut end = i + 1
        while end < n && is_word(line[end]) {
          end += 1
        }
        let word = line[i:end]
        let after = skip_spaces(line, end)
        let assigned = after < n &&
          (line[after] == '=' || line[after:] is [':', '=', ..])
        let tag = if is_keyword(word) {
          keyword
        } else if is_mask(word) {
          constant
        } else if assigned {
          property
        } else {
          variable
        }
        sink.push(i, end, tag)
        i = end
      }
      ':' if i + 1 < n && line[i + 1] == '=' => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '&' if i + 1 < n && line[i + 1] == '=' => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '=' | '|' | '*' | '+' | '-' | '/' | '!' | '&' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      '.' | ',' | ';' | ':' | '{' | '}' | '(' | ')' | '[' | ']' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
  Code
}
