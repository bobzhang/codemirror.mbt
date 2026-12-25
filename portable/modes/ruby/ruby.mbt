///|
let keyword_list : Array[String] = [
  "alias", "and", "BEGIN", "begin", "break", "case", "class", "def", "defined?",
  "do", "else", "elsif", "END", "end", "ensure", "false", "for", "if", "in", "module",
  "next", "not", "or", "redo", "rescue", "retry", "return", "self", "super", "then",
  "true", "undef", "unless", "until", "when", "while", "yield", "nil", "raise", "throw",
  "catch", "fail", "loop", "callcc", "caller", "lambda", "proc", "public", "protected",
  "private", "require", "load", "require_relative", "extend", "autoload", "__END__",
  "__FILE__", "__LINE__", "__dir__",
]

///|
let indent_words : Array[String] = [
  "def", "class", "case", "for", "while", "until", "module", "catch", "loop", "proc",
  "begin",
]

///|
let dedent_words : Array[String] = ["end", "until"]

///|
let keywords : Set[String] = Set::from_array(keyword_list)

///|
let max_keyword : Int32 = keyword_list
  .iter()
  .fold(init=0, (n, k) => n.max(k.length()))

///|
priv struct Ctx {
  prev : Ctx?
  type_ : String
  indented : Int32
}

///|
priv enum Tok {
  Base
  BaseUntilBrace(Int32)
  /// The flag is shared between copies of the state, as the original's
  /// closure variable is.
  BaseOnce(Ref[Bool])
  Quoted(UInt16, String, Bool, Bool)
  HereDoc(String)
  BlockComment
}

///|
struct State {
  indent_unit : Int32
  tokenize : Array[Tok]
  mut indented : Int32
  mut context : Ctx
  mut continued_line : Bool
  mut last_tok : String?
  mut var_list : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    tokenize: [Base],
    indented: 0,
    context: { prev: None, type_: "top", indented: -indent_unit, },
    continued_line: false,
    last_tok: None,
    var_list: false,
  }
}

///|
fn State::top(self : State) -> Tok {
  self.tokenize[self.tokenize.length() - 1]
}

///|
fn State::read_token(
  self : State,
  i : Input,
  indentation : () -> Int32,
  column : () -> Int32,
) -> String? {
  i.punc = None
  if i.pos == i.line_start {
    self.indented = indentation()
  }
  let mut style = self.scan(self.top(), i)
  let punc = i.punc
  let mut token = punc
  let mut indent = false
  let mut dedent = false
  if style == Some("ident") {
    let word = i.current()
    let keyword = if word.length() <= max_keyword {
      Some(word.to_owned())
    } else {
      None
    }
    if self.last_tok == Some(".") {
      style = Some("property")
    } else if keyword is Some(keyword) && keywords.contains(keyword) {
      style = Some("keyword")
      token = Some(keyword)
      if indent_words.contains(keyword) {
        indent = true
      } else if dedent_words.contains(keyword) {
        dedent = true
      } else if keyword is ("if" | "unless") && column() == indentation() {
        indent = true
      } else if keyword == "do" && self.context.indented < self.indented {
        indent = true
      }
    } else if word.get(0) is Some('A'..<='Z') {
      style = Some("tag")
    } else if self.last_tok is Some("def" | "class") || self.var_list {
      style = Some("def")
    } else {
      style = Some("variable")
    }
  }
  if punc is Some(_) || (style is Some(s) && s != "comment") {
    self.last_tok = token
  }
  if punc == Some("|") {
    self.var_list = !self.var_list
  }
  if indent || punc is Some("(" | "[" | "{") {
    self.context = {
      prev: Some(self.context),
      type_: punc.unwrap_or("keyword"),
      indented: self.indented,
    }
  } else if (dedent || punc is Some(")" | "]" | "}")) &&
    self.context.prev is Some(prev) {
    self.context = prev
  }
  if i.pos >= i.line.length() {
    self.continued_line = punc == Some("\\") || style == Some("operator")
  }
  style
}

///|
/// Compute the Ruby mode indentation after the preceding tokens.
pub fn State::indent(self : State, text_after : String) -> Int32? {
  guard self.top() is Base else { return None }
  let ct = self.context
  let closed = match text_after.get(0) {
    Some(']') if ct.type_ == "[" => true
    Some('}') if ct.type_ == "{" => true
    Some(')') if ct.type_ == "(" => true
    _ if ct.type_ == "keyword" => {
      let limit = text_after.length().min(7)
      let end = for i in 0..<limit {
        if !@lexer.ascii_word(text_after[i]) {
          break i
        }
      } nobreak {
        limit
      }
      end <= 6 &&
      text_after[:end]
      is ("end" | "until" | "else" | "elsif" | "when" | "rescue")
    }
    _ => false
  }
  Some(
    ct.indented +
    (if closed { 0 } else { self.indent_unit }) +
    (if self.continued_line { self.indent_unit } else { 0 }),
  )
}

///|
/// Read a line with scalar-aligned UTF-16 offsets, retaining Ruby's lexical and indentation state.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let size = if tab_size == 0 { 8 } else { tab_size }
  let mut indent = 0
  let ws = @tokenizer.whitespace_end(line, 0)
  for n in 0..<ws {
    indent += if line[n] == '\t' { size - indent % size } else { 1 }
  }
  let mut column = 0
  let mut column_offset = 0
  let input : Input = {
    line,
    physical: line[:],
    pos: 0,
    start: 0,
    line_start: 0,
    punc: None,
  }
  let get_column = () => {
    for n in column_offset..<input.start {
      column += if line[n] == '\t' { size - column % size } else { 1 }
    }
    column_offset = input.start
    column
  }
  @lexer.spans_from_code_units(line, pos => {
    input.pos = pos
    input.start = pos
    let style = self.read_token(input, () => indent, get_column)
    (input.pos, style)
  })
}

///|
/// Read one Ruby callback within a possibly bounded physical line, preserving
/// any token prefix already consumed by an embedding language.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  let input : Input = {
    physical: source.physical_view(),
    line: source.text,
    pos: 0,
    start: 0,
    line_start: source.start,
    punc: None,
  }
  (start, pos) => {
    input.start = start
    input.pos = pos
    let style = self.read_token(input, () => source.indentation(), () => {
      @lexer.token_column(source, start)
    })
    (input.pos, style)
  }
}

///|
/// Read a Ruby callback whose token starts at the given local position.
pub fn State::code_unit_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.raw_line_reader(source)
  pos => read(pos, pos)
}

///|
/// Whether a host delimiter can close a Ruby attribute expression.
pub fn State::at_base(self : State) -> Bool {
  self.tokenize.length() == 1
}

///|
/// Whether a delimiter is nested in a Ruby context.
pub fn State::has_parent_context(self : State) -> Bool {
  self.context.prev is Some(_)
}

///|
/// Tokenize a Ruby document into line-relative UTF-16 spans.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line, tab_size~)).collect()
}
