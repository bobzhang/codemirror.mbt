///|
let keywords : Set[String] = Set::from_array([
  "in", "not", "or", "and", "block", "endblock", "for", "endfor", "true", "false",
  "filter", "endfilter", "loop", "none", "self", "super", "if", "elif", "endif",
  "as", "else", "import", "with", "endwith", "without", "context", "ifequal", "endifequal",
  "ifnotequal", "endifnotequal", "extends", "include", "load", "comment", "endcomment",
  "empty", "url", "static", "trans", "blocktrans", "endblocktrans", "now", "regroup",
  "lorem", "ifchanged", "endifchanged", "firstof", "debug", "cycle", "csrf_token",
  "autoescape", "endautoescape", "spaceless", "endspaceless", "ssi", "templatetag",
  "verbatim", "endverbatim", "widthratio",
])

///|
let filters : Set[String] = Set::from_array([
  "add", "addslashes", "capfirst", "center", "cut", "date", "default", "default_if_none",
  "dictsort", "dictsortreversed", "divisibleby", "escape", "escapejs", "filesizeformat",
  "first", "floatformat", "force_escape", "get_digit", "iriencode", "join", "last",
  "length", "length_is", "linebreaks", "linebreaksbr", "linenumbers", "ljust", "lower",
  "make_list", "phone2numeric", "pluralize", "pprint", "random", "removetags", "rjust",
  "safe", "safeseq", "slice", "slugify", "stringformat", "striptags", "time", "timesince",
  "timeuntil", "title", "truncatechars", "truncatechars_html", "truncatewords", "truncatewords_html",
  "unordered_list", "upper", "urlencode", "urlize", "urlizetrunc", "wordcount", "wordwrap",
  "yesno",
])

///|
priv enum Tok {
  Base
  InVariable
  InTag
  InComment
  InBlockComment
  /// Delimiter, and whether the previous tokenizer was `InTag`.
  InString(UInt16, Bool)
}

///|
/// Highlight Django expressions and tags without consuming the HTML base.
struct Overlay {
  mut tokenize : Tok
  mut escape_next : Bool
  mut wait_dot : Bool
  mut wait_pipe : Bool
  mut wait_property : Bool
  mut wait_filter : Bool
  mut block_comment_tag : Bool
}

///|
#alias(new, pending_deprecated="Use `Overlay(...)` instead")
pub fn Overlay::Overlay() -> Overlay {
  {
    tokenize: Base,
    escape_next: false,
    wait_dot: false,
    wait_pipe: false,
    wait_property: false,
    wait_filter: false,
    block_comment_tag: false,
  }
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn at(line : String, pos : Int32, text : String) -> Bool {
  pos >= 0 &&
  pos <= line.length() - text.length() &&
  line.unsafe_range_equal(start=pos, text, other_start=0, len=text.length())
}

///|
fn literal(line : String, pos : Int32, text : String) -> Bool {
  let from = slice_index(line, pos)
  slice_index(line, pos + text.length()) - from == text.length() &&
  at(line, from, text)
}

///|
fn opener(line : String, pos : Int32) -> Bool {
  line.get(pos) == Some('{') && line.get(pos + 1) is Some('{' | '%' | '#')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, from : Int32) -> Int32 {
  guard line.get(from) is Some(c) && digit(c) else { return from }
  let whole = @lexer.take_while(line, from + 1, digit)
  if line.get(whole) == Some('.') && line.get(whole + 1) is Some(d) && digit(d) {
    let fraction = @lexer.take_while(line, whole + 2, digit)
    if !(line.get(fraction) is Some(w) && @lexer.ascii_word(w)) {
      return fraction
    }
  }
  if line.get(whole) is Some(w) && @lexer.ascii_word(w) {
    from
  } else {
    whole
  }
}

///|
fn end_comment_at(line : String, from : Int32) -> Bool {
  guard at(line, from, "{%") else { return false }
  let word = @tokenizer.whitespace_end(line, from + 2)
  at(line, word, "endcomment") &&
  at(line, @tokenizer.whitespace_end(line, word + 10), "%}")
}

///|
pub fn Overlay::read(
  self : Overlay,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let from = slice_index(line, pos)
  let next = if pos < line.length() { pos + 1 } else { pos }
  match self.tokenize {
    Base => {
      if literal(line, pos, "{{") {
        self.tokenize = InVariable
        return (pos + 2, Some("tag"))
      }
      if literal(line, pos, "{%") {
        self.tokenize = InTag
        return (pos + 2, Some("tag"))
      }
      if literal(line, pos, "{#") {
        self.tokenize = InComment
        return (pos + 2, Some("comment"))
      }
      let mut end = next
      while end < line.length() && !opener(line, slice_index(line, end)) {
        end += 1
      }
      (end, None)
    }
    InComment => {
      for i = from; i < line.length(); i = i + 1 {
        if line[i] is ('\r' | '\n' | '\u2028' | '\u2029') {
          break
        }
        if at(line, i, "#}") {
          self.tokenize = Base
          return (pos + i - from + 2, Some("comment"))
        }
      }
      (line.length(), Some("comment"))
    }
    InBlockComment =>
      if end_comment_at(line, from) {
        self.tokenize = InTag
        (if literal(line, pos, "{%") { pos + 2 } else { pos }, Some("tag"))
      } else {
        (next, Some("comment"))
      }
    InString(delimiter, prev_tag) => {
      let ch = line.get(pos)
      if !self.escape_next && ch == Some(delimiter) {
        self.tokenize = if prev_tag { InTag } else { InVariable }
      } else {
        self.escape_next = ch == Some('\\')
      }
      (next, Some("string"))
    }
    InVariable | InTag =>
      self.read_expression(line, pos, from, next, self.tokenize is InTag)
  }
}

///|
fn Overlay::read_expression(
  self : Overlay,
  line : String,
  pos : Int32,
  from : Int32,
  next : Int32,
  tag : Bool,
) -> (Int32, String?) {
  if self.wait_dot {
    self.wait_dot = false
    guard line.get(pos) == Some('.') else { return (pos, Some("null")) }
    let end = @lexer.take_while(line, from + 1, c => !@lexer.ascii_word(c))
    if end > from + 1 {
      return (pos + end - from, Some("error"))
    }
    self.wait_property = true
    return (next, Some("null"))
  }
  if self.wait_pipe {
    self.wait_pipe = false
    guard line.get(pos) == Some('|') else { return (pos, Some("null")) }
    self.wait_filter = true
    return (next, Some("null"))
  }
  let word = @lexer.take_while(line, from, @lexer.ascii_word)
  if self.wait_property {
    self.wait_property = false
    if word > from {
      self.wait_dot = true
      self.wait_pipe = true
      return (pos + word - from, Some("property"))
    }
  }
  if self.wait_filter {
    self.wait_filter = false
    if word > from &&
      filters.contains(line.unsafe_view(start=from, end=word).to_owned()) {
      return (pos + word - from, Some("variable-2"))
    }
  }
  if pos >= 0 && pos < line.length() {
    let end = @tokenizer.whitespace_end(line, pos)
    if end > pos {
      return (end, Some("null"))
    }
  }
  let number = number_end(line, from)
  if number > from {
    return (pos + number - from, Some("number"))
  }
  for delimiter in ["'", "\""] {
    if literal(line, pos, delimiter) {
      self.tokenize = InString(delimiter[0], tag)
      return (next, Some("string"))
    }
  }
  if word > from {
    if tag {
      let token = line.unsafe_view(start=from, end=word).to_owned()
      if keywords.contains(token) {
        if token == "comment" {
          self.block_comment_tag = true
        }
        return (pos + word - from, Some("keyword"))
      }
    }
    self.wait_dot = true
    self.wait_pipe = true
    return (pos + word - from, Some("variable"))
  }
  // The upstream punctuation-operator regexp begins with a word boundary.
  // Its first character is punctuation, so it never matches an anchored suffix.
  if literal(line, pos, if tag { "%}" } else { "}}" }) {
    self.tokenize = if self.block_comment_tag { InBlockComment } else { Base }
    self.block_comment_tag = false
    return (pos + 2, Some("tag"))
  }
  (next, Some("null"))
}

///|
struct State {
  inner : Overlay
  html : @htmlmixed.State?
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  inner_only~ : Bool = false,
  indent_unit~ : Int32 = 2,
) -> State {
  {
    inner: Overlay::new(),
    html: if inner_only {
      None
    } else {
      Some(@htmlmixed.State::new(indent_unit~))
    },
  }
}

///|
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  match self.html {
    None => None
    Some(html) => html.indent(after, full_line?)
  }
}

///|
/// Advance the HTML and Django readers independently. Each overlay style
/// lasts until its reader advances, including across several HTML tokens.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let base = match self.html {
    None => _ => (line.length(), None)
    Some(html) => {
      let read = html.raw_line_reader(@tokenizer.Line::new(line, tab_size~))
      pos => read(pos, pos)
    }
  }
  @lexer.overlay_spans(line, base, pos => self.inner.read(line, pos))
}

///|
pub fn tokenize(
  text : String,
  inner_only~ : Bool = false,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(inner_only~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
pub fn Overlay::copy(self : Overlay) -> Overlay {
  { ..self, }
}
