///|
/// Mailbox files (mbox, RFC 4155) and single messages (RFC 5322) as a
/// `Mode[State]`.
///
/// A `From ` line separates messages. Header fields follow it up to a
/// blank line; a line that starts with a space or a tab folds the field
/// above it, and the state remembers which field that was so the fold is
/// styled like it. The body runs to the next `From ` line. At the start of
/// a document a standard field name also starts the headers, so a single
/// message without an envelope line highlights too.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("mbox", initial=Start, tokenize_line~)
}

///|
/// The mbox mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line falls in a message.
#derive(Eq, Hash, Debug)
enum State {
  /// The start of the document: a standard field begins the headers.
  Start
  /// In the headers, after a field of this kind.
  Headers(Field)
  /// In a message body.
  Body
}

///|
/// How a header field's value is styled.
#derive(Eq, Hash, Debug)
priv enum Field {
  /// A field of addresses, such as `From` or `To`.
  Address
  /// `Subject`.
  Subject
  /// Any other field.
  Other
}

///|
let envelope : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let field_name : @syntax.Tag = @syntax.Tag::new(Property)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let value : @syntax.Tag = @syntax.Tag::new(String)

///|
let address : @syntax.Tag = @syntax.Tag::new(Link)

///|
let subject : @syntax.Tag = @syntax.Tag::new(Heading)

///|
/// The kind of a standard RFC 5322 field, or `None` for any other name.
fn standard_field(name : StringView) -> Field? {
  match name {
    "From"
    | "Sender"
    | "Reply-To"
    | "To"
    | "Cc"
    | "Bcc"
    | "Message-ID"
    | "In-Reply-To"
    | "References"
    | "Resent-From"
    | "Resent-Sender"
    | "Resent-To"
    | "Resent-Cc"
    | "Resent-Bcc"
    | "Resent-Message-ID"
    | "Return-Path"
    | "Received" => Some(Address)
    "Subject" => Some(Subject)
    "Date" | "Comments" | "Keywords" | "Resent-Date" => Some(Other)
    _ => None
  }
}

///|
fn trimmed_end(line : StringView) -> Int32 {
  let mut end = line.length()
  while end > 0 && line[end - 1] is (' ' | '\t') {
    end -= 1
  }
  end
}

///|
/// The position of the `:` that ends a field name at the start of `line`.
fn field_colon(line : StringView) -> Int32? {
  let mut i = 0
  while i < line.length() && line[i] is ('!'..<='9' | ';'..<='~') {
    i += 1
  }
  if i > 0 && i < line.length() && line[i] == ':' {
    Some(i)
  } else {
    None
  }
}

///|
/// Style a field value over `from..line.length()`.
fn field_value(
  line : StringView,
  from : Int32,
  field : Field,
  sink : @syntax.TokenSink,
) -> Unit {
  let mut start = from
  while start < line.length() && line[start] is (' ' | '\t') {
    start += 1
  }
  let end = trimmed_end(line)
  match field {
    Subject => sink.push(start, end, subject)
    Other => sink.push(start, end, value)
    Address => {
      // `<addr>` and bare addresses are links; display names are strings.
      let mut i = start
      while i < end {
        match line[i] {
          ' ' | '\t' => i += 1
          ',' => {
            sink.push(i, i + 1, punctuation)
            i += 1
          }
          '<' if line[i:end].find(">") is Some(close) => {
            sink.push(i, i + close + 1, address)
            i += close + 1
          }
          _ => {
            let mut j = i + 1
            while j < end && !(line[j] is (',' | '<')) {
              j += 1
            }
            let mut k = j
            while k > i && line[k - 1] is (' ' | '\t') {
              k -= 1
            }
            let tag = if line[i:k].contains("@") { address } else { value }
            sink.push(i, k, tag)
            i = j
          }
        }
      }
    }
  }
}

///|
/// An envelope `From address date` line.
fn envelope_line(line : StringView, sink : @syntax.TokenSink) -> Unit {
  sink.push(0, 4, envelope)
  let mut start = 5
  while start < line.length() && line[start] == ' ' {
    start += 1
  }
  let mut end = start
  while end < line.length() && line[end] != ' ' {
    end += 1
  }
  sink.push(start, end, address)
  let mut rest = end
  while rest < line.length() && line[rest] == ' ' {
    rest += 1
  }
  sink.push(rest, trimmed_end(line), envelope)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  if line.has_prefix("From ") {
    envelope_line(line, sink)
    return Headers(Other)
  }
  if trimmed_end(line) == 0 {
    return if state is Start { Start } else { Body }
  }
  match state {
    Body => Body
    Headers(field) if line[0] is (' ' | '\t') => {
      field_value(line, 0, field, sink)
      state
    }
    _ => {
      guard field_colon(line) is Some(colon) else { return Body }
      let field = match standard_field(line[:colon]) {
        Some(field) => field
        None if state is Headers(_) => Other
        None => return Body
      }
      sink.push(0, colon, field_name)
      sink.push(colon, colon + 1, punctuation)
      field_value(line, colon + 1, field, sink)
      Headers(field)
    }
  }
}
