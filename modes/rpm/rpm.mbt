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
priv enum Email {
  AddressTo(Int32)
  NoAddressBefore(Int32)
}

///|
fn email_at(line : String, start : Int32) -> Email {
  // Stop at nearby separators in ordinary changelog prose. For a long run
  // search for the required @ with the standard library's code-unit search.
  let stop = (start + 16).min(line.length())
  let mut pos = start
  while pos < stop && email_local(line[pos]) {
    pos += 1
  }
  let at = if pos == stop && stop < line.length() {
    match line[pos:].find_code_unit('@') {
      Some(i) => pos + i
      None => return NoAddressBefore(line.length())
    }
  } else if line.get(pos) == Some('@') {
    pos
  } else {
    return NoAddressBefore(pos + 1)
  }
  if at == start || !(line.get(at + 1) is Some(c) && email_domain(c)) {
    return NoAddressBefore(at + 1)
  }
  // A separator between this cursor and the first @ disqualifies all
  // starts before it. Scan from the @ so a later, separate address is cheap.
  for i = at - 1; i >= pos; i = i - 1 {
    if !email_local(line[i]) {
      return NoAddressBefore(i + 1)
    }
  }
  AddressTo(@lexer.take_while(line, at + 2, email_domain))
}

///|
fn changes_token(
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
  failed_until? : Ref[Int32],
) -> (Int32, String?) {
  let input = suffix(line, pos)
  if input.get(0) is Some(c) && c < 128 {
    if sol {
      let n = match_length(header, input)
      if n > 0 {
        return (pos + n, Some("tag"))
      }
    }
    let start = input.start_offset()
    if !(failed_until is Some(cache) && start < cache.val) {
      match email_at(line, start) {
        AddressTo(end) => return (pos + (end - start), Some("string"))
        NoAddressBefore(end) =>
          if failed_until is Some(cache) {
            cache.val = end
          }
      }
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
      let failed_until = Ref(0)
      @tokenizer.spans(line, pos => {
        changes_token(
          line,
          pos,
          pos == 0,
          @tokenizer.scalar_width,
          failed_until~,
        )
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
