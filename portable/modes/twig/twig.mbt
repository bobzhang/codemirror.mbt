///|
let keywords : Set[String] = Set::from_array([
  "and", "as", "autoescape", "endautoescape", "block", "do", "endblock", "else",
  "elseif", "extends", "for", "endfor", "embed", "endembed", "filter", "endfilter",
  "flush", "from", "if", "endif", "in", "is", "include", "import", "not", "or", "set",
  "spaceless", "endspaceless", "with", "endwith", "trans", "endtrans", "blocktrans",
  "endblocktrans", "macro", "endmacro", "use", "verbatim", "endverbatim",
])

///|
struct Grammar {
  mut comment : Bool
  mut closing : UInt16?
  mut quote : UInt16?
  mut value_after : Bool
}

///|
#alias(new, pending_deprecated="Use `Grammar(...)` instead")
pub fn Grammar::Grammar() -> Grammar {
  { comment: false, closing: None, quote: None, value_after: false, }
}

///|
fn take_while(
  line : StringView,
  pos : Int32,
  accept : (UInt16) -> Bool,
) -> Int32 {
  for i = pos; i < line.length(); i = i + 1 {
    guard accept(line[i]) else { break i }
  } nobreak {
    line.length()
  }
}

///|
fn raw_next(line : StringView, pos : Int32) -> Int32 {
  if pos < line.length() {
    pos + 1
  } else {
    pos
  }
}

///|
fn slice_from(line : StringView, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn value(line : StringView, pos : Int32, keyword~ : Bool) -> (Int32, String)? {
  let from = slice_from(line, pos)
  guard line.get(from) is Some(c) else { return None }
  if c is ('0'..<='9') {
    let first = if line.get(from + 1) is Some('+' | '-' | '*' | '/') &&
      line.get(from + 2) is Some('0'..<='9') {
      from + 2
    } else {
      from
    }
    let digits = take_while(line, first + 1, c => c is ('0'..<='9'))
    let end = if line.get(digits) == Some('.') &&
      line.get(digits + 1) is Some('0'..<='9') {
      take_while(line, digits + 2, c => c is ('0'..<='9'))
    } else {
      digits
    }
    return Some((pos + (end - from), "number"))
  }
  guard c is ('a'..<='z') else { return None }
  let end = take_while(line, from + 1, @lexer.ascii_word)
  let word = line[from:end]
  if keyword && keywords.contains(word.to_owned()) {
    return Some((pos + end - from, "keyword"))
  }
  match word {
    "true"
    | "false"
    | "null"
    | "empty"
    | "defined"
    | "divisibleby"
    | "even"
    | "odd"
    | "iterable"
    | "sameas" => Some((pos + end - from, "atom"))
    "same" | "divisible" => {
      let rest = if word == "same" { " as" } else { " by" }
      let last = end + rest.length()
      if line[end:].has_prefix(rest) &&
        !(line.get(last) is Some(c) && @lexer.ascii_word(c)) {
        Some((pos + last - from, "atom"))
      } else {
        None
      }
    }
    _ => None
  }
}

///|
fn Grammar::comment_end(
  self : Grammar,
  line : StringView,
  pos : Int32,
) -> Int32 {
  let from = pos.max(0).min(line.length())
  if line.unsafe_view(start=from, end=line.length()).find("#}") is Some(offset) {
    self.comment = false
    take_while(line, from + offset + 2, c => c is ('#' | '}'))
  } else {
    line.length()
  }
}

///|
pub fn Grammar::read_token(
  self : Grammar,
  line : StringView,
  pos : Int32,
  origin : Int32,
) -> (Int32, String?) {
  if self.comment {
    return (self.comment_end(line, pos), Some("comment"))
  }
  guard self.closing is Some(closing) else {
    if line.get(pos) == Some('{') {
      match line.get(pos + 1) {
        Some('#') => {
          self.comment = true
          return (self.comment_end(line, pos + 2), Some("comment"))
        }
        Some('{' | '%' as c) => {
          self.closing = Some(if c == '{' { '}' } else { '%' })
          let end = if line.get(pos + 2) == Some('-') {
            pos + 3
          } else {
            pos + 2
          }
          return (end, Some("tag"))
        }
        _ => return (raw_next(line, pos + 1), None)
      }
    }
    return (raw_next(line, pos), None)
  }
  if self.value_after {
    self.value_after = false
    if value(line, pos, keyword=false) is Some((end, style)) {
      return (end, Some(style))
    }
  }
  let c = line.get(pos)
  if self.quote is Some(q) {
    if c == Some(q) {
      self.quote = None
    }
    return (raw_next(line, pos), Some("string"))
  }
  if c is Some('\'' | '"') {
    self.quote = c
    return (pos + 1, Some("string"))
  }
  let mut i = if c == Some('-') { pos + 1 } else { pos }
  let at = slice_from(line, i)
  if line.get(at) == Some(closing) &&
    line.get(at + 1) == Some('}') &&
    slice_from(line, i + 2) - at == 2 {
    self.closing = None
    return (i + 2, Some("tag"))
  }
  match line.get(slice_from(line, i)) {
    Some(
      '+'
      | '-'
      | '*'
      | '&'
      | '%'
      | '='
      | '<'
      | '>'
      | '!'
      | '?'
      | '|'
      | '~'
      | '^',
    ) => {
      self.value_after = true
      return (i + 1, Some("operator"))
    }
    Some(':' | '[' | '(' | '{') => {
      self.value_after = true
      return (i + 1, Some("variable"))
    }
    _ => ()
  }
  let space = line.get(i) == Some(' ')
  if space || i == origin {
    if space {
      i += 1
    }
    if value(line, i, keyword=true) is Some((end, style)) {
      return (end, Some(style))
    }
    if i == origin {
      i = raw_next(line, i)
    }
  } else {
    i = raw_next(line, i)
  }
  (i, Some("variable"))
}

///|
struct State {
  template : @lexer.Template[Grammar]
}

///|
/// Highlight Twig alone or embedded in a stateful base reader. The base
/// receives bounded fragments with physical line context and returns
/// fragment-relative UTF-16 offsets. For HTML, keep one HTMLMixed state.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  base? : (@tokenizer.Line) -> (Int32) -> (Int32, String?),
) -> State {
  { template: @lexer.Template::new(Grammar::new(), base?), }
}

///|
fn find_open(line : String, pos : Int32) -> Int32 {
  for i = pos; i + 1 < line.length(); i = i + 1 {
    if line[i] == '{' && line[i + 1] is ('{' | '%' | '#') {
      return i
    }
  }
  line.length()
}

///|
fn find_close(line : String, pos : Int32) -> (Int32, Int32) {
  for i = pos; i + 1 < line.length(); i = i + 1 {
    if line[i] is ('}' | '%' | '#') && line[i + 1] == '}' {
      return (i, i + 2)
    }
  }
  (line.length(), line.length())
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  self.template.tokenize_line(
    line,
    tab_size~,
    find_open~,
    find_close~,
    new_inner=Grammar::new,
    read_inner=(g, text, pos) => g.read_token(text, pos, 0),
  )
}

///|
pub fn tokenize(
  text : String,
  base? : (@tokenizer.Line) -> (Int32) -> (Int32, String?),
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(base?)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
pub fn Grammar::copy(self : Grammar) -> Grammar {
  { ..self, }
}
