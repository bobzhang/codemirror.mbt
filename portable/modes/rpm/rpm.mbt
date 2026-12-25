///|
pub(all) enum Format {
  Spec
  Changes
}

///|
struct State {
  format : Format
  mut control_flow : Bool
  mut macro_parameters : Bool
}

///|
/// Start highlighting an RPM spec file or a package change log.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(format~ : Format = Spec) -> State {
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
fn changes_token(
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let input = suffix(line, pos)
  if sol && input.get(0) is Some(c) && c < 128 {
    let n = match_length(header, input)
    if n > 0 {
      return (pos + n, Some("tag"))
    }
  }
  let start = input.start_offset()
  let at = @lexer.take_while(line, start, email_local)
  if at > start {
    if line.get(at) == Some('@') &&
      line.get(at + 1) is Some(c) &&
      email_domain(c) {
      let end = @lexer.take_while(line, at + 2, email_domain)
      return (pos + (end - start), Some("string"))
    }
    // Each suffix of this local part reaches the same invalid delimiter.
    // Negative editor positions retain StringStream's single-step fallback.
    if pos >= 0 {
      return (at, None)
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
    Changes =>
      @tokenizer.spans(line, pos => {
        changes_token(line, pos, pos == 0, @tokenizer.scalar_width)
      }).collect()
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

///|
/// Copy the current RPM lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one RPM spec token from the browser editor's UTF-16 stream.
#cfg(target="js")
pub fn State::read_spec_for_editor(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  self.spec_token(line, pos, sol, _ => 1)
}

///|
/// Bind the failed-email lookahead to this browser changelog reader. Its
/// stream may resume at any offset or replace the text between calls.
#cfg(target="js")
pub fn changelog_reader_for_editor() -> (String, Int32, Bool) -> (
  Int32,
  String?,
) {
  let mut failed_from = 0
  let mut failed_end = 0
  (line, pos, sol) => {
    if !sol &&
      pos >= 0 &&
      pos >= failed_from &&
      pos < failed_end &&
      failed_end <= line.length() {
      // Revalidate the current text: multiplexing and edits can replace
      // it, even at the same length. No @ before a nonlocal boundary
      // proves a miss regardless of what else changed in the interval.
      let edge = line.get(failed_end)
      if !(edge is Some(c) &&
        (
          email_local(c) ||
          (c == '@' && line.get(failed_end + 1) is Some(d) && email_domain(d))
        )) &&
        line.unsafe_view(start=pos, end=failed_end).find_code_unit('@') is None {
        return (pos + 1, None)
      }
    }
    let (end, style) = changes_token(line, pos, sol, _ => 1)
    // A multiplexed parent may recognize an anchored delimiter, or a
    // logical SOL, at any callback. Preserve the changelog's editor boundary.
    failed_from = pos
    failed_end = if style is None { end } else { pos }
    let next = if style is None { advance(line, pos, _ => 1) } else { end }
    (next, style)
  }
}
