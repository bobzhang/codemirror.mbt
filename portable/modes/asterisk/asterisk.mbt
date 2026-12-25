// Asterisk dialplan highlighting, following CodeMirror 5.

///|
priv enum Phase {
  Basic
  BlockComment
  Arrow
  Extension
  Priority
  Application
}

///|
struct State {
  mut phase : Phase
  // A malformed assignment leaves the directive flags for the next one.
  mut same : Bool
  mut include_rest : Bool
}

///|
/// Start an Asterisk dialplan document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Basic, same: false, include_rest: false, }
}

///|
fn find_from(line : String, start : Int32, needle : StringView) -> Int32? {
  // Every delimiter is ASCII. A trailing surrogate cannot be its start.
  let view = line.clamped_view(start=start.max(0))
  view.find(needle).map(i => view.start_offset() + i)
}

///|
fn eat_run(line : String, pos : Int32, accept : (UInt16) -> Bool) -> Int32 {
  if pos < 0 || pos >= line.length() {
    pos
  } else {
    @lexer.take_while(line, pos, accept)
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
  current : (Int32) -> String,
  lower : (String) -> String,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let next = match ch {
    Some(c) => pos + width(c)
    None if pos < 0 => pos + 1
    None => pos
  }
  match self.phase {
    Arrow => {
      let end = eat_run(line, pos, c => !@tokenizer.is_space(c))
      if current(end) is ("=" | "=>") {
        self.phase = Extension
        return (end, Some("strong"))
      }
      self.phase = Basic
      return (line.length(), Some("error"))
    }
    Extension => {
      let end = if self.include_rest {
        line.length()
      } else {
        eat_run(line, pos, c => c != ',')
      }
      self.phase = if self.same {
        Application
      } else if self.include_rest {
        Basic
      } else {
        Priority
      }
      self.same = false
      self.include_rest = false
      return (end, Some("tag"))
    }
    Priority => {
      self.phase = Application
      return (eat_run(line, next, c => c != ','), Some("number"))
    }
    Application => {
      let after_commas = eat_run(line, pos, c => c == ',')
      if current(after_commas) == "," {
        return (after_commas, None)
      }
      let end = eat_run(line, after_commas, @lexer.ascii_word)
      self.phase = Basic
      let style = if apps.contains(lower(current(end))) {
        Some("def strong")
      } else {
        None
      }
      return (end, style)
    }
    BlockComment => {
      if find_from(line, pos, "--;") is Some(close) {
        self.phase = Basic
        return (close + 3, Some("comment"))
      }
      return (line.length(), Some("comment"))
    }
    Basic => ()
  }
  match ch {
    Some(';') => {
      if line.get(next) == Some('-') &&
        line.get(next + 1) == Some('-') &&
        line.get(next + 2) != Some('-') {
        self.phase = BlockComment
        return (next + 2, Some("comment"))
      }
      return (line.length(), Some("comment"))
    }
    Some('[') => {
      let end = find_from(line, next, "]").map(i => i + 1).unwrap_or(next)
      return (end, Some("header"))
    }
    Some('"' | '\'' as q) => {
      // skipTo leaves the closing quote available to the following call.
      let delim : String = if q == '"' { "\"" } else { "'" }
      return (
        find_from(line, next, delim).unwrap_or(next),
        Some(if q == '"' { "string" } else { "string-2" }),
      )
    }
    Some('$') if line.get(next) == Some('{') => {
      let end = find_from(line, next, "}").map(i => i + 1).unwrap_or(next)
      return (end, Some("variable-3"))
    }
    _ => ()
  }
  let end = eat_run(line, next, @lexer.ascii_word)
  let word = current(end)
  if ch == Some('#') && word is ("#include" | "#exec") {
    return (line.length(), Some("strong"))
  }
  match word {
    "exten" | "same" | "include" | "ignorepat" | "switch" => {
      self.phase = Arrow
      if word == "same" {
        self.same = true
      }
      if word is ("include" | "ignorepat" | "switch") {
        self.include_rest = true
      }
      (end, Some("atom"))
    }
    _ => (end, None)
  }
}

///|
/// Highlight a line, keeping multiline comments and pending dialplan fields.
/// Empty intermediate fields can change state without producing a span.
///
/// ```mbt check
/// test {
///   let s = @asterisk.State::new()
///   assert_eq(s.tokenize_line("same => n,Answer()")[4].style, Some("tag"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    let read = () => {
      self.read_token(
        line,
        pos,
        @tokenizer.scalar_width,
        end => line[pos:end].to_owned(),
        word => word.to_lower(),
      )
    }
    // An empty extension advances to Priority or Application. An empty
    // application advances to Basic. The next nonempty token starts here.
    for token = read() {
      if token.0 > pos {
        break token
      } else {
        continue read()
      }
    }
  }).collect()
}

///|
/// Highlight a document into line-relative UTF-16 spans ending at scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@asterisk.tokenize("[context]\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one editor token with the host's current-token spelling and case mapping.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  current~ : (Int32) -> String,
  lower~ : (String) -> String,
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1, current, lower)
}
