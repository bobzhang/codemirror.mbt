///|
/// Word classes and their styles, in the order the original tests them.
let classes : Array[(String, String)] = [
  ("keywords", "keyword"),
  ("fileNCtrlMaskOptions", "negative fileNCtrlMaskOptions"),
  ("externalCommands", "negative externalCommands"),
]

///|
let standard : @ttcn_vocab.Config = @ttcn_vocab.Config::from_mime(
  classes,
  mime_specs[0].1,
).unwrap_or_else(() => abort("invalid built-in TTCN MIME"))

///|
priv enum Phase {
  Base
  Quoted(UInt16)
}

///|
struct State {
  conf : @ttcn_vocab.Config
  mut phase : Phase
}

///|
/// Start a TTCN configuration document using the standard text/x-ttcn-cfg word classes.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { conf: standard, phase: Base, }
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let (end, open) = self.conf.string_end(line, pos, q)
  self.phase = if open { Quoted(q) } else { Base }
  (end, Some("string"))
}

///|
/// Read a single token at the host cursor.
pub fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Quoted(q) => return self.quoted(line, pos, q)
    Base => ()
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match ch {
    Some('"' | '\'' as q) => return self.quoted(line, next, q)
    Some(':' | '=') => return (next, Some("punctuation"))
    Some('#') => return (line.length(), Some("comment"))
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('|') =>
      return (@lexer.take_while(line, next, c => c == '|'), Some("operator"))
    Some('[') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == ']'),
        Some("number sectionTitle"),
      )
    _ => ()
  }
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '$')
  } else {
    next
  }
  (end, Some(self.conf.word_style(line, start, end)))
}

///|
/// Highlight a TTCN configuration line and retain open quoted literals.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, pos))
}

///|
/// Highlight a TTCN configuration document with line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
