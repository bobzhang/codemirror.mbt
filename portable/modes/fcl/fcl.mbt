// Fuzzy Control Language highlighting and indentation from CodeMirror 5.

///|
// The upstream mode shallow-copies its block stack. Both copies can resolve
// the alignment of a block that had no content when the copy was made.
priv struct Block {
  indented : Int32
  column : Int32
  mut align : Bool?
  parent : Block?
}

///|
struct State {
  indent_unit : Int32
  mut in_comment : Bool
  mut block : Block
  mut indented : Int32
}

///|
/// Start an FCL document with the given indentation unit and base column.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
  {
    indent_unit,
    in_comment: false,
    indented: 0,
    block: {
      indented: base - indent_unit,
      column: 0,
      align: Some(false),
      parent: None,
    },
  }
}

///|
fn opens_block(word : String) -> Bool {
  match word {
    "var_input"
    | "var_output"
    | "fuzzify"
    | "defuzzify"
    | "function_block"
    | "ruleblock" => true
    _ => false
  }
}

///|
fn closes_block(word : String) -> Bool {
  match word {
    "end_ruleblock"
    | "end_defuzzify"
    | "end_function_block"
    | "end_fuzzify"
    | "end_var" => true
    _ => false
  }
}

///|
fn number_end(line : String, pos : Int32) -> Int32 {
  lexmatch line[pos:] with longest {
    (re"^0[xX][a-fA-F0-9]+" as n, after=_) => pos + n.length()
    (re"^00[0-7]+" as n, after=_) => pos + n.length()
    (re"^[.][0-9]+([eE][+\-]?[0-9]+)?" as n, after=_) => pos + n.length()
    (re"^[1-9][0-9]*[.]?[0-9]*([eE][+\-]?[0-9]+)?" as n, after=_) =>
      pos + n.length()
    _ => pos + 1
  }
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  // At negative offsets StringStream.next() returns an empty string, which
  // ends the upstream comment loop after advancing by one.
  if pos < 0 {
    return (pos + 1, Some("comment"))
  }
  for i in pos..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] is ('/' | ')') {
      self.in_comment = false
      return (i + 2, Some("comment"))
    }
  }
  (pos.max(line.length()), Some("comment"))
}

///|
fn is_operator(c : UInt16) -> Bool {
  "+-*&^%:=<>!|/".contains_code_unit(c)
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  indentation : () -> Int32,
  column : () -> Int32,
  lower_word : (Int32) -> String,
) -> (Int32, String?) {
  let block = self.block
  if sol {
    if block.align is None {
      block.align = Some(false)
    }
    self.indented = indentation()
  }
  let first = line.get(pos)
  if first is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.in_comment {
    return self.comment(line, pos)
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  let (end, style) = match first {
    Some('0'..<='9' | '.') => (number_end(line, pos), Some("number"))
    Some('/' | '(') if line.get(next) == Some('*') => {
      self.in_comment = true
      return self.comment(line, next + 1)
    }
    Some('/' | '(') if line.get(next) == Some('/') =>
      return (line.length(), Some("comment"))
    Some(c) if is_operator(c) =>
      (@lexer.take_while(line, next, is_operator), Some("operator"))
    _ => {
      // The first unit can be any character; both halves of a surrogate
      // pair are in the identifier continuation range (U+00A1..U+FFFF).
      let end = if next < 0 || next >= line.length() {
        next
      } else {
        @lexer.take_while(line, next, c => {
          @lexer.ascii_word(c) || c == '$' || c >= 0xa1
        })
      }
      (end, None)
    }
  }
  if block.align is None {
    block.align = Some(true)
  }
  // Context transitions use current() even when an embedding mode started
  // the token before this scanner's entry offset.
  let word = lower_word(end)
  let kind = if opens_block(word) {
    self.block = {
      indented: self.indented,
      column: column(),
      align: None,
      parent: Some(block),
    }
    "keyword"
  } else if closes_block(word) {
    if block.parent is Some(parent) {
      self.indented = block.indented
      self.block = parent
    }
    "keyword"
  } else {
    match word {
      "term"
      | "method"
      | "accu"
      | "rule"
      | "then"
      | "is"
      | "and"
      | "or"
      | "if"
      | "default" => "keyword"
      "true" | "false" | "nan" | "real" | "min" | "max" | "cog" | "cogs" =>
        "atom"
      _ => "variable"
    }
  }
  (end, Some(style.unwrap_or(kind)))
}

///|
/// Suggest the indentation in columns. As in CodeMirror, a closing block is
/// recognized when the entire supplied text matches a lower-case closing word.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  if self.in_comment {
    return 0
  }
  let closing = closes_block(text_after)
  if self.block.align == Some(true) {
    self.block.column + (if closing { 0 } else { 1 })
  } else {
    self.block.indented + (if closing { 0 } else { self.indent_unit })
  }
}

///|
fn count_columns(
  line : String,
  start : Int32,
  end : Int32,
  initial : Int32,
  tab : Int32,
) -> Int32 {
  let mut col = initial
  for i in start..<end {
    col += if line[i] == '\t' { tab - col % tab } else { 1 }
  }
  col
}

///|
/// Highlight one line, retaining block-comment and indentation state. Tabs
/// expand to eight columns by default. Span offsets count UTF-16 code units.
///
/// ```mbt check
/// test {
///   let state = @fcl.State::new()
///   assert_eq(state.tokenize_line("FUZZIFY")[0].style, Some("keyword"))
///   assert_eq(state.indent("x"), 2)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let tab = if tab_size == 0 { 8 } else { tab_size }
  let mut last_pos = 0
  let mut last_column = 0
  @tokenizer.spans(line, pos => {
    self.read_token(
      line,
      pos,
      pos == 0,
      () => count_columns(line, 0, @tokenizer.whitespace_end(line, 0), 0, tab),
      () => {
        last_column = count_columns(line, last_pos, pos, last_column, tab)
        last_pos = pos
        last_column
      },
      end => {
        let word = line[pos:end].to_owned()
        // Only the Kelvin sign folds from a non-ASCII scalar to an ASCII
        // letter under ECMAScript lowercase and occurs in an FCL block name.
        if word.contains("K") {
          word.replace_all(old="K", new="k").to_lower()
        } else {
          word.to_lower()
        }
      },
    )
  }).collect()
}

///|
/// Tokenize an FCL document into line-relative, scalar-aligned UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@fcl.tokenize("TERM x\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Copy the editor state, sharing the pending alignment of open blocks.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}
