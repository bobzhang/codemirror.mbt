///|
/// Smalltalk as a `Mode[State]`.
///
/// Comments, strings and quoted symbols survive a line end, and so does
/// whether the next name is a receiver or a message sent to the value
/// before it (`x foo` sends `foo`), since a statement may continue on the
/// next line, and whether a list of temporaries is still open.
///
/// Within a line, keyword selector parts such as `at:` and unary messages
/// are functions; a method pattern at column 0 (`at: index put: value`, or
/// a lone unary selector) declares the selector and its arguments, as do
/// temporaries `| a b |` and block arguments `:x`.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "smalltalk",
    initial={ open: Code, receiver: true, temporaries: false, },
    tokenize_line~,
  )
}

///|
/// The Smalltalk mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start.
#derive(Eq, Hash, Debug)
pub enum Open {
  Code
  Comment
  Str
  /// A `#'...'` symbol.
  QuotedSymbol
}

///|
/// The state at a line start.
#derive(Eq, Hash, Debug)
pub struct State {
  open : Open
  /// Whether a name here would be a receiver rather than a message.
  receiver : Bool
  /// Whether a `| a b |` list of temporaries is open.
  temporaries : Bool
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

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
/// Where a line stands as a method pattern at column 0.
priv enum Header {
  /// Not a method pattern.
  NoHeader
  /// `at: index put: value`.
  KeywordHeader
  /// A lone unary selector.
  UnaryHeader
}

///|
fn header(line : StringView) -> Header {
  lexmatch line {
    (re"^[a-zA-Z_][a-zA-Z0-9_]*:[^=]", after=_) => KeywordHeader
    re"^[a-z][a-zA-Z0-9_]*[ \t]*$" => UnaryHeader
    _ => NoHeader
  }
}

///|
/// Write the rest of a `close`-delimited literal and return where it ends,
/// or `None` when it is still open at the line end.
fn delimited(
  view : StringView,
  at : Int32,
  close : UInt16,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Int32? {
  for i = 0; i < view.length(); {
    if view[i] == close {
      // A doubled quote stands for itself.
      if close == '\'' && i + 1 < view.length() && view[i + 1] == '\'' {
        continue i + 2
      }
      sink.push(at, at + i + 1, tag)
      return Some(at + i + 1)
    }
    continue i + 1
  } nobreak {
    sink.push(at, at + view.length(), tag)
    None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let header = if state.open is Code { header(line) } else { NoHeader }
  let mut receiver = state.receiver
  // Inside `| a b |`.
  let mut temporaries = state.temporaries
  // After `:` that starts a block argument.
  let mut block_argument = false
  for at = 0, view = line, open = state.open {
    match open {
      Comment | Str | QuotedSymbol => {
        let (close, tag) : (UInt16, @syntax.Tag) = if open is Comment {
          ('"', comment)
        } else {
          ('\'', string)
        }
        match delimited(view, at, close, tag, sink) {
          Some(end) => continue end, line[end:], Code
          None => break { open, receiver, temporaries, }
        }
      }
      Code =>
        lexmatch view {
          // The body follows a method pattern.
          re"^$" =>
            break {
              open,
              receiver: receiver || !(header is NoHeader),
              temporaries,
            }
          (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest, open
          (re"^\"", after=rest) => {
            sink.push(at, at + 1, comment)
            continue at + 1, rest, Comment
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            receiver = false
            continue at + 1, rest, Str
          }
          (re"^#'", after=rest) => {
            sink.push(at, at + 2, string)
            receiver = false
            continue at + 2, rest, QuotedSymbol
          }
          (
            re"^#(?:[a-zA-Z_][a-zA-Z0-9_:]*|[\-+*/\\~<>=@%|&?!,]+)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, string)
            receiver = false
            continue end, rest, open
          }
          (re"^#", after=rest) => {
            sink.push(at, at + 1, meta)
            continue at + 1, rest, open
          }
          (re"^\$.", after=rest) => {
            let end = line.length() - rest.length()
            sink.push(at, end, string)
            receiver = false
            continue end, rest, open
          }
          (
            re"^[0-9]+(?:r[0-9A-Z]+)?(?:\.[0-9]+)?(?:[edq]-?[0-9]+)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            receiver = false
            continue end, rest, open
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_]*:[^=]", after=_) => {
            let end = at + view.find(":").unwrap()
            let tag = if header is KeywordHeader {
              function.add(Declaration)
            } else {
              function
            }
            sink.push(at, end, tag)
            sink.push(end, end + 1, punctuation)
            receiver = true
            continue end + 1, line[end + 1:], open
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_]*:$", after=_) => {
            let end = line.length() - 1
            sink.push(at, end, function)
            sink.push(end, end + 1, punctuation)
            receiver = true
            continue end + 1, line[end + 1:], open
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            let tag = match s {
              _ if temporaries || block_argument => variable.add(Declaration)
              _ if header is KeywordHeader => variable.add(Declaration)
              _ if header is UnaryHeader => function.add(Declaration)
              "true" | "false" | "nil" => keyword
              "self" | "super" | "thisContext" => variable.add(Builtin)
              _ if !receiver => function
              _ if s[0] is ('A'..<='Z') => type_
              _ => variable
            }
            sink.push(at, end, tag)
            block_argument = false
            receiver = temporaries
            continue end, rest, open
          }
          (re"^:=", after=rest) => {
            sink.push(at, at + 2, operator)
            receiver = true
            continue at + 2, rest, open
          }
          (re"^:", after=rest) => {
            sink.push(at, at + 1, operator)
            block_argument = true
            continue at + 1, rest, open
          }
          (re"^\|", after=rest) => {
            sink.push(at, at + 1, operator)
            // `| a b |` declares temporaries; elsewhere `|` is an operator.
            if receiver || temporaries {
              temporaries = !temporaries
            }
            receiver = true
            continue at + 1, rest, open
          }
          (re"^[\[({]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            receiver = true
            continue at + 1, rest, open
          }
          (re"^[\])}]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            receiver = false
            continue at + 1, rest, open
          }
          (re"^\.", after=rest) => {
            sink.push(at, at + 1, punctuation)
            receiver = true
            continue at + 1, rest, open
          }
          (re"^;", after=rest) => {
            sink.push(at, at + 1, punctuation)
            receiver = false
            continue at + 1, rest, open
          }
          (re"^\^", after=rest) => {
            sink.push(at, at + 1, operator)
            receiver = true
            continue at + 1, rest, open
          }
          (re"^[\-+*/\\~<>=@%|&?!,]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            receiver = true
            continue end, rest, open
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest, open
        }
    }
  }
}
