///|
let words : Map[String, String] = {
  let m = Map([])
  let add_words = (style : String, s : String) => {
    for w in s.split(" ") {
      m[w.to_owned()] = style
    }
  }
  add_words("keyword", "class define site node include import inherits")
  add_words("keyword", "case if else in and elsif default or")
  add_words("atom", "false true running present absent file directory undef")
  add_words(
    "builtin",
    "action augeas burst chain computer cron destination dport exec " +
    "file filebucket group host icmp iniface interface jump k5login limit log_level " +
    "log_prefix macauthorization mailalias maillist mcx mount nagios_command " +
    "nagios_contact nagios_contactgroup nagios_host nagios_hostdependency " +
    "nagios_hostescalation nagios_hostextinfo nagios_hostgroup nagios_service " +
    "nagios_servicedependency nagios_serviceescalation nagios_serviceextinfo " +
    "nagios_servicegroup nagios_timeperiod name notify outiface package proto reject " +
    "resources router schedule scheduled_task selboolean selmodule service source " +
    "sport ssh_authorized_key sshkey stage state table tidy todest toports tosource " +
    "user vlan yumrepo zfs zone zpool",
  )
  m
}

///|
struct State {
  mut in_definition : Bool
  mut in_include : Bool
  mut continue_string : Bool
  mut quote : UInt16
}

///|
/// Start a Puppet manifest.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    in_definition: false,
    in_include: false,
    continue_string: false,
    quote: '"',
  }
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn name_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == ':'
}

///|
fn variable_end(line : String, start : Int32) -> Int32? {
  let first = if line.get(start) == Some('{') { start + 1 } else { start }
  let mut at = first
  let mut end = @lexer.take_while(line, at, @lexer.ascii_word)
  while true {
    let lower_end = if line.get(at) is Some('a'..<='z') {
      @lexer.take_while(line, at + 1, c => {
        c == '_' || c is ('a'..<='z' | '0'..<='9')
      })
    } else {
      at
    }
    if line.get(lower_end) != Some(':') || line.get(lower_end + 1) != Some(':') {
      break
    }
    at = lower_end + 2
    let next = @lexer.take_while(line, at, @lexer.ascii_word)
    if next == at {
      break
    }
    end = next
  }
  if end == first {
    None
  } else {
    Some(if line.get(end) == Some('}') { end + 1 } else { end })
  }
}

///|
fn State::string(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let mut prev : UInt16? = None
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == self.quote {
      self.continue_string = false
      return (i + 1, Some("string"))
    }
    if c == '$' && prev != Some('\\') && self.quote == '"' {
      self.continue_string = true
      return (i, Some("string"))
    }
    prev = Some(c)
  }
  self.continue_string = true
  (line.length().max(pos), Some("string"))
}

///|
fn resource(
  line : String,
  start : Int32,
  missing : Ref[(Int32, Int32)?]?,
) -> Bool {
  if missing is Some(memo) &&
    memo.val is Some((from, end)) &&
    start >= from &&
    start < end {
    return false
  }
  let end = @lexer.take_while(line, start, name_char)
  if end == start {
    return false
  }
  if line.get(@tokenizer.whitespace_end(line, end)) == Some('{') {
    return true
  }
  // Every suffix of this contiguous name has the same missing opening brace.
  if missing is Some(memo) && end - start > 1 {
    memo.val = Some((start, end))
  }
  false
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  missing : Ref[(Int32, Int32)?]?,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let original = offset(line, pos)
  let mut next = if pos < line.length() { pos + 1 } else { pos }
  let mut from = offset(line, next)
  if ch == Some('$') {
    if variable_end(line, from) is Some(end) {
      return (
        next + (end - from),
        Some(if self.continue_string { "variable-2" } else { "variable" }),
      )
    }
    return (next, Some("error"))
  }
  if self.continue_string {
    return self.string(line, next - 1)
  }
  let mut first = @tokenizer.whitespace_end(line, from)
  if self.in_definition {
    let name = @lexer.take_while(line, first, name_char)
    if name > first {
      let end = @tokenizer.whitespace_end(line, name)
      return (next + (end - from), Some("def"))
    }
    if first > from && line.get(first) == Some('{') {
      next += first + 1 - from
      from = offset(line, next)
      first = @tokenizer.whitespace_end(line, from)
    }
    self.in_definition = false
  }
  let word_end = @lexer.take_while(line, first, @lexer.ascii_word)
  if self.in_include {
    self.in_include = false
    let end = @lexer.take_while(line, first, c => !@tokenizer.is_space(c))
    return (
      if end > first {
        next + (@tokenizer.whitespace_end(line, end) - from)
      } else {
        next
      },
      Some("def"),
    )
  }
  if word_end > first && line.get(word_end) == Some('(') {
    return (next + (word_end - from), Some("def"))
  }
  let old_first = @tokenizer.whitespace_end(line, original)
  let old_end = @lexer.take_while(line, old_first, @lexer.ascii_word)
  let ws = @tokenizer.whitespace_end(line, old_end)
  if old_end > old_first &&
    ws > old_end &&
    line.get(ws) == Some('=') &&
    line.get(ws + 1) == Some('>') {
    return (
      if word_end > first {
        next + (word_end - from)
      } else {
        next
      },
      Some("tag"),
    )
  }
  if old_first == original && old_end > original {
    let key = line[original:old_end].to_owned()
    if words.get(key) is Some(style) {
      let rewind = next - 1
      let start = offset(line, rewind)
      let end = @lexer.take_while(line, start, @lexer.ascii_word)
      let next = rewind + (end - start)
      let after = offset(line, next)
      let name = @tokenizer.whitespace_end(line, after)
      if name > after {
        let stop = @lexer.take_while(line, name, c => !@tokenizer.is_space(c))
        let open = @tokenizer.whitespace_end(line, stop)
        if stop > name && open > stop && line.get(open) == Some('{') {
          self.in_definition = true
        }
      }
      if key == "include" {
        self.in_include = true
      }
      return (next, Some(style))
    }
    if old_end - original >= 2 && line[original] is ('A'..<='Z') {
      let rewind = next - 1
      let start = offset(line, rewind)
      let name = @tokenizer.whitespace_end(line, start)
      let end = @lexer.take_while(line, name, name_char)
      return (
        if end - name >= 2 && line[name] is ('A'..<='Z') {
          rewind + (end - start)
        } else {
          rewind
        },
        Some("def"),
      )
    }
  }
  if resource(line, old_first, missing) {
    let end = @lexer.take_while(line, first, name_char)
    return (if end > first { next + (end - from) } else { next }, Some("def"))
  }
  if line.get(old_first) == Some('@') {
    let n = if line.get(old_first + 1) == Some('@') { 2 } else { 1 }
    if resource(line, old_first + n, missing) {
      let end = if line.get(first) == Some('@') {
        first + (if line.get(first + 1) == Some('@') { 2 } else { 1 })
      } else {
        from
      }
      return (next + (end - from), Some("special"))
    }
  }
  match ch {
    Some('#') => (line.length(), Some("comment"))
    Some('"' | '\'' as q) => {
      self.quote = q
      self.string(line, next)
    }
    Some('{' | '}') => (next, Some("bracket"))
    Some('/') => {
      let end = @lexer.take_while(line, from, c => c != '/')
      (
        if end < line.length() {
          next + (end - from) + 1
        } else {
          next
        },
        Some("variable-3"),
      )
    }
    Some('0'..<='9') =>
      (@lexer.take_while(line, next, c => c is ('0'..<='9')), Some("number"))
    Some('=') =>
      (
        if line.get(next) == Some('>') {
          next + 1
        } else {
          next
        },
        Some("operator"),
      )
    _ =>
      (
        if next >= 0 && next < line.length() {
          @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '-')
        } else {
          next
        },
        None,
      )
  }
}

///|
/// Keep every raw scanner step while reporting scalar-aligned UTF-16 spans.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  // Standalone scans own one immutable line. An editor may replace its
  // buffer between callbacks, so it performs the lookahead on its input.
  let missing : Ref[(Int32, Int32)?] = { val: None, }
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, Some(missing)))
}

///|
/// Highlight a Puppet file and retain open strings across input lines.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  self.read(line, pos, None)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
