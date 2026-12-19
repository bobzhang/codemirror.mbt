///|
/// ASCII armor (OpenPGP, RFC 4880) as a `Mode[State]`.
///
/// A block opens with `-----BEGIN <label>-----`, has `Name: value` headers
/// up to a blank line, base64 data, and closes with `-----END <label>-----`
/// for the same label. The state is where the line falls in that block and
/// the label to close it with. Text outside a block is invalid, and so is
/// a character in the data that base64 does not use.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("asciiarmor", initial=Outside, tokenize_line~)
}

///|
/// The ASCII armor mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line falls in an armored block.
#derive(Eq, Hash, Debug)
enum State {
  /// Before the first block or after a closed one.
  Outside
  /// After `BEGIN`, in the headers: the block's label.
  Headers(String)
  /// In the base64 data: the block's label.
  Data(String)
}

///|
let boundary : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let header_name : @syntax.Tag = @syntax.Tag::new(Property)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let header_value : @syntax.Tag = @syntax.Tag::new(String)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
fn trimmed_end(line : StringView) -> Int32 {
  let mut end = line.length()
  while end > 0 && line[end - 1] is (' ' | '\t') {
    end -= 1
  }
  end
}

///|
/// The label of a `-----<word> <label>-----` line, or `None`.
fn boundary_label(line : StringView, word : String) -> String? {
  let end = trimmed_end(line)
  let text = line[:end]
  guard text.has_prefix("-----") else { return None }
  let rest = text[5:]
  guard rest.has_prefix(word) && rest.has_suffix("-----") else { return None }
  let start = word.length()
  let stop = rest.length() - 5
  guard stop >= start else { return None }
  Some(rest[start:stop].to_owned())
}

///|
/// The end of a `Name:` header field name at the start of `line`, or `None`.
fn header_colon(line : StringView) -> Int32? {
  let mut i = 0
  while i < line.length() &&
        line[i] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-') {
    i += 1
  }
  if i > 0 && i < line.length() && line[i] == ':' {
    Some(i)
  } else {
    None
  }
}

///|
fn is_blank(line : StringView) -> Bool {
  trimmed_end(line) == 0
}

///|
fn data_line(line : StringView, sink : @syntax.TokenSink) -> Unit {
  for i in 0..<line.length() {
    if !(line[i]
      is ('A'..<='Z' | 'a'..<='z' | '0'..<='9' | '+' | '/' | '=' | ' ' | '\t')) {
      sink.push(i, i + 1, invalid)
    }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Outside => {
      if boundary_label(line, "BEGIN ") is Some(label) {
        sink.push(0, trimmed_end(line), boundary)
        return Headers(label)
      }
      sink.push(0, trimmed_end(line), invalid)
      Outside
    }
    Headers(label) => {
      if is_blank(line) {
        return Data(label)
      }
      if header_colon(line) is Some(colon) {
        sink.push(0, colon, header_name)
        sink.push(colon, colon + 1, punctuation)
        let mut start = colon + 1
        while start < line.length() && line[start] is (' ' | '\t') {
          start += 1
        }
        sink.push(start, trimmed_end(line), header_value)
        return state
      }
      // No blank line after the headers: the data starts here.
      tokenize_line(line, Data(label), sink)
    }
    Data(label) => {
      if boundary_label(line, "END ") is Some(closing) {
        if closing == label {
          sink.push(0, trimmed_end(line), boundary)
          return Outside
        }
        sink.push(0, trimmed_end(line), invalid)
        return state
      }
      data_line(line, sink)
      state
    }
  }
}
