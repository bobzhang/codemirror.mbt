// Message sequence charts from CodeMirror's mscgen mode.

///|
/// Mscgen and its Xù and MsGenny dialects.
#derive(Eq)
pub(all) enum Dialect {
  Mscgen
  Xu
  Msgenny
}

///|
struct State {
  dialect : Dialect
  attributes : Ref[Bool]
  mut in_comment : Bool
  mut in_string : Bool
}

///|
/// Start an independent sequence-chart document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(dialect~ : Dialect = Mscgen) -> State {
  { dialect, attributes: { val: false, }, in_comment: false, in_string: false, }
}

///|
fn word_style(word : String, dialect : Dialect, attributes : Bool) -> String? {
  match word {
    "hscale"
    | "width"
    | "arcgradient"
    | "wordwraparcs"
    | "note"
    | "abox"
    | "rbox"
    | "box" => Some("keyword")
    "msc" if dialect != Msgenny => Some("keyword")
    "xu" if dialect == Xu => Some("keyword")
    "wordwrapentities"
    | "watermark"
    | "alt"
    | "else"
    | "opt"
    | "break"
    | "par"
    | "seq"
    | "strict"
    | "neg"
    | "critical"
    | "ignore"
    | "consider"
    | "assert"
    | "loop"
    | "ref"
    | "exc" if dialect != Mscgen => Some("keyword")
    "label"
    | "idurl"
    | "id"
    | "url"
    | "linecolor"
    | "linecolour"
    | "textcolor"
    | "textcolour"
    | "textbgcolor"
    | "textbgcolour"
    | "arclinecolor"
    | "arclinecolour"
    | "arctextcolor"
    | "arctextcolour"
    | "arctextbgcolor"
    | "arctextbgcolour"
    | "arcskip" if attributes => Some("attribute")
    "title" | "deactivate" | "activate" | "activation" if attributes &&
      dialect == Xu => Some("attribute")
    _ => None
  }
}

///|
let constants : Array[String] = ["true", "false", "on", "off", "auto"]

///|
let arcs : Array[String] = [
  "|||", "...", "---", "--", "<->", "==", "<<=>>", "<=>", "..", "<<>>", "::", "<:>",
  "->", "=>>", "=>", ">>", ":>", "<-", "<<=", "<=", "<<", "<:", "x-", "-x",
]

///|
fn ascii_prefix(line : String, pos : Int32, word : String) -> Bool {
  if word.length() > line.length() - pos {
    return false
  }
  for i in 0..<word.length() {
    let c = line[pos + i]
    let lower = if c is ('A'..<='Z') { c + 32 } else { c }
    if lower != word[i] {
      return false
    }
  }
  true
}

///|
fn slice_index(pos : Int32, len : Int32) -> Int32 {
  if pos < 0 {
    (len + pos).max(0)
  } else {
    pos.min(len)
  }
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String) {
  let len = line.length()
  let start = slice_index(pos, len)
  let unit = line.get(start)
  if unit is Some('{' | '}') {
    return (pos + 1, "bracket")
  }
  if !self.in_comment {
    if unit == Some('/') && line.get(start + 1) == Some('*') {
      let end = @lexer.take_while(line, start + 2, c => c != '*' && c != '/')
      self.in_comment = true
      return (pos + (end - start), "comment")
    }
    if unit == Some('#') ||
      (unit == Some('/') && line.get(start + 1) == Some('/')) {
      return (len, "comment")
    }
  }
  if self.in_comment {
    let end = @lexer.take_while(line, start, c => c != '*' && c != '/')
    if line.get(end) == Some('*') && line.get(end + 1) == Some('/') {
      self.in_comment = false
      return (pos + (end + 2 - start), "comment")
    }
    return (len, "comment")
  }
  if !self.in_string && unit == Some('"') {
    let mut end = start + 1
    while end < len {
      match line[end] {
        '\\' if line.get(end + 1) == Some('"') => end += 2
        '"' => break
        _ => end += 1
      }
    }
    self.in_string = true
    return (pos + (end - start), "string")
  }
  if self.in_string {
    let end = @lexer.take_while(line, start, c => c != '"')
    if end < len {
      self.in_string = false
      return (pos + (end + 1 - start), "string")
    }
    return (len, "string")
  }
  if unit is Some('A'..<='Z' | 'a'..<='z') {
    // The longest word is "wordwrapentities". Each unknown code unit gets
    // its own token, so bound the lookahead even on a long identifier.
    let mut end = start + 1
    while end - start <= "wordwrapentities".length() &&
          line.get(end) is Some(c) &&
          @lexer.ascii_word(c) {
      end += 1
    }
    if end - start <= "wordwrapentities".length() &&
      word_style(
        line[start:end].to_owned().to_lower(),
        self.dialect,
        self.attributes.val,
      )
      is Some(style) {
      return (pos + (end - start), style)
    }
    for constant in constants {
      if (constant != "auto" || self.dialect != Mscgen) &&
        ascii_prefix(line, start, constant) {
        return (pos + constant.length(), "variable")
      }
    }
  }
  if unit is Some('|' | '.' | '-' | '<' | '=' | ':' | '>' | 'x' | 'X') {
    for arc in arcs {
      if ascii_prefix(line, start, arc) {
        return (pos + arc.length(), "keyword")
      }
    }
    if unit == Some('=') {
      return (pos + 1, "operator")
    }
  }
  // These two delimiters use StringStream.match(string), which bounds both
  // signed endpoints of the slice independently in the editor.
  if self.dialect != Msgenny && slice_index(pos + 1, len) == start + 1 {
    if !self.attributes.val && unit == Some('[') {
      self.attributes.val = true
      return (pos + 1, "bracket")
    }
    if self.attributes.val && unit == Some(']') {
      self.attributes.val = false
      return (pos + 1, "bracket")
    }
  }
  let end = match line.get(pos) {
    Some(c) => pos + width(c)
    None if pos < 0 => pos + 1
    None => pos
  }
  (end, "base")
}

///|
/// Tokenize a line, retaining comment, string and attribute-list state.
/// Offsets count UTF-16 units and each span ends at a Unicode scalar boundary.
///
/// ```mbt check
/// test {
///   let chart = @mscgen.State::new(dialect=Xu)
///   assert_eq(chart.tokenize_line("XU {")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    let (end, style) = self.read(line, pos, @tokenizer.scalar_width)
    (end, Some(style))
  }).collect()
}

///|
/// Highlight all lines of a sequence chart.
///
/// ```mbt check
/// test {
///   assert_eq(@mscgen.tokenize("msc {\n}")[1][0].style, Some("bracket"))
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = Mscgen,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the editor state, sharing its dialect's attribute-list flag.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String) {
  self.read(line, pos, _ => 1)
}
