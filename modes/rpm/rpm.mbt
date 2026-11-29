///|
pub(all) enum Format {
  Spec
  Changes
}

///|
pub struct State {
  priv format : Format
  priv mut control_flow : Bool
  priv mut macro_parameters : Bool
}

///|
/// Start highlighting an RPM spec file or a package change log.
pub fn State::new(format~ : Format = Spec) -> State {
  { format, control_flow: false, macro_parameters: false, }
}

///|
let header : @string.Regex = re"^(-+$|(Mon|Tue|Wed|Thu|Fri|Sat|Sun) (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)  ?[0-9]{1,2} [0-9]{2}:[0-9]{2}(:[0-9]{2})? [A-Z]{3,4} [0-9]{4} - )"

///|
let preamble : @string.Regex = re"^[a-zA-Z0-9()]+:"

///|
let section : @string.Regex = re"^%(debug_package|package|description|prep|build|install|files|clean|changelog|preinstall|preun|postinstall|postun|pretrans|posttrans|pre|post|triggerin|triggerun|verifyscript|check|triggerpostun|triggerprein|trigger)"

///|
let architecture : @string.Regex = re"^(i386|i586|i686|x86_64|ppc64le|ppc64|ppc|ia64|s390x|s390|sparc64|sparcv9|sparc|noarch|alphaev6|alpha|hppa|mipsel)"

///|
let variable : @string.Regex = re"^\$([A-Za-z0-9_]+|[{][A-Za-z0-9_]+[}])"

///|
let simple_control : @string.Regex = re"^%(else|endif)"

///|
let complex_control : @string.Regex = re"^%(ifnarch|ifarch|if)"

///|
let operator : @string.Regex = re"^(!|\?|<=|<|>=|>|==|&&|\|\|)"

///|
let macro_name : @string.Regex = re"^%[A-Za-z0-9_]+"

///|
let conditional_macro : @string.Regex = re"^%[{]\??[A-Za-z0-9_ :!\-]+[}]"

///|
fn match_length(pattern : @string.Regex, input : StringView) -> Int32 {
  match pattern.execute(input) {
    Some(m) => m.content().length()
    None => 0
  }
}

///|
/// StringStream.match runs a regexp on string.slice(pos).
fn suffix(line : String, pos : Int32) -> StringView {
  let start = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  line.unsafe_view(start~, end=line.length())
}

///|
fn advance(line : String, pos : Int32, width : (UInt16) -> Int32) -> Int32 {
  if line.get(pos) is Some(c) {
    pos + width(c)
  } else if pos < 0 {
    pos + 1
  } else {
    pos
  }
}

///|
fn email_domain(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('.' | '-')
}

///|
fn email_local(c : UInt16) -> Bool {
  email_domain(c) || c == '+'
}

///|
priv struct EmailScan {
  // The standalone cursor only visits one immutable line.
  immutable_line : Bool
  mut from : Int32
  mut until : Int32
  mut previous : String
}

///|
fn EmailScan::new(immutable_line~ : Bool) -> EmailScan {
  { immutable_line, from: 0, until: 0, previous: "", }
}

///|
fn EmailScan::failed(self : EmailScan, line : String, start : Int32) -> Bool {
  if start < self.from || start >= self.until {
    return false
  }
  if self.immutable_line {
    return true
  }
  let end = self.until
  if end > line.length() {
    return false
  }
  let delimiter = line.get(end)
  if delimiter is Some(c) &&
    (
      email_local(c) ||
      (c == '@' && line.get(end + 1) is Some(d) && email_domain(d))
    ) {
    return false
  }
  // Multiplexing can supply a different prefix at every callback. Validate
  // just the failed local part and its terminating delimiter in the new text.
  let now = line.unsafe_view(start~, end~).to_owned()
  let old = self.previous
    .unsafe_view(start=start - self.from, end=end - self.from)
    .to_owned()
  now == old
}

///|
fn EmailScan::length_at(
  self : EmailScan,
  line : String,
  start : Int32,
) -> Int32 {
  if self.failed(line, start) {
    return 0
  }
  let at = @lexer.take_while(line, start, email_local)
  if at > start &&
    line.get(at) == Some('@') &&
    line.get(at + 1) is Some(c) &&
    email_domain(c) {
    self.until = 0
    self.previous = ""
    return @lexer.take_while(line, at + 2, email_domain) - start
  }
  self.from = start
  self.until = at
  self.previous = if self.immutable_line || at == start {
    ""
  } else {
    line.unsafe_view(start~, end=at).to_owned()
  }
  0
}

///|
fn EmailScan::changes_token(
  self : EmailScan,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let input = suffix(line, pos)
  if input.get(0) is Some(c) && c < 128 {
    if sol {
      let n = match_length(header, input)
      if n > 0 {
        return (pos + n, Some("tag"))
      }
    }
    let n = self.length_at(line, input.start_offset())
    if n > 0 {
      return (pos + n, Some("string"))
    }
  }
  (advance(line, pos, width), None)
}

///|
/// CodeMirror checks a literal with slice(pos, pos + 1).
fn matches_unit(line : String, pos : Int32, c : UInt16) -> Bool {
  pos != -1 && pos >= -line.length() && suffix(line, pos).get(0) == Some(c)
}

///|
fn State::spec_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if line.get(pos) == Some('#') {
    return (line.length(), Some("comment"))
  }
  let input = suffix(line, pos)
  guard input.get(0) is Some(c) else {
    if pos >= line.length() {
      self.control_flow = false
    }
    return (advance(line, pos, width), None)
  }
  if sol {
    let n = match_length(preamble, input)
    if n > 0 {
      return (pos + n, Some("header"))
    }
  }
  match c {
    '%' => {
      if sol {
        let n = match_length(section, input)
        if n > 0 {
          return (pos + n, Some("atom"))
        }
      }
      let simple = match_length(simple_control, input)
      if simple > 0 {
        return (pos + simple, Some("keyword"))
      }
      let complex = match_length(complex_control, input)
      if complex > 0 {
        self.control_flow = true
        return (pos + complex, Some("keyword"))
      }
      let name = match_length(macro_name, input)
      if name > 0 {
        let end = pos + name
        if matches_unit(line, end, '(') {
          self.macro_parameters = true
          return (end + 1, Some("keyword"))
        }
        return (end, Some("keyword"))
      }
      let n = match_length(conditional_macro, input)
      if n > 0 {
        if pos + n >= line.length() {
          self.control_flow = false
        }
        return (pos + n, Some("def"))
      }
    }
    '$' => {
      let n = match_length(variable, input)
      if n > 0 {
        return (pos + n, Some("def"))
      }
    }
    '0'..<='9' if self.control_flow || self.macro_parameters => {
      let end = @lexer.take_while(line, input.start_offset(), u => {
        u is ('0'..<='9')
      })
      return (pos + (end - input.start_offset()), Some("number"))
    }
    ')' if self.macro_parameters && matches_unit(line, pos, ')') => {
      self.macro_parameters = false
      return (pos + 1, Some("keyword"))
    }
    'a'..<='z' => {
      let n = match_length(architecture, input)
      if n > 0 {
        if pos + n >= line.length() {
          self.control_flow = false
        }
        return (pos + n, Some("number"))
      }
    }
    _ if self.control_flow && c < 128 => {
      let n = match_length(operator, input)
      if n > 0 {
        return (pos + n, Some("operator"))
      }
    }
    _ => ()
  }
  (advance(line, pos, width), None)
}

///|
/// Highlight one line while retaining spec macro state across lines.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  match self.format {
    Changes => {
      let scan = EmailScan::new(immutable_line=true)
      @tokenizer.spans(line, pos => {
        scan.changes_token(line, pos, pos == 0, @tokenizer.scalar_width)
      }).collect()
    }
    Spec =>
      @tokenizer.spans(line, pos => {
        self.spec_token(line, pos, pos == 0, @tokenizer.scalar_width)
      }).collect()
  }
}

///|
/// Return scalar-aligned UTF-16 spans for an RPM document.
pub fn tokenize(
  text : String,
  format~ : Format = Spec,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(format~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
