///|
let rfc2822 : Array[String] = [
  "From", "Sender", "Reply-To", "To", "Cc", "Bcc", "Message-ID", "In-Reply-To", "References",
  "Resent-From", "Resent-Sender", "Resent-To", "Resent-Cc", "Resent-Bcc", "Resent-Message-ID",
  "Return-Path", "Received",
]

///|
let rfc2822_no_email : Array[String] = [
  "Date", "Subject", "Comments", "Keywords", "Resent-Date",
]

///|
priv enum Phase {
  Body
  Separator
  AddressHeader
  PlainHeader
  Subject
}

///|
let standard_fields : Map[String, Phase] = {
  let fields = Map([])
  for name in rfc2822 {
    fields[name] = AddressHeader
  }
  for name in rfc2822_no_email {
    fields[name] = if name == "Subject" { Subject } else { PlainHeader }
  }
  fields
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start outside a message's header block.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Body, }
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | '\u{2028}' | '\u{2029}'))
}

///|
/// The separator recognizes a space-delimited word containing a nonterminal @
/// after its first code unit. The lookahead can cross a line separator inside a
/// candidate word, while the prefix matched by the regex dot cannot.
fn separator_token(
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let mut word = start
  while word < line.length() {
    let mut end = word
    let mut address = false
    let mut can_skip = true
    while end < line.length() && line[end] != ' ' {
      if line[end] == '@' &&
        end > word &&
        end + 1 < line.length() &&
        line[end + 1] != ' ' {
        address = true
      }
      if !dot(line[end]) {
        can_skip = false
      }
      end += 1
    }
    if address {
      if word == start {
        return (pos + (end - start), Some("link"))
      }
      return (pos + (word - start), Some("atom"))
    }
    if !can_skip || end == line.length() {
      break
    }
    word = end + 1
  }
  (line.length(), Some("atom"))
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let start = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  if sol {
    if self.phase is (AddressHeader | PlainHeader | Subject) &&
      line.get(start) is Some(' ' | '\t') {
      return (pos + 1, None)
    }
    if line.get(start) == Some('F') && line[start:].has_prefix("From ") {
      self.phase = Separator
      return (pos + 5, Some("atom"))
    }
    // Outside headers upstream checks only the known field names. Bound that
    // probe by the longest standard name so a body line is cheap to reject.
    let limit = if self.phase is Body {
      (start + "Resent-Message-ID".length() + 1).min(line.length())
    } else {
      line.length()
    }
    // A hidden line start can be the second code unit of a scalar. Scan
    // raw units here, and only slice a standard name starting at an ASCII letter.
    let colon = for i in start..<limit {
      if line[i] == ':' {
        break Some(i)
      }
    } nobreak {
      None
    }
    if colon is Some(i) && i > start {
      let size = i - start
      if size <= "Resent-Message-ID".length() &&
        line[start] is ('A'..<='Z') &&
        line.get(i + 1) == Some(' ') &&
        standard_fields.get(line[start:i].to_owned()) is Some(field) {
        self.phase = field
        return (pos + size + 2, Some("atom"))
      }
      if !(self.phase is Body) {
        self.phase = AddressHeader
        return (pos + size + 1, Some("atom"))
      }
    }
    self.phase = Body
    return (line.length(), None)
  }
  match self.phase {
    Body => (line.length(), None)
    Separator => separator_token(line, pos, start)
    Subject => (line.length(), Some("header"))
    PlainHeader => (line.length(), Some("string"))
    AddressHeader => {
      let open = @lexer.take_while(line, start, c => c != '<' && dot(c))
      if line.get(open) == Some('<') {
        let close = @lexer.take_while(line, open + 1, c => c != '>' && dot(c))
        if line.get(close) == Some('>') {
          if open == start {
            return (pos + close - start + 1, Some("string link"))
          }
          return (pos + (open - start), Some("string"))
        }
      }
      (line.length(), Some("string"))
    }
  }
}

///|
/// Highlight a message line, carrying the active header across folded lines.
/// Offsets count UTF-16 code units.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    self.phase = Body
  }
  @tokenizer.spans(line, pos => self.read_token(line, pos, pos == 0)).collect()
}

///|
/// Tokenize messages separated by mbox envelope lines.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
pub fn hint_words() -> Array[String] {
  rfc2822 + rfc2822_no_email
}
