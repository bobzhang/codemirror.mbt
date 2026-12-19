///|
/// An HTTP/1.x message as a `Mode[State]`: a request or status line, header
/// fields, a blank line, then the body. The state is which of the three the
/// next line belongs to.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("http", initial=Start, tokenize_line~)
}

///|
/// The HTTP mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next line starts.
#derive(Eq, Hash, Debug)
enum State {
  /// Before the request or status line. Blank lines before it are skipped.
  Start
  /// Among the header fields.
  Headers
  /// In the body, after the blank line that ends the headers.
  Body
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// The request line `METHOD target HTTP/1.1` or the status line
/// `HTTP/1.1 200 OK`. A line that is neither is left plain.
fn start_line(line : StringView, sink : @syntax.TokenSink) -> Unit {
  lexmatch line {
    (re"^HTTP/[0-9](?:\.[0-9])?" as version, after=_) => {
      sink.push(0, version.length(), keyword)
      let code = spaces_end(line, version.length())
      let mut end = code
      while end < line.length() && line[end] is ('0'..<='9') {
        end += 1
      }
      // The reason phrase after the code is free text.
      sink.push(code, end, number)
    }
    (re"^[!#$%&'*+.^_`|~0-9A-Za-z\-]+" as verb, after=rest) => {
      guard rest is [' ' | '\t', ..] else { return }
      sink.push(0, verb.length(), keyword)
      let target = spaces_end(line, verb.length())
      let mut at = target
      while at < line.length() && !(line[at] is (' ' | '\t')) {
        at += 1
      }
      sink.push(target, at, link)
      let version = spaces_end(line, at)
      lexmatch line[version:] {
        (re"^HTTP/[0-9](?:\.[0-9])?" as v, after=rest) =>
          if is_blank(rest) {
            sink.push(version, version + v.length(), keyword)
          } else {
            sink.push(version, line.length(), invalid)
          }
        // HTTP/0.9 has no version.
        re"^$" => ()
        _ => sink.push(version, line.length(), invalid)
      }
    }
    _ => ()
  }
}

///|
fn spaces_end(line : StringView, from : Int32) -> Int32 {
  let mut at = from
  while at < line.length() && line[at] is (' ' | '\t') {
    at += 1
  }
  at
}

///|
fn is_blank(line : StringView) -> Bool {
  spaces_end(line, 0) == line.length()
}

///|
/// A header field `Name: value`, a continuation of the previous value, or
/// a malformed line.
fn header(line : StringView, sink : @syntax.TokenSink) -> Unit {
  if line[0] is (' ' | '\t') {
    // An obsolete line folding: the value goes on.
    sink.push(spaces_end(line, 0), line.length(), string)
    return
  }
  lexmatch line {
    (re"^[!#$%&'*+.^_`|~0-9A-Za-z\-]+" as name, after=rest) => {
      guard rest is [':', ..] else {
        sink.push(0, line.length(), invalid)
        return
      }
      let colon = name.length()
      sink.push(0, colon, property)
      sink.push(colon, colon + 1, punctuation)
      let mut at = colon + 1
      while at < line.length() && line[at] is (' ' | '\t') {
        at += 1
      }
      sink.push(at, line.length(), string)
    }
    _ => sink.push(0, line.length(), invalid)
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Body => Body
    // A blank line ends the headers. Spaces alone count as blank.
    _ if is_blank(line) => if state is Start { Start } else { Body }
    Start => {
      start_line(line, sink)
      Headers
    }
    Headers => {
      header(line, sink)
      Headers
    }
  }
}
