///|
let keywords : Set[String] = Set([
  "Tcl", "safe", "after", "append", "array", "auto_execok", "auto_import", "auto_load",
  "auto_mkindex", "auto_mkindex_old", "auto_qualify", "auto_reset", "bgerror", "binary",
  "break", "catch", "cd", "close", "concat", "continue", "dde", "eof", "encoding",
  "error", "eval", "exec", "exit", "expr", "fblocked", "fconfigure", "fcopy", "file",
  "fileevent", "filename", "flush", "for", "foreach", "format", "gets", "glob", "global",
  "history", "http", "if", "incr", "info", "interp", "join", "lappend", "lindex",
  "linsert", "list", "llength", "load", "lrange", "lreplace", "lsearch", "lset",
  "lsort", "memory", "msgcat", "namespace", "open", "package", "parray", "pid", "pkg::create",
  "pkg_mkIndex", "proc", "puts", "pwd", "re_syntax", "read", "regex", "regexp", "registry",
  "regsub", "rename", "resource", "return", "scan", "seek", "set", "socket", "source",
  "split", "string", "subst", "switch", "tcl_endOfWord", "tcl_findLibrary", "tcl_startOfNextWord",
  "tcl_wordBreakAfter", "tcl_startOfPreviousWord", "tcl_wordBreakBefore", "tcltest",
  "tclvars", "tell", "time", "trace", "unknown", "unset", "update", "uplevel", "upvar",
  "variable", "vwait",
])

///|
let functions : Set[String] = Set([
  "if", "elseif", "else", "and", "not", "or", "eq", "ne", "in", "ni", "for", "foreach",
  "while", "switch",
])

///|
let max_word_length : Int32 = keywords
  .iter()
  .concat(functions.iter())
  .fold(init=0, (n, w) => n.max(w.length()))

///|
priv enum Continuation {
  Quoted(UInt16)
  BlockComment
  Unparsed
}

///|
pub struct State {
  priv mut phase : Continuation?
  priv mut before_params : Bool
  priv mut in_params : Bool
  priv mut missing_quote : (String, Int32)?
}

///|
/// Start a Tcl document outside a command's parameter list.
pub fn State::new() -> State {
  { phase: None, before_params: false, in_params: false, missing_quote: None, }
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('+'
  | '-'
  | '*'
  | '&'
  | '%'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | '^'
  | '/'
  | '|')
}

///|
fn word_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('$' | '{' | '}') || c.to_int() >= 0xa1
}

///|
fn slice_index(i : Int32, length : Int32) -> Int32 {
  if i < 0 {
    (length + i).max(0)
  } else {
    i.min(length)
  }
}

///|
fn State::word_style(
  self : State,
  line : String,
  start : Int32,
  end : Int32,
) -> String? {
  let from = slice_index(start, line.length())
  let to = slice_index(end, line.length())
  guard to > from && to - from <= max_word_length else { return None }
  let word = line.unsafe_view(start=from, end=to)
  let key = @case_mapping.lowercase(word)
  if keywords.contains(key) {
    Some("keyword")
  } else if functions.contains(key) {
    self.before_params = true
    Some("keyword")
  } else {
    None
  }
}

///|
/// Upstream passes /"/ to skipTo, which searches for the three literal units.
fn State::skip_quote(self : State, line : String, next : Int32) -> Int32 {
  if self.missing_quote is Some((previous, from)) {
    if physical_equal(previous, line) {
      // Equal JS strings can have different backing storage after an edit.
      self.missing_quote = Some((line, from))
      if next >= from {
        return next
      }
    } else {
      self.missing_quote = None
    }
  }
  match line[next:].find("/\"/") {
    Some(i) => next + i
    None => {
      self.missing_quote = Some((line, next))
      next
    }
  }
}

///|
fn State::continuation(
  self : State,
  phase : Continuation,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let from = pos.max(0).min(line.length())
  self.phase = Some(phase)
  match phase {
    Quoted(quote) => {
      let mut escaped = false
      for i in from..<line.length() {
        let c = line[i]
        if c == quote && !escaped {
          self.phase = None
          return (i + 1, Some("string"))
        }
        escaped = c == '\\' && !escaped
      }
      (pos.max(line.length()), Some("string"))
    }
    BlockComment => {
      if line.unsafe_view(start=from, end=line.length()).find("*#") is Some(i) {
        self.phase = None
        return (from + i + 2, Some("comment"))
      }
      (pos.max(line.length()), Some("comment"))
    }
    Unparsed => {
      let mut brackets = 0
      for i in from..<line.length() {
        match line[i] {
          '#' if brackets == 2 => {
            self.phase = None
            return (i + 1, Some("meta"))
          }
          ']' => brackets += 1
          ' ' => ()
          _ => brackets = 0
        }
      }
      (pos.max(line.length()), Some("meta"))
    }
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let unit = line.get(pos)
  if unit is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.phase is Some(phase) {
    return self.continuation(phase, line, pos)
  }
  let before = self.before_params
  self.before_params = false
  let next = if pos < line.length() { pos + 1 } else { pos }
  match unit {
    Some('"' | '\'' as q) if self.in_params =>
      self.continuation(Quoted(q), line, next)
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | '.' as c) => {
      if c == '(' && before {
        self.in_params = true
      }
      if c == ')' {
        self.in_params = false
      }
      (next, None)
    }
    Some('0'..<='9') =>
      (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('#') => {
      if line.get(next) == Some('*') {
        return self.continuation(BlockComment, line, next + 1)
      }
      let first = @lexer.take_while(line, next, c => c == ' ')
      if line.get(first) == Some('[') {
        let second = @lexer.take_while(line, first + 1, c => c == ' ')
        if line.get(second) == Some('[') {
          return self.continuation(Unparsed, line, second + 1)
        }
      }
      (line.length(), Some("comment"))
    }
    Some('"') => (self.skip_quote(line, next), Some("comment"))
    Some('$') => {
      let to = @lexer.take_while(line, next, c => {
        @lexer.ascii_word(c) || c is ('$' | '.' | '{' | ':')
      })
      self.before_params = true
      (@lexer.take_while(line, to, c => c == '}'), Some("builtin"))
    }
    Some(c) if operator(c) =>
      (@lexer.take_while(line, next, operator), Some("comment"))
    _ => {
      let end = if next >= 0 && next < line.length() {
        @lexer.take_while(line, next, word_unit)
      } else {
        next
      }
      (end, self.word_style(line, start, end))
    }
  }
}

///|
/// Highlight one line, carrying comments, strings, and parameter state forward.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => self.read_token(line, pos, pos)).collect()
}

///|
/// Highlight a Tcl document with scalar-aligned line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
