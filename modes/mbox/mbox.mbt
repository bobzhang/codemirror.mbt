// mbox mode (port of mode/mbox/mbox.js).

///|
using @js {type RegExp}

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
let whitespace : RegExp = RegExp::new("^[ \\t]")

///|
let separator : RegExp = RegExp::new("^From ")

///|
let rfc2822_header : RegExp = RegExp::new("^(" + rfc2822.join("|") + "): ")

///|
let rfc2822_header_no_email : RegExp = RegExp::new(
  "^(" + rfc2822_no_email.join("|") + "): ",
)

///|
let header_re : RegExp = RegExp::new("^[^:]+:")

///|
let email : RegExp = RegExp::new("^[^ ]+@[^ ]+")

///|
let until_email : RegExp = RegExp::new("^.*?(?=[^ ]+?@[^ ]+)")

///|
let bracketed_email : RegExp = RegExp::new("^<.*?>")

///|
let until_bracketed_email : RegExp = RegExp::new("^.*?(?=<.*>)")

///|
priv struct MboxState {
  mut in_separator : Bool
  mut in_header : Bool
  mut email_permitted : Bool
  mut header : String?
  mut in_headers : Bool
}

///|
impl @mode.ModeState for MboxState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MboxState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    // From last line
    state.in_separator = false
    if state.in_header && stream.matches(whitespace) {
      // Header folding
      return None
    } else {
      state.in_header = false
      state.header = None
    }
    if stream.matches(separator) {
      state.in_headers = true
      state.in_separator = true
      return Some("atom")
    }
    let (m, email_permitted) = match stream.match_re(rfc2822_header_no_email) {
      Some(m) => (Some(m), false)
      None => (stream.match_re(rfc2822_header), true)
    }
    match m {
      Some(m) => {
        state.in_headers = true
        state.in_header = true
        state.email_permitted = email_permitted
        state.header = m.group(1)
        return Some("atom")
      }
      None => ()
    }
    // Use vim's heuristics: recognize custom headers only if the line is in a
    // block of legitimate headers.
    if state.in_headers && stream.matches(header_re) {
      state.in_header = true
      state.email_permitted = true
      state.header = None
      return Some("atom")
    }
    state.in_headers = false
    stream.skip_to_end()
    return None
  }
  if state.in_separator {
    if stream.matches(email) {
      return Some("link")
    }
    if stream.matches(until_email) {
      return Some("atom")
    }
    stream.skip_to_end()
    return Some("atom")
  }
  if state.in_header {
    let style = if state.header == Some("Subject") {
      "header"
    } else {
      "string"
    }
    if state.email_permitted {
      if stream.matches(bracketed_email) {
        return Some(style + " link")
      }
      if stream.matches(until_bracketed_email) {
        return Some(style)
      }
    }
    stream.skip_to_end()
    return Some(style)
  }
  stream.skip_to_end()
  None
}

///|
impl @mode.ModeState for MboxState with fn blank_line(self) {
  self.in_headers = false
  self.in_separator = false
  self.in_header = false
  None
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in rfc2822 {
    hint.push(@js.JsVal::from_string(w))
  }
  for w in rfc2822_no_email {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "mbox", hint)
  @mode.define_mode("mbox", (_, _) => {
    @mode.Mode::new("mbox", _ => {
      let st : MboxState = {
        in_separator: false,
        in_header: false,
        email_permitted: false,
        header: None,
        in_headers: false,
      }
      st
    })
  })
  @mode.define_mime("application/mbox", @mode.ModeSpec::new("mbox"))
}

///|
fn init {
  register()
}
