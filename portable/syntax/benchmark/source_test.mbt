// Real MoonBit source from this repository, copied when the benchmark was
// written so the input never changes: the portable MoonBit and Markdown modes
// and the line tokenizer. `bench_test.mbt` repeats it to about 125k lines.

///|
let source : String =
  #|///|
  #|#derive(Eq)
  #|priv enum Phase {
  #|  Code
  #|  Quoted
  #|  LineString
  #|  Interpolation
  #|  Brace
  #|}
  #|
  #|///|
  #|struct State {
  #|  mut phase : Phase
  #|  stack : Array[Phase]
  #|  indents : Array[Int32]
  #|  indent_unit : Int32
  #|  pending : Array[(Int32, String?)]
  #|}
  #|
  #|///|
  #|/// A fresh MoonBit lexer, including nested string interpolation and indentation.
  #|pub fn State::new(indent_unit~ : Int32 = 2) -> State {
  #|  { phase: Code, stack: [], indents: [], indent_unit, pending: [], }
  #|}
  #|
  #|///|
  #|fn State::push(self : State, next : Phase) -> Unit {
  #|  self.stack.push(self.phase)
  #|  self.phase = next
  #|}
  #|
  #|///|
  #|fn ident(c : UInt16) -> Bool {
  #|  c is ('a'..<='z' | 'A'..<='Z' | '_')
  #|}
  #|
  #|///|
  #|fn word_style(word : String) -> String? {
  #|  match word {
  #|    "as"
  #|    | "async"
  #|    | "break"
  #|    | "catch"
  #|    | "const"
  #|    | "continue"
  #|    | "declare"
  #|    | "defer"
  #|    | "derive"
  #|    | "else"
  #|    | "enum"
  #|    | "enumview"
  #|    | "extern"
  #|    | "fn"
  #|    | "fnalias"
  #|    | "for"
  #|    | "guard"
  #|    | "if"
  #|    | "impl"
  #|    | "in"
  #|    | "is"
  #|    | "let"
  #|    | "letrec"
  #|    | "lexmatch"
  #|    | "loop"
  #|    | "match"
  #|    | "mut"
  #|    | "noraise"
  #|    | "nobreak"
  #|    | "priv"
  #|    | "pub"
  #|    | "raise"
  #|    | "readonly"
  #|    | "return"
  #|    | "struct"
  #|    | "suberror"
  #|    | "test"
  #|    | "trait"
  #|    | "traitalias"
  #|    | "try"
  #|    | "type"
  #|    | "typealias"
  #|    | "using"
  #|    | "where"
  #|    | "while"
  #|    | "with" => Some("keyword")
  #|    "Int"
  #|    | "Int8"
  #|    | "Int16"
  #|    | "Int64"
  #|    | "UInt"
  #|    | "UInt8"
  #|    | "UInt16"
  #|    | "UInt64"
  #|    | "Byte"
  #|    | "Bool"
  #|    | "Char"
  #|    | "Double"
  #|    | "Float"
  #|    | "String"
  #|    | "StringView"
  #|    | "Bytes"
  #|    | "BytesView"
  #|    | "Unit"
  #|    | "Array"
  #|    | "ArrayView"
  #|    | "FixedArray"
  #|    | "ReadOnlyArray"
  #|    | "Map"
  #|    | "Set"
  #|    | "Option"
  #|    | "Result"
  #|    | "Ref"
  #|    | "Iter"
  #|    | "Iter2"
  #|    | "Json"
  #|    | "BigInt"
  #|    | "Error"
  #|    | "Self" => Some("atom")
  #|    "true" | "false" | "Some" | "None" | "Ok" | "Err" | "self" =>
  #|      Some("builtin")
  #|    _ => None
  #|  }
  #|}
  #|
  #|///|
  #|fn hex(c : UInt16) -> Bool {
  #|  c is ('0'..<='9' | 'A'..<='F' | 'a'..<='f')
  #|}
  #|
  #|///|
  #|fn char_end(line : String, quote : Int32) -> Int32? {
  #|  let first = quote + 1
  #|  guard line.get(first) is Some(c) else { return None }
  #|  let slash = ('\\' : UInt16)
  #|  let end = if c != slash {
  #|    if c == '\'' {
  #|      return None
  #|    }
  #|    first + 1
  #|  } else {
  #|    let from = first + 2
  #|    match line.get(first + 1) {
  #|      Some('n' | 't' | 'r' | 'b' | '\'' | '"' | '\\' | '0') => from
  #|      Some('u') if line.get(from) == Some('{') => {
  #|        let close = @lexer.take_while(line, from + 1, hex)
  #|        guard close > from + 1 && line.get(close) == Some('}') else {
  #|          return None
  #|        }
  #|        close + 1
  #|      }
  #|      Some('o' | 'x' | 'u' as kind) => {
  #|        let size = match kind {
  #|          'o' => 3
  #|          'x' => 2
  #|          _ => 4
  #|        }
  #|        for i in from..<(from + size) {
  #|          guard line.get(i) is Some(n) &&
  #|            (if kind == 'o' { n is ('0'..<='7') } else { hex(n) }) else {
  #|            return None
  #|          }
  #|        }
  #|        from + size
  #|      }
  #|      _ => return None
  #|    }
  #|  }
  #|  if line.get(end) == Some('\'') {
  #|    Some(end + 1)
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn digit(c : UInt16) -> Bool {
  #|  c is ('0'..<='9') || c == '_'
  #|}
  #|
  #|///|
  #|fn number_end(line : String, pos : Int32) -> Int32 {
  #|  let base = if line[pos] == '0' {
  #|    match line.get(pos + 1) {
  #|      Some('x' | 'X') => Some(c => hex(c) || c == '_')
  #|      Some('o' | 'O') => Some(c => c is ('0'..<='7' | '_'))
  #|      Some('b' | 'B') => Some(c => c is ('0' | '1' | '_'))
  #|      _ => None
  #|    }
  #|  } else {
  #|    None
  #|  }
  #|  let radix_end = base
  #|    .map(f => @lexer.take_while(line, pos + 2, f))
  #|    .unwrap_or(0)
  #|  let end = if radix_end > pos + 2 {
  #|    radix_end
  #|  } else {
  #|    let digits = @lexer.take_while(line, pos + 1, digit)
  #|    let fraction = if line.get(digits) == Some('.') &&
  #|      line.get(digits + 1) != Some('.') {
  #|      @lexer.take_while(line, digits + 1, digit)
  #|    } else {
  #|      digits
  #|    }
  #|    if line.get(fraction) is Some('E' | 'e') {
  #|      let first = if line.get(fraction + 1) is Some('+' | '-') {
  #|        fraction + 2
  #|      } else {
  #|        fraction + 1
  #|      }
  #|      let e = @lexer.take_while(line, first, digit)
  #|      if e > first {
  #|        e
  #|      } else {
  #|        fraction
  #|      }
  #|    } else {
  #|      fraction
  #|    }
  #|  }
  #|  match line.get(end) {
  #|    Some('U') if line.get(end + 1) == Some('L') => end + 2
  #|    Some('U' | 'L' | 'N' | 'F') => end + 1
  #|    _ => end
  #|  }
  #|}
  #|
  #|///|
  #|fn generic_tail(line : String, open : Int32) -> (Int32, Int32)? {
  #|  let rest = line.unsafe_view(start=open + 1, end=line.length())
  #|  guard rest.find_code_unit(']') is Some(index) else { return None }
  #|  let end = open + index + 2
  #|  Some((end, @tokenizer.whitespace_end(line, end)))
  #|}
  #|
  #|///|
  #|fn State::definition(
  #|  self : State,
  #|  line : String,
  #|  end : Int32,
  #|  word : String,
  #|  generic : (Int32) -> (Int32, Int32)?,
  #|) -> Bool {
  #|  let function = word == "fn"
  #|  let binding = word == "let"
  #|  let type_def = word
  #|    is ("struct"
  #|    | "enum"
  #|    | "trait"
  #|    | "type"
  #|    | "suberror"
  #|    | "typealias"
  #|    | "traitalias")
  #|  guard function || binding || type_def else { return false }
  #|  let (generic_end, first) = if function && line.get(end) == Some('[') {
  #|    guard generic(end) is Some(tail) else { return false }
  #|    tail
  #|  } else {
  #|    (end, @tokenizer.whitespace_end(line, end))
  #|  }
  #|  guard first > generic_end &&
  #|    line.get(first) is Some(initial) &&
  #|    ident(initial) else {
  #|    return false
  #|  }
  #|  if type_def && !(initial is ('A'..<='Z')) {
  #|    return false
  #|  }
  #|  let name_end = @lexer.take_while(line, first + 1, @lexer.ascii_word)
  #|  let prefix_end = if function &&
  #|    initial is ('A'..<='Z') &&
  #|    line.get(name_end) == Some(':') &&
  #|    line.get(name_end + 1) == Some(':') &&
  #|    line.get(name_end + 2) is Some(c) &&
  #|    ident(c) {
  #|    name_end + 2
  #|  } else if binding && line.unsafe_view(start=first, end=name_end) == "mut" {
  #|    let name = @tokenizer.whitespace_end(line, name_end)
  #|    if name > name_end && line.get(name) is Some(c) && ident(c) {
  #|      name
  #|    } else {
  #|      first
  #|    }
  #|  } else {
  #|    first
  #|  }
  #|  if generic_end > end {
  #|    self.pending.push((generic_end - end, None))
  #|  }
  #|  self.pending.push((first - generic_end, None))
  #|  if prefix_end > first {
  #|    self.pending.push(
  #|      (
  #|        prefix_end - first,
  #|        Some(if function { "variable-3" } else { "keyword" }),
  #|      ),
  #|    )
  #|  }
  #|  let name_limit = if prefix_end == first {
  #|    name_end
  #|  } else {
  #|    @lexer.take_while(line, prefix_end + 1, @lexer.ascii_word)
  #|  }
  #|  self.pending.push((name_limit - prefix_end, Some("def")))
  #|  true
  #|}
  #|
  #|///|
  #|fn operator(c : UInt16) -> Bool {
  #|  c is ('-' | '+' | '*' | '/' | '%' | '=' | '<' | '>' | '!' | '&' | '|' | '^')
  #|}
  #|
  #|///|
  #|fn dot(c : UInt16) -> Bool {
  #|  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
  #|}
  #|
  #|///|
  #|fn State::code(
  #|  self : State,
  #|  line : String,
  #|  pos : Int32,
  #|  indent : () -> Int32,
  #|  generic : (Int32) -> (Int32, Int32)?,
  #|) -> (Int32, String?) {
  #|  let c = line[pos]
  #|  let next = line.get(pos + 1)
  #|  if self.phase is (Interpolation | Brace) {
  #|    if c == '{' {
  #|      self.push(Brace)
  #|      return (pos + 1, None)
  #|    }
  #|    if c == '}' {
  #|      let style = if self.phase == Interpolation {
  #|        Some("string-2")
  #|      } else {
  #|        None
  #|      }
  #|      self.phase = self.stack.pop().unwrap()
  #|      return (pos + 1, style)
  #|    }
  #|  }
  #|  if (c == '/' && next == Some('/')) || (c == '#' && next == Some('|')) {
  #|    return (
  #|      @lexer.take_while(line, pos + 2, dot),
  #|      Some(if c == '/' { "comment" } else { "string" }),
  #|    )
  #|  }
  #|  if c == '$' && next == Some('|') {
  #|    self.push(LineString)
  #|    return (pos + 2, Some("string"))
  #|  }
  #|  if c == '"' || (c == 'b' && next == Some('"')) {
  #|    self.push(Quoted)
  #|    return (pos + (if c == 'b' { 2 } else { 1 }), Some("string"))
  #|  }
  #|  if c == '\'' || (c == 'b' && next == Some('\'')) {
  #|    if char_end(line, pos + (if c == 'b' { 1 } else { 0 })) is Some(end) {
  #|      return (end, Some("string-2"))
  #|    }
  #|  }
  #|  if (c == '#' || c == '@') && next is Some(n) && ident(n) {
  #|    let extra : UInt16 = if c == '#' { '.' } else { '/' }
  #|    return (
  #|      @lexer.take_while(line, pos + 2, k => @lexer.ascii_word(k) || k == extra),
  #|      Some("meta"),
  #|    )
  #|  }
  #|  if c is ('0'..<='9') {
  #|    return (number_end(line, pos), Some("number"))
  #|  }
  #|  if ident(c) {
  #|    let end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
  #|    let word = line.unsafe_view(start=pos, end~).to_owned()
  #|    if self.definition(line, end, word, generic) {
  #|      return (end, Some("keyword"))
  #|    }
  #|    if word_style(word) is Some(style) {
  #|      return (end, Some(style))
  #|    }
  #|    if line.get(end) is Some('~' | '?') &&
  #|      !(line.get(end + 1) is Some('=' | '?')) {
  #|      return (end + 1, Some("attribute"))
  #|    }
  #|    return (
  #|      end,
  #|      Some(if c is ('A'..<='Z') { "variable-3" } else { "variable" }),
  #|    )
  #|  }
  #|  if c == '.' && next == Some('.') {
  #|    return (
  #|      if line.get(pos + 2) is Some('<' | '=') {
  #|        pos + 3
  #|      } else {
  #|        pos + 2
  #|      },
  #|      Some("operator"),
  #|    )
  #|  }
  #|  if c is ('-' | '=' | '|') && next == Some('>') {
  #|    return (pos + 2, Some("operator"))
  #|  }
  #|  if operator(c) {
  #|    return (@lexer.take_while(line, pos + 1, operator), Some("operator"))
  #|  }
  #|  if self.phase == Code {
  #|    if c is ('{' | '[' | '(') {
  #|      self.indents.push(indent() + self.indent_unit)
  #|    } else if c is ('}' | ']' | ')') {
  #|      ignore(self.indents.pop())
  #|    }
  #|  }
  #|  (pos + 1, None)
  #|}
  #|
  #|///|
  #|fn State::read(
  #|  self : State,
  #|  line : String,
  #|  offset : Int32,
  #|  sol : Bool,
  #|  indent : () -> Int32,
  #|  generic : (Int32) -> (Int32, Int32)?,
  #|) -> (Int32, String?) {
  #|  if !self.pending.is_empty() {
  #|    let (n, style) = self.pending.remove(0)
  #|    return (offset + n, style)
  #|  }
  #|  if self.phase is (Quoted | LineString) && sol {
  #|    self.phase = self.stack.pop().unwrap()
  #|    return (offset, None)
  #|  }
  #|  let pos = if offset < 0 {
  #|    (line.length() + offset).max(0)
  #|  } else {
  #|    offset.min(line.length())
  #|  }
  #|  guard pos < line.length() else {
  #|    return (if offset < line.length() { offset + 1 } else { offset }, None)
  #|  }
  #|  let (end, style) = match self.phase {
  #|    Code | Interpolation | Brace => self.code(line, pos, indent, generic)
  #|    Quoted | LineString => {
  #|      let c = line[pos]
  #|      if c == '\\' && line.get(pos + 1) == Some('{') {
  #|        self.push(Interpolation)
  #|        (pos + 2, Some("string-2"))
  #|      } else if self.phase == LineString {
  #|        let n = line.unsafe_view(start=pos, end=line.length()).find("\\{")
  #|        (n.map(i => pos + i).unwrap_or(line.length()), Some("string"))
  #|      } else if c == '"' {
  #|        self.phase = self.stack.pop().unwrap()
  #|        (pos + 1, Some("string"))
  #|      } else if c == '\\' {
  #|        (
  #|          if line.get(pos + 1) is Some(next) && dot(next) {
  #|            pos + 2
  #|          } else {
  #|            pos + 1
  #|          },
  #|          Some("string-2"),
  #|        )
  #|      } else {
  #|        (
  #|          @lexer.take_while(line, pos, c => c != '"' && c != '\\'),
  #|          Some("string"),
  #|        )
  #|      }
  #|    }
  #|  }
  #|  (offset + (end - pos), style)
  #|}
  #|
  #|///|
  #|pub fn State::indent(self : State, after : String) -> Int32? {
  #|  if self.phase is (Quoted | LineString) {
  #|    return None
  #|  }
  #|  let mut depth = self.indents.length()
  #|  if self.phase == Code {
  #|    for i = 0; i < after.length() && depth > 0; i = i + 1 {
  #|      if !(after[i] is (')' | ']' | '}')) {
  #|        break
  #|      }
  #|      depth -= 1
  #|    }
  #|  }
  #|  Some(self.indents.get(depth - 1).unwrap_or(0))
  #|}
  #|
  #|///|
  #|/// Read a physical line with complete scalar boundaries and UTF-16 offsets.
  #|pub fn State::tokenize_line(
  #|  self : State,
  #|  line : String,
  #|  tab_size~ : Int32 = 8,
  #|) -> Array[@tokenizer.Span] {
  #|  let source = @tokenizer.Line::new(line, tab_size~)
  #|  let mut checked_until = 0
  #|  let mut tail : (Int32, Int32)? = None
  #|  let generic = open => {
  #|    // Token offsets advance monotonically in an immutable physical line.
  #|    // Every opener before this closing bracket shares the same suffix.
  #|    if open >= checked_until {
  #|      tail = generic_tail(line, open)
  #|      checked_until = tail.map(pair => pair.0).unwrap_or(line.length())
  #|    }
  #|    tail
  #|  }
  #|  @lexer.spans_from_code_units(line, pos => {
  #|    let first = self.read(
  #|      line,
  #|      pos,
  #|      pos == 0,
  #|      () => source.indentation(),
  #|      generic,
  #|    )
  #|    if first.0 == pos {
  #|      self.read(line, pos, pos == 0, () => source.indentation(), generic)
  #|    } else {
  #|      first
  #|    }
  #|  })
  #|}
  #|
  #|///|
  #|pub fn tokenize(
  #|  text : String,
  #|  tab_size~ : Int32 = 8,
  #|) -> Array[Array[@tokenizer.Span]] {
  #|  let state = State::new()
  #|  @tokenizer.lines(text)
  #|  .map(line => state.tokenize_line(line, tab_size~))
  #|  .collect()
  #|}
  #|
  #|///|
  #|fn Phase::name(self : Phase) -> String {
  #|  match self {
  #|    Code => "start"
  #|    Quoted => "string"
  #|    LineString => "line_string"
  #|    Interpolation => "interp"
  #|    Brace => "brace"
  #|  }
  #|}
  #|
  #|///|
  #|pub fn State::copy(self : State) -> State {
  #|  {
  #|    ..self,
  #|    stack: self.stack.copy(),
  #|    indents: self.indents.copy(),
  #|    pending: self.pending.copy(),
  #|  }
  #|}
  #|
  #|///|
  #|pub fn State::phase_name(self : State) -> String {
  #|  self.phase.name()
  #|}
  #|
  #|///|
  #|pub fn State::phase_stack(self : State) -> Iter[String] {
  #|  self.stack.iter().map(p => p.name())
  #|}
  #|
  #|///|
  #|pub fn State::indent_levels(self : State) -> Iter[Int32] {
  #|  self.indents.iter()
  #|}
  #|
  #|///|
  #|pub fn State::read_token(
  #|  self : State,
  #|  line : String,
  #|  pos : Int32,
  #|  sol : Bool,
  #|  indent : () -> Int32,
  #|) -> (Int32, String?) {
  #|  self.read(line, pos, sol, indent, open => generic_tail(line, open))
  #|}
  #|
  #|///|
  #|priv struct Conf[T] {
  #|  start_html : () -> T
  #|  start_fence : (String) -> T?
  #|  html_ended : (T) -> Bool
  #|  html_mode_missing : Bool
  #|  highlight_formatting : Bool
  #|  max_blockquote_depth : Int32
  #|  task_lists : Bool
  #|  strikethrough : Bool
  #|  emoji : Bool
  #|  fenced_code_block_highlighting : Bool
  #|  fenced_code_block_default_mode : String
  #|  xml : Bool
  #|  token_types : Map[String, String]
  #|  allow_atx_without_space : Bool
  #|}
  #|
  #|///|
  #|fn[T] Conf::tt(self : Conf[T], name : String) -> String {
  #|  self.token_types.get(name).unwrap_or(name)
  #|}
  #|
  #|///|
  #|#derive(Eq)
  #|priv enum Fn {
  #|  BlockNormal
  #|  HtmlBlock
  #|  Local
  #|  InlineNormal
  #|  LinkInline
  #|  LinkHref
  #|  LinkHrefInside(String)
  #|  FootnoteLink
  #|  FootnoteLinkInside
  #|  FootnoteUrl
  #|}
  #|
  #|///|
  #|/// The JS `state.list`: false, null or true.
  #|#derive(Eq)
  #|priv enum ListFlag {
  #|  No
  #|  Nul
  #|  Yes
  #|}
  #|
  #|///|
  #|priv struct LineInfo {
  #|  is_blank : (() -> Bool)?
  #|  mut header : Bool
  #|  mut hr : Bool
  #|  mut fenced_code_end : Bool
  #|}
  #|
  #|///|
  #|priv struct MdState[T] {
  #|  conf : Conf[T]
  #|  mut f : Fn
  #|  mut prev_line : LineInfo
  #|  mut this_line : LineInfo
  #|  mut block : Fn
  #|  mut html_state : T?
  #|  mut indentation : Int32
  #|  mut local_state : T?
  #|  mut inline : Fn
  #|  mut formatting : Array[String]?
  #|  mut link_text : Bool
  #|  mut link_href : Bool
  #|  mut link_title : Bool
  #|  mut code : Int32
  #|  mut em : String?
  #|  mut strong : String?
  #|  mut header : Int32
  #|  mut setext : Int32
  #|  mut hr : Bool
  #|  mut task_list : Bool
  #|  mut task_open : Bool
  #|  mut task_closed : Bool
  #|  mut list : ListFlag
  #|  list_stack : Array[Int32]
  #|  mut quote : Int32
  #|  mut indented_code : Bool
  #|  mut trailing_space : Int32
  #|  mut trailing_space_new_line : Bool
  #|  mut strikethrough : Bool
  #|  mut emoji : Bool
  #|  mut image : Bool
  #|  mut image_alt_text : Bool
  #|  mut image_marker : Bool
  #|  mut md_inside : Bool
  #|  mut fence : String?
  #|  mut indentation_diff : Int32?
  #|}
  #|
  #|///|
  #|fn line_is_empty(line : LineInfo) -> Bool {
  #|  match line.is_blank {
  #|    None => true
  #|    Some(check) => check()
  #|  }
  #|}
  #|
  #|///|
  #|fn new_line_info(is_blank : (() -> Bool)?) -> LineInfo {
  #|  { is_blank, header: false, hr: false, fenced_code_end: false, }
  #|}
  #|
  #|///|
  #|fn[T] switch_inline(stream : Cursor[T], st : MdState[T], f : Fn) -> String? {
  #|  st.f = f
  #|  st.inline = f
  #|  run_fn(f, stream, st)
  #|}
  #|
  #|///|
  #|fn[T] switch_block(stream : Cursor[T], st : MdState[T], f : Fn) -> String? {
  #|  st.f = f
  #|  st.block = f
  #|  run_fn(f, stream, st)
  #|}
  #|
  #|///|
  #|fn[T] run_fn(f : Fn, stream : Cursor[T], st : MdState[T]) -> String? {
  #|  match f {
  #|    BlockNormal => block_normal(stream, st)
  #|    HtmlBlock => html_block(stream, st)
  #|    Local => local_block(stream, st)
  #|    InlineNormal => inline_normal(stream, st)
  #|    LinkInline => link_inline(stream, st)
  #|    LinkHref => link_href(stream, st)
  #|    LinkHrefInside(end) => link_href_inside(end, stream, st)
  #|    FootnoteLink => footnote_link(stream, st)
  #|    FootnoteLinkInside => footnote_link_inside(stream, st)
  #|    FootnoteUrl => footnote_url(stream, st)
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] blank_line(st : MdState[T]) -> String? {
  #|  // Reset linkTitle state
  #|  st.link_title = false
  #|  st.link_href = false
  #|  st.link_text = false
  #|  // Reset EM state
  #|  st.em = None
  #|  // Reset STRONG state
  #|  st.strong = None
  #|  // Reset strikethrough state
  #|  st.strikethrough = false
  #|  // Reset state.quote
  #|  st.quote = 0
  #|  // Reset state.indentedCode
  #|  st.indented_code = false
  #|  if st.f == HtmlBlock {
  #|    let exit = st.conf.html_mode_missing ||
  #|      (match st.html_state {
  #|        Some(h) => (st.conf.html_ended)(h)
  #|        None => false
  #|      })
  #|    if exit {
  #|      st.f = InlineNormal
  #|      st.block = BlockNormal
  #|      st.html_state = None
  #|    }
  #|  }
  #|  // Reset state.trailingSpace
  #|  st.trailing_space = 0
  #|  st.trailing_space_new_line = false
  #|  // Mark this line as blank
  #|  st.prev_line = st.this_line
  #|  st.this_line = new_line_info(None)
  #|  None
  #|}
  #|
  #|///|
  #|fn[T] block_normal(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  let conf = st.conf
  #|  let first_token_on_line = stream.column() == st.indentation
  #|  let prev_line_is_empty = line_is_empty(st.prev_line)
  #|  let prev_line_is_indented_code = st.indented_code
  #|  let prev_line_is_hr = st.prev_line.hr
  #|  let prev_line_is_list = st.list != No
  #|  let max_non_code_indentation = st.list_stack.last().unwrap_or(0) + 3
  #|  st.indented_code = false
  #|  let line_indentation = st.indentation
  #|  // compute once per line (on first token)
  #|  if st.indentation_diff is None {
  #|    st.indentation_diff = Some(st.indentation)
  #|    if prev_line_is_list {
  #|      st.list = Nul
  #|      // While this list item's marker's indentation is less than the deepest
  #|      // list item's content's indentation, pop the deepest list item
  #|      // indentation off the stack, and update block indentation state
  #|      while st.list_stack.length() > 0 && line_indentation < lst(st.list_stack) {
  #|        st.list_stack.pop() |> ignore
  #|        if st.list_stack.length() > 0 {
  #|          st.indentation = lst(st.list_stack)
  #|          // less than the first list's indent -> the line is no longer a list
  #|        } else {
  #|          st.list = No
  #|        }
  #|      }
  #|      if st.list != No {
  #|        st.indentation_diff = Some(
  #|          line_indentation - st.list_stack.last().unwrap_or(0),
  #|        )
  #|      }
  #|    }
  #|  }
  #|  // not comprehensive (currently only for setext detection purposes)
  #|  let allows_inline_continuation = !prev_line_is_empty &&
  #|    !prev_line_is_hr &&
  #|    !st.prev_line.header &&
  #|    (!prev_line_is_list || !prev_line_is_indented_code) &&
  #|    !st.prev_line.fenced_code_end
  #|  let is_hr = (st.list == No || prev_line_is_hr || prev_line_is_empty) &&
  #|    st.indentation <= max_non_code_indentation &&
  #|    stream.horizontal_rule()
  #|  let idiff = st.indentation_diff.unwrap_or(-1)
  #|  if idiff >= 4 &&
  #|    (
  #|      prev_line_is_indented_code ||
  #|      st.prev_line.fenced_code_end ||
  #|      st.prev_line.header ||
  #|      prev_line_is_empty
  #|    ) {
  #|    stream.skip_to_end()
  #|    st.indented_code = true
  #|    return Some(conf.tt("code"))
  #|  } else if stream.eat_space() {
  #|    return None
  #|  }
  #|  if first_token_on_line && st.indentation <= max_non_code_indentation {
  #|    // The original consumes the marker even when its level exceeds six.
  #|    if stream.heading(conf.allow_atx_without_space) is Some(level) && level <= 6 {
  #|      st.quote = 0
  #|      st.header = level
  #|      st.this_line.header = true
  #|      if conf.highlight_formatting {
  #|        st.formatting = Some(["header"])
  #|      }
  #|      st.f = st.inline
  #|      return get_type(st)
  #|    }
  #|  }
  #|  if st.indentation <= max_non_code_indentation && stream.eat(">") is Some(_) {
  #|    st.quote = if first_token_on_line { 1 } else { st.quote + 1 }
  #|    if conf.highlight_formatting {
  #|      st.formatting = Some(["quote"])
  #|    }
  #|    ignore(stream.eat_space())
  #|    return get_type(st)
  #|  }
  #|  if !is_hr &&
  #|    st.setext == 0 &&
  #|    first_token_on_line &&
  #|    st.indentation <= max_non_code_indentation {
  #|    match stream.list_marker() {
  #|      Some(list_type) => {
  #|        st.indentation = line_indentation + stream.current().length()
  #|        st.list = Yes
  #|        st.quote = 0
  #|        // Add this list item's content's indentation to the stack
  #|        st.list_stack.push(st.indentation)
  #|        // Reset inline styles which shouldn't propagate across list items
  #|        st.em = None
  #|        st.strong = None
  #|        st.code = 0
  #|        st.strikethrough = false
  #|        if conf.task_lists && stream.task(false) is Some(_) {
  #|          st.task_list = true
  #|        }
  #|        st.f = st.inline
  #|        if conf.highlight_formatting {
  #|          st.formatting = Some(["list", "list-" + list_type])
  #|        }
  #|        return get_type(st)
  #|      }
  #|      None => ()
  #|    }
  #|  }
  #|  if first_token_on_line && st.indentation <= max_non_code_indentation {
  #|    match stream.open_fence() {
  #|      Some((marker, lang)) => {
  #|        st.quote = 0
  #|        st.fence = Some(marker)
  #|        // try switching mode
  #|        st.local_state = if conf.fenced_code_block_highlighting {
  #|          (conf.start_fence)(
  #|            if lang == "" {
  #|              conf.fenced_code_block_default_mode
  #|            } else {
  #|              lang
  #|            },
  #|          )
  #|        } else {
  #|          None
  #|        }
  #|        st.f = Local
  #|        st.block = Local
  #|        if conf.highlight_formatting {
  #|          st.formatting = Some(["code-block"])
  #|        }
  #|        st.code = -1
  #|        return get_type(st)
  #|      }
  #|      None => ()
  #|    }
  #|  }
  #|  // SETEXT has lowest block-scope precedence after HR, so check it after the
  #|  // others (code, blockquote, list...)
  #|  let setext_match = if st.setext != 0 {
  #|    None
  #|  } else if (!allows_inline_continuation || !prev_line_is_list) &&
  #|    st.quote == 0 &&
  #|    st.list == No &&
  #|    st.code == 0 &&
  #|    !is_hr &&
  #|    !(stream.has_link_definition)() {
  #|    (stream.next_heading)()
  #|  } else {
  #|    None
  #|  }
  #|  if st.setext != 0 || setext_match is Some(_) {
  #|    if st.setext == 0 {
  #|      st.header = setext_match.unwrap()
  #|      st.setext = st.header
  #|    } else {
  #|      st.header = st.setext
  #|      // has no effect on type so we can reset it now
  #|      st.setext = 0
  #|      stream.skip_to_end()
  #|      if conf.highlight_formatting {
  #|        st.formatting = Some(["header"])
  #|      }
  #|    }
  #|    st.this_line.header = true
  #|    st.f = st.inline
  #|    return get_type(st)
  #|  } else if is_hr {
  #|    stream.skip_to_end()
  #|    st.hr = true
  #|    st.this_line.hr = true
  #|    return Some(conf.tt("hr"))
  #|  } else if stream.peek() == Some("[") {
  #|    return switch_inline(stream, st, FootnoteLink)
  #|  }
  #|  switch_inline(stream, st, st.inline)
  #|}
  #|
  #|///|
  #|fn lst(a : Array[Int32]) -> Int32 {
  #|  a[a.length() - 1]
  #|}
  #|
  #|///|
  #|fn[T] html_block(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  let conf = st.conf
  #|  let html_state = st.html_state.unwrap()
  #|  let style = stream.read_child(html_state)
  #|  if !conf.html_mode_missing {
  #|    if (conf.html_ended)(html_state) ||
  #|      (st.md_inside && stream.current().contains(">")) {
  #|      st.f = InlineNormal
  #|      st.block = BlockNormal
  #|      st.html_state = None
  #|    }
  #|  }
  #|  style
  #|}
  #|
  #|///|
  #|fn[T] MdState::leave_fence(self : MdState[T]) -> Unit {
  #|  self.local_state = None
  #|  self.block = BlockNormal
  #|  self.f = InlineNormal
  #|  self.fence = None
  #|  self.code = 0
  #|  self.this_line.fenced_code_end = true
  #|}
  #|
  #|///|
  #|fn[T] local_block(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  if st.indentation < st.list_stack.last().unwrap_or(0) {
  #|    if st.conf.highlight_formatting {
  #|      st.formatting = Some(["code-block"])
  #|    }
  #|    st.leave_fence()
  #|    return switch_block(stream, st, BlockNormal)
  #|  }
  #|  match st.local_state {
  #|    Some(ls) => stream.read_child(ls)
  #|    _ => {
  #|      stream.skip_to_end()
  #|      Some(st.conf.tt("code"))
  #|    }
  #|  }
  #|}
  #|
  #|///|
  #|/// Compute the style for the current inline state.
  #|fn[T] get_type(st : MdState[T]) -> String? {
  #|  let conf = st.conf
  #|  let styles : Array[String] = []
  #|  match st.formatting {
  #|    Some(formatting) => {
  #|      styles.push(conf.tt("formatting"))
  #|      for f in formatting {
  #|        styles.push(conf.tt("formatting") + "-" + f)
  #|        if f == "header" {
  #|          styles.push(
  #|            conf.tt("formatting") + "-" + f + "-" + st.header.to_string(),
  #|          )
  #|        }
  #|        // Add `formatting-quote` and `formatting-quote-#` for blockquotes.
  #|        // Add `error` instead if the maximum blockquote nesting depth is
  #|        // passed
  #|        if f == "quote" {
  #|          if conf.max_blockquote_depth == 0 ||
  #|            conf.max_blockquote_depth >= st.quote {
  #|            styles.push(
  #|              conf.tt("formatting") + "-" + f + "-" + st.quote.to_string(),
  #|            )
  #|          } else {
  #|            styles.push("error")
  #|          }
  #|        }
  #|      }
  #|    }
  #|    None => ()
  #|  }
  #|  if st.task_open {
  #|    styles.push("meta")
  #|    return Some(styles.join(" "))
  #|  }
  #|  if st.task_closed {
  #|    styles.push("property")
  #|    return Some(styles.join(" "))
  #|  }
  #|  if st.link_href {
  #|    styles.push(conf.tt("linkHref"))
  #|    styles.push("url")
  #|  } else {
  #|    // Only apply inline styles to non-url text
  #|    if st.strong is Some(_) {
  #|      styles.push(conf.tt("strong"))
  #|    }
  #|    if st.em is Some(_) {
  #|      styles.push(conf.tt("em"))
  #|    }
  #|    if st.strikethrough {
  #|      styles.push(conf.tt("strikethrough"))
  #|    }
  #|    if st.emoji {
  #|      styles.push(conf.tt("emoji"))
  #|    }
  #|    if st.link_text {
  #|      styles.push(conf.tt("linkText"))
  #|    }
  #|    if st.code != 0 {
  #|      styles.push(conf.tt("code"))
  #|    }
  #|    if st.image {
  #|      styles.push(conf.tt("image"))
  #|    }
  #|    if st.image_alt_text {
  #|      styles.push(conf.tt("imageAltText"))
  #|      styles.push("link")
  #|    }
  #|    if st.image_marker {
  #|      styles.push(conf.tt("imageMarker"))
  #|    }
  #|  }
  #|  if st.header != 0 {
  #|    styles.push(conf.tt("header"))
  #|    styles.push(conf.tt("header") + "-" + st.header.to_string())
  #|  }
  #|  if st.quote != 0 {
  #|    styles.push(conf.tt("quote"))
  #|    // Add `quote-#` where the maximum for `#` is modeCfg.maxBlockquoteDepth
  #|    if conf.max_blockquote_depth == 0 || conf.max_blockquote_depth >= st.quote {
  #|      styles.push(conf.tt("quote") + "-" + st.quote.to_string())
  #|    } else {
  #|      styles.push(
  #|        conf.tt("quote") + "-" + conf.max_blockquote_depth.to_string(),
  #|      )
  #|    }
  #|  }
  #|  if st.list != No {
  #|    let list_mod = (st.list_stack.length() - 1) % 3
  #|    if list_mod == 0 {
  #|      styles.push(conf.tt("list1"))
  #|    } else if list_mod == 1 || list_mod == -1 {
  #|      // (-1 % 3 is -1 in JS, which is truthy but not 1: falls to list3)
  #|      styles.push(
  #|        if list_mod == 1 {
  #|          conf.tt("list2")
  #|        } else {
  #|          conf.tt("list3")
  #|        },
  #|      )
  #|    } else {
  #|      styles.push(conf.tt("list3"))
  #|    }
  #|  }
  #|  if st.trailing_space_new_line {
  #|    styles.push("trailing-space-new-line")
  #|  } else if st.trailing_space != 0 {
  #|    styles.push(
  #|      "trailing-space-" + (if st.trailing_space % 2 != 0 { "a" } else { "b" }),
  #|    )
  #|  }
  #|  if styles.length() > 0 {
  #|    Some(styles.join(" "))
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] handle_text(stream : Cursor[T], st : MdState[T]) -> String?? {
  #|  if stream.eat_text() {
  #|    Some(get_type(st))
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] set_formatting(st : MdState[T], f : String) -> Unit {
  #|  if st.conf.highlight_formatting {
  #|    st.formatting = Some([f])
  #|  }
  #|}
  #|
  #|///|
  #|fn with_space(t : String?) -> String {
  #|  match t {
  #|    Some(s) if s != "" => s + " "
  #|    _ => ""
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] inline_normal(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  let conf = st.conf
  #|  match handle_text(stream, st) {
  #|    Some(style) => return style
  #|    None => ()
  #|  }
  #|  if st.list == Yes {
  #|    // List marker (*, +, -, 1., etc)
  #|    st.list = Nul
  #|    return get_type(st)
  #|  }
  #|  if st.task_list {
  #|    let task_open = match stream.task(true) {
  #|      Some(open) => open
  #|      None => false
  #|    }
  #|    if task_open {
  #|      st.task_open = true
  #|    } else {
  #|      st.task_closed = true
  #|    }
  #|    set_formatting(st, "task")
  #|    st.task_list = false
  #|    return get_type(st)
  #|  }
  #|  st.task_open = false
  #|  st.task_closed = false
  #|  if st.header != 0 && stream.matches(only_hashes_re) {
  #|    set_formatting(st, "header")
  #|    return get_type(st)
  #|  }
  #|  let ch = stream.next().unwrap_or("")
  #|  // Matches link titles present on next line
  #|  if st.link_title {
  #|    st.link_title = false
  #|    if stream.continued_title(if ch == "(" { ")" } else { ch }) {
  #|      return Some(conf.tt("linkHref"))
  #|    }
  #|  }
  #|  // If this block is changed, it may need to be updated in GFM mode
  #|  if ch == "`" {
  #|    let previous_formatting = st.formatting
  #|    set_formatting(st, "code")
  #|    ignore(stream.eat_while("`"))
  #|    let count = stream.current().length()
  #|    if st.code == 0 && (st.quote == 0 || count == 1) {
  #|      st.code = count
  #|      return get_type(st)
  #|    } else if count == st.code {
  #|      // Must be exact
  #|      let t = get_type(st)
  #|      st.code = 0
  #|      return t
  #|    } else {
  #|      st.formatting = previous_formatting
  #|      return get_type(st)
  #|    }
  #|  } else if st.code != 0 {
  #|    return get_type(st)
  #|  }
  #|  if ch == "\\" {
  #|    ignore(stream.next())
  #|    if conf.highlight_formatting {
  #|      let ty = get_type(st)
  #|      let formatting_escape = conf.tt("formatting") + "-escape"
  #|      return Some(
  #|        match ty {
  #|          Some(t) => t + " " + formatting_escape
  #|          None => formatting_escape
  #|        },
  #|      )
  #|    }
  #|  }
  #|  if ch == "!" && stream.image_label(false) {
  #|    st.image_marker = true
  #|    st.image = true
  #|    set_formatting(st, "image")
  #|    return get_type(st)
  #|  }
  #|  if ch == "[" && st.image_marker && stream.image_label(true) {
  #|    st.image_marker = false
  #|    st.image_alt_text = true
  #|    set_formatting(st, "image")
  #|    return get_type(st)
  #|  }
  #|  if ch == "]" && st.image_alt_text {
  #|    set_formatting(st, "image")
  #|    let ty = get_type(st)
  #|    st.image_alt_text = false
  #|    st.image = false
  #|    st.inline = LinkHref
  #|    st.f = LinkHref
  #|    return ty
  #|  }
  #|  if ch == "[" && !st.image {
  #|    if st.link_text && stream.finish_link_label() {
  #|      return get_type(st)
  #|    }
  #|    st.link_text = true
  #|    set_formatting(st, "link")
  #|    return get_type(st)
  #|  }
  #|  if ch == "]" && st.link_text {
  #|    set_formatting(st, "link")
  #|    let ty = get_type(st)
  #|    st.link_text = false
  #|    let next = if link_argument(
  #|        stream.string,
  #|        slice_index(stream.string, stream.pos),
  #|      ) {
  #|      LinkHref
  #|    } else {
  #|      InlineNormal
  #|    }
  #|    st.inline = next
  #|    st.f = next
  #|    return ty
  #|  }
  #|  if ch == "<" && stream.angle_link() is Some(kind) {
  #|    st.f = LinkInline
  #|    st.inline = LinkInline
  #|    set_formatting(st, "link")
  #|    return Some(with_space(get_type(st)) + conf.tt(kind))
  #|  }
  #|  if conf.xml && ch == "<" && stream.html_open() {
  #|    let end = stream.find_gt()
  #|    if end != -1 {
  #|      let from = slice_index(stream.string, stream.start).min(end)
  #|      if markdown_attribute(stream.string, from, end) {
  #|        st.md_inside = true
  #|      }
  #|    }
  #|    stream.back_up(1)
  #|    st.html_state = Some((conf.start_html)())
  #|    return switch_block(stream, st, HtmlBlock)
  #|  }
  #|  if conf.xml && ch == "<" && stream.matches(html_close_re) {
  #|    st.md_inside = false
  #|    return Some("tag")
  #|  } else if ch == "*" || ch == "_" {
  #|    let mut len = 1
  #|    let before = if stream.pos == 1 {
  #|      " "
  #|    } else {
  #|      stream.char_at(stream.pos - 2)
  #|    }
  #|    while len < 3 && stream.eat(ch) is Some(_) {
  #|      len += 1
  #|    }
  #|    let after = stream.peek().unwrap_or(" ")
  #|    // See http://spec.commonmark.org/0.27/#emphasis-and-strong-emphasis
  #|    let left_flanking = !is_space(after) &&
  #|      (!is_punctuation(after) || is_space(before) || is_punctuation(before))
  #|    let right_flanking = !is_space(before) &&
  #|      (!is_punctuation(before) || is_space(after) || is_punctuation(after))
  #|    let mut set_em : Bool? = None
  #|    let mut set_strong : Bool? = None
  #|    if len % 2 != 0 {
  #|      // Em
  #|      if st.em is None &&
  #|        left_flanking &&
  #|        (ch == "*" || !right_flanking || is_punctuation(before)) {
  #|        set_em = Some(true)
  #|      } else if st.em == Some(ch) &&
  #|        right_flanking &&
  #|        (ch == "*" || !left_flanking || is_punctuation(after)) {
  #|        set_em = Some(false)
  #|      }
  #|    }
  #|    if len > 1 {
  #|      // Strong
  #|      if st.strong is None &&
  #|        left_flanking &&
  #|        (ch == "*" || !right_flanking || is_punctuation(before)) {
  #|        set_strong = Some(true)
  #|      } else if st.strong == Some(ch) &&
  #|        right_flanking &&
  #|        (ch == "*" || !left_flanking || is_punctuation(after)) {
  #|        set_strong = Some(false)
  #|      }
  #|    }
  #|    if set_strong is Some(_) || set_em is Some(_) {
  #|      if conf.highlight_formatting {
  #|        st.formatting = Some(
  #|          if set_em is None {
  #|            ["strong"]
  #|          } else if set_strong is None {
  #|            ["em"]
  #|          } else {
  #|            ["strong em"]
  #|          },
  #|        )
  #|      }
  #|      if set_em == Some(true) {
  #|        st.em = Some(ch)
  #|      }
  #|      if set_strong == Some(true) {
  #|        st.strong = Some(ch)
  #|      }
  #|      let t = get_type(st)
  #|      if set_em == Some(false) {
  #|        st.em = None
  #|      }
  #|      if set_strong == Some(false) {
  #|        st.strong = None
  #|      }
  #|      return t
  #|    }
  #|  } else if ch == " " {
  #|    if stream.eat("*") is Some(_) || stream.eat("_") is Some(_) {
  #|      // Probably surrounded by spaces
  #|      if stream.peek() == Some(" ") {
  #|        // Surrounded by spaces, ignore
  #|        return get_type(st)
  #|      } else {
  #|        // Not surrounded by spaces, back up pointer
  #|        stream.back_up(1)
  #|      }
  #|    }
  #|  }
  #|  if conf.strikethrough {
  #|    if ch == "~" && stream.eat_while(ch) {
  #|      if st.strikethrough {
  #|        // Remove strikethrough
  #|        set_formatting(st, "strikethrough")
  #|        let t = get_type(st)
  #|        st.strikethrough = false
  #|        return t
  #|      } else if stream.string.get(slice_index(stream.string, stream.pos))
  #|        is Some(unit) &&
  #|        !@tokenizer.is_space(unit) {
  #|        // Add strikethrough
  #|        st.strikethrough = true
  #|        set_formatting(st, "strikethrough")
  #|        return get_type(st)
  #|      }
  #|    } else if ch == " " {
  #|      if stream.match_str("~~") {
  #|        // Probably surrounded by space
  #|        if stream.peek() == Some(" ") {
  #|          // Surrounded by spaces, ignore
  #|          return get_type(st)
  #|        } else {
  #|          // Not surrounded by spaces, back up pointer
  #|          stream.back_up(2)
  #|        }
  #|      }
  #|    }
  #|  }
  #|  if conf.emoji && ch == ":" && stream.matches(emoji_re) {
  #|    st.emoji = true
  #|    set_formatting(st, "emoji")
  #|    let ret_type = get_type(st)
  #|    st.emoji = false
  #|    return ret_type
  #|  }
  #|  if ch == " " {
  #|    if stream.remaining_spaces() {
  #|      st.trailing_space += 1
  #|    } else if st.trailing_space != 0 {
  #|      st.trailing_space_new_line = true
  #|    }
  #|  }
  #|  get_type(st)
  #|}
  #|
  #|///|
  #|fn[T] link_inline(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  let ch = stream.next()
  #|  if ch == Some(">") {
  #|    st.f = InlineNormal
  #|    st.inline = InlineNormal
  #|    set_formatting(st, "link")
  #|    return Some(with_space(get_type(st)) + st.conf.tt("linkInline"))
  #|  }
  #|  let from = slice_index(stream.string, stream.pos)
  #|  stream.pos += @lexer.take_while_view(stream.string, from, c => c != '>') -
  #|    from
  #|  Some(st.conf.tt("linkInline"))
  #|}
  #|
  #|///|
  #|fn[T] link_href(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  // Check if space, and return NULL if so (to avoid marking the space)
  #|  if stream.eat_space() {
  #|    return None
  #|  }
  #|  let ch = stream.next()
  #|  if ch == Some("(") || ch == Some("[") {
  #|    let next = LinkHrefInside(if ch == Some("(") { ")" } else { "]" })
  #|    st.f = next
  #|    st.inline = next
  #|    set_formatting(st, "link-string")
  #|    st.link_href = true
  #|    return get_type(st)
  #|  }
  #|  Some("error")
  #|}
  #|
  #|///|
  #|fn[T] link_href_inside(
  #|  end_char : String,
  #|  stream : Cursor[T],
  #|  st : MdState[T],
  #|) -> String? {
  #|  let ch = stream.next()
  #|  if ch == Some(end_char) {
  #|    st.f = InlineNormal
  #|    st.inline = InlineNormal
  #|    set_formatting(st, "link-string")
  #|    let return_state = get_type(st)
  #|    st.link_href = false
  #|    return return_state
  #|  }
  #|  stream.link_body(end_char)
  #|  st.link_href = true
  #|  get_type(st)
  #|}
  #|
  #|///|
  #|fn[T] footnote_link(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  if stream.footnote_body(true) {
  #|    st.f = FootnoteLinkInside
  #|    ignore(stream.next()) // Consume [
  #|    set_formatting(st, "link")
  #|    st.link_text = true
  #|    return get_type(st)
  #|  }
  #|  switch_inline(stream, st, InlineNormal)
  #|}
  #|
  #|///|
  #|fn[T] footnote_link_inside(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  if stream.match_str("]:") {
  #|    st.f = FootnoteUrl
  #|    st.inline = FootnoteUrl
  #|    set_formatting(st, "link")
  #|    let return_type = get_type(st)
  #|    st.link_text = false
  #|    return return_type
  #|  }
  #|  ignore(stream.footnote_body(false))
  #|  Some(st.conf.tt("linkText"))
  #|}
  #|
  #|///|
  #|fn[T] footnote_url(stream : Cursor[T], st : MdState[T]) -> String? {
  #|  // Check if space, and return NULL if so (to avoid marking the space)
  #|  if stream.eat_space() {
  #|    return None
  #|  }
  #|  // Match URL
  #|  let from = slice_index(stream.string, stream.pos)
  #|  stream.pos += @lexer.take_while_view(stream.string, from, c => {
  #|      !@tokenizer.is_space(c)
  #|    }) -
  #|    from
  #|  // Check for link title
  #|  if stream.peek() is None {
  #|    // End of line, set flag to check next line
  #|    st.link_title = true
  #|  } else {
  #|    // More content on line, check if link title
  #|    stream.link_title()
  #|  }
  #|  st.f = InlineNormal
  #|  st.inline = InlineNormal
  #|  Some(st.conf.tt("linkHref") + " url")
  #|}
  #|
  #|///|
  #|fn[T] MdState::closing_indent(
  #|  self : MdState[T],
  #|  stream : Cursor[T],
  #|) -> (Int32, Int32, Int32)? {
  #|  guard self.block == Local && self.fence is Some(opening) else { return None }
  #|  let from = slice_index(stream.string, stream.pos)
  #|  let ahead = (stream.lookahead)()
  #|  let origin = stream.line_start.clamp(min=0, max=stream.string.length())
  #|  let list_indent = self.list_stack.last().unwrap_or(0)
  #|  if from - origin > list_indent + 3 {
  #|    return None
  #|  }
  #|  let line = stream.string
  #|  if from > origin && !@tokenizer.is_space(line[from - 1]) {
  #|    return None
  #|  }
  #|  guard line.get(from) is Some(c) && (@tokenizer.is_space(c) || c == opening[0]) else {
  #|    return None
  #|  }
  #|  if ahead.fence_indent(
  #|      opening,
  #|      origin,
  #|      from,
  #|      child=self.local_state is Some(_),
  #|    )
  #|    is Some((end, width)) &&
  #|    width <= list_indent + 3 &&
  #|    (width >= list_indent || self.local_state is Some(_)) {
  #|    Some((from, end, width))
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] MdState::read(
  #|  self : MdState[T],
  #|  stream : Cursor[T],
  #|  same_line : Bool,
  #|) -> String? {
  #|  self.formatting = None
  #|  let mut leading = 0
  #|  if !same_line {
  #|    self.header = 0
  #|    self.hr = false
  #|    let from = slice_index(stream.string, stream.pos)
  #|    let end = @lexer.take_while_view(stream.string, from, @tokenizer.is_space)
  #|    leading = end - from
  #|    if end == stream.string.length() {
  #|      stream.pos += leading
  #|      ignore(blank_line(self))
  #|      return None
  #|    }
  #|    self.prev_line = self.this_line
  #|    self.this_line = new_line_info(Some(stream.is_blank))
  #|    // Reset state.taskList
  #|    self.task_list = false
  #|    // Reset state.trailingSpace
  #|    self.trailing_space = 0
  #|    self.trailing_space_new_line = false
  #|  }
  #|  // The host can change the visible stream between the indent and delimiter.
  #|  // Decide on the current text before handing an eligible token to the child.
  #|  if self.closing_indent(stream) is Some((from, end, width)) {
  #|    if self.local_state is None {
  #|      self.indentation = width
  #|      self.indentation_diff = None
  #|    }
  #|    if end > from {
  #|      stream.pos += end - from
  #|      return None
  #|    }
  #|    stream.pos += stream.string.length() - from
  #|    if self.conf.highlight_formatting {
  #|      self.formatting = Some(["code-block"])
  #|    }
  #|    let style = get_type(self)
  #|    self.leave_fence()
  #|    return style
  #|  }
  #|  if !same_line {
  #|    if self.local_state is None {
  #|      self.f = self.block
  #|      if self.f != HtmlBlock {
  #|        let from = slice_index(stream.string, stream.pos)
  #|        let indentation = indentation_width(
  #|          stream.string.unsafe_view(start=from, end=from + leading),
  #|        )
  #|        stream.pos += leading
  #|        self.indentation = indentation
  #|        self.indentation_diff = None
  #|        if indentation > 0 {
  #|          return None
  #|        }
  #|      }
  #|    }
  #|  }
  #|  run_fn(self.f, stream, self)
  #|}
  #|
  #|///|
  #|fn[T] Conf::new(
  #|  options : Map[String, Json],
  #|  start_html : () -> T,
  #|  start_fence : (String) -> T?,
  #|  html_ended : (T) -> Bool,
  #|  html_mode_missing : Bool,
  #|) -> Conf[T] {
  #|  fn get_bool(k : String, fallback : Bool) -> Bool {
  #|    match options.get(k) {
  #|      Some(True) => true
  #|      Some(False | Null) => false
  #|      Some(Number(n, ..)) => n != 0.0
  #|      Some(String(s)) => !s.is_empty()
  #|      Some(_) => true
  #|      None => fallback
  #|    }
  #|  }
  #|  let token_types : Map[String, String] = {
  #|    "header": "header",
  #|    "code": "comment",
  #|    "quote": "quote",
  #|    "list1": "variable-2",
  #|    "list2": "variable-3",
  #|    "list3": "keyword",
  #|    "hr": "hr",
  #|    "image": "image",
  #|    "imageAltText": "image-alt-text",
  #|    "imageMarker": "image-marker",
  #|    "formatting": "formatting",
  #|    "linkInline": "link",
  #|    "linkEmail": "link",
  #|    "linkText": "link",
  #|    "linkHref": "string",
  #|    "em": "em",
  #|    "strong": "strong",
  #|    "strikethrough": "strikethrough",
  #|    "emoji": "builtin",
  #|  }
  #|  match options.get("tokenTypeOverrides") {
  #|    Some(Object(o)) =>
  #|      for k, v in o {
  #|        if v is String(s) && s != "" && token_types.contains(k) {
  #|          token_types[k] = s
  #|        }
  #|      }
  #|    _ => ()
  #|  }
  #|  {
  #|    start_html,
  #|    start_fence,
  #|    html_ended,
  #|    html_mode_missing,
  #|    highlight_formatting: get_bool("highlightFormatting", false),
  #|    max_blockquote_depth: match options.get("maxBlockquoteDepth") {
  #|      Some(Number(n, ..)) => n.to_int()
  #|      _ => 0
  #|    },
  #|    task_lists: get_bool("taskLists", false),
  #|    strikethrough: get_bool("strikethrough", false),
  #|    emoji: get_bool("emoji", false),
  #|    fenced_code_block_highlighting: get_bool(
  #|      "fencedCodeBlockHighlighting", true,
  #|    ),
  #|    fenced_code_block_default_mode: (match
  #|      options.get("fencedCodeBlockDefaultMode") {
  #|      Some(String(s)) => Some(s)
  #|      _ => None
  #|    }).unwrap_or("text/plain"),
  #|    xml: get_bool("xml", true),
  #|    token_types,
  #|    allow_atx_without_space: get_bool("allowAtxHeaderWithoutSpace", false),
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] MdState::new(conf : Conf[T]) -> MdState[T] {
  #|  {
  #|    conf,
  #|    f: BlockNormal,
  #|    prev_line: new_line_info(None),
  #|    this_line: new_line_info(None),
  #|    block: BlockNormal,
  #|    html_state: None,
  #|    indentation: 0,
  #|    local_state: None,
  #|    inline: InlineNormal,
  #|    formatting: None,
  #|    link_text: false,
  #|    link_href: false,
  #|    link_title: false,
  #|    code: 0,
  #|    em: None,
  #|    strong: None,
  #|    header: 0,
  #|    setext: 0,
  #|    hr: false,
  #|    task_list: false,
  #|    task_open: false,
  #|    task_closed: false,
  #|    list: No,
  #|    list_stack: [],
  #|    quote: 0,
  #|    indented_code: false,
  #|    trailing_space: 0,
  #|    trailing_space_new_line: false,
  #|    strikethrough: false,
  #|    emoji: false,
  #|    image: false,
  #|    image_alt_text: false,
  #|    image_marker: false,
  #|    md_inside: false,
  #|    fence: None,
  #|    indentation_diff: None,
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] MdState::active_child(self : MdState[T]) -> T? {
  #|  if self.block == HtmlBlock {
  #|    self.html_state
  #|  } else {
  #|    self.local_state
  #|  }
  #|}
  #|
  #|///|
  #|priv struct Cursor[T] {
  #|  mut string : StringView
  #|  host_line : (() -> String)?
  #|  line_start : Int32
  #|  mut pos : Int32
  #|  mut start : Int32
  #|  visual_column : (Int32) -> Int32
  #|  lookahead : () -> Lookahead
  #|  is_blank : () -> Bool
  #|  has_link_definition : () -> Bool
  #|  next_heading : () -> Int32?
  #|  delegate : (T, Int32, Int32) -> (Int32, Int32, String?)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::column(self : Cursor[T]) -> Int32 {
  #|  (self.visual_column)(self.start)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::read_child(self : Cursor[T], child : T) -> String? {
  #|  let (start, end, style) = (self.delegate)(child, self.start, self.pos)
  #|  if self.host_line is Some(current_line) {
  #|    self.string = current_line()[:]
  #|  }
  #|  self.start = start
  #|  self.pos = end
  #|  style
  #|}
  #|
  #|///|
  #|fn slice_index(text : StringView, offset : Int32) -> Int32 {
  #|  if offset < 0 {
  #|    (text.length() + offset).max(0)
  #|  } else {
  #|    offset.min(text.length())
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::char_at(self : Cursor[T], i : Int32) -> String {
  #|  if i < 0 || i >= self.string.length() {
  #|    ""
  #|  } else {
  #|    self.string.unsafe_view(start=i, end=i + 1).to_owned()
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::peek(self : Cursor[T]) -> String? {
  #|  if self.pos >= self.string.length() {
  #|    None
  #|  } else {
  #|    Some(self.char_at(self.pos))
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::next(self : Cursor[T]) -> String? {
  #|  let c = self.peek()
  #|  if c is Some(_) {
  #|    self.pos += 1
  #|  }
  #|  c
  #|}
  #|
  #|///|
  #|fn[T] Cursor::eat(self : Cursor[T], ch : String) -> String? {
  #|  if self.peek() == Some(ch) {
  #|    self.pos += 1
  #|    Some(ch)
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::eat_while(self : Cursor[T], ch : String) -> Bool {
  #|  let start = self.pos
  #|  while self.eat(ch) is Some(_) {
  #|    ()
  #|  }
  #|  self.pos != start
  #|}
  #|
  #|///|
  #|fn[T] Cursor::eat_space(self : Cursor[T]) -> Bool {
  #|  let from = self.pos
  #|  if from >= 0 && from < self.string.length() {
  #|    self.pos = @lexer.take_while_view(self.string, from, @tokenizer.is_space)
  #|  }
  #|  self.pos != from
  #|}
  #|
  #|///|
  #|fn[T] Cursor::current(self : Cursor[T]) -> String {
  #|  @lexer.token_view(self.string, self.start, self.pos).to_owned()
  #|}
  #|
  #|///|
  #|fn[T] Cursor::skip_to_end(self : Cursor[T]) -> Unit {
  #|  self.pos = self.string.length()
  #|}
  #|
  #|///|
  #|fn[T] Cursor::back_up(self : Cursor[T], n : Int32) -> Unit {
  #|  self.pos -= n
  #|}
  #|
  #|///|
  #|fn[T] Cursor::find_gt(self : Cursor[T]) -> Int32 {
  #|  let from = self.pos.max(0).min(self.string.length())
  #|  self.string
  #|  .unsafe_view(start=from, end=self.string.length())
  #|  .find_code_unit('>')
  #|  .map(i => from + i)
  #|  .unwrap_or(-1)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::match_str(self : Cursor[T], text : String) -> Bool {
  #|  let from = slice_index(self.string, self.pos)
  #|  let end = slice_index(self.string, self.pos + text.length())
  #|  if end - from == text.length() &&
  #|    self.string.unsafe_view(start=from, end~).has_prefix(text) {
  #|    self.pos += text.length()
  #|    true
  #|  } else {
  #|    false
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::match_re(
  #|  self : Cursor[T],
  #|  re_ : @string.Regex,
  #|  consume~ : Bool = true,
  #|) -> @string.MatchResult? {
  #|  let from = slice_index(self.string, self.pos)
  #|  let result = re_.execute(
  #|    self.string.unsafe_view(start=from, end=self.string.length()),
  #|  )
  #|  if result is Some(m) && m.before().is_empty() {
  #|    if consume {
  #|      self.pos += m.content().length()
  #|    }
  #|    result
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::matches(
  #|  self : Cursor[T],
  #|  re_ : @string.Regex,
  #|  consume~ : Bool = true,
  #|) -> Bool {
  #|  self.match_re(re_, consume~) is Some(_)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::eat_text(self : Cursor[T]) -> Bool {
  #|  let from = slice_index(self.string, self.pos)
  #|  let end = @lexer.take_while_view(self.string, from, c => {
  #|    !(c
  #|    is ('#'
  #|    | '!'
  #|    | '['
  #|    | ']'
  #|    | '*'
  #|    | '_'
  #|    | '\\'
  #|    | '<'
  #|    | '>'
  #|    | '`'
  #|    | ' '
  #|    | '\u0022'
  #|    | '\''
  #|    | '('
  #|    | '~'
  #|    | ':'))
  #|  })
  #|  self.pos += end - from
  #|  end != from
  #|}
  #|
  #|///|
  #|fn[T] Cursor::heading(self : Cursor[T], free : Bool) -> Int32? {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  guard line.get(from) == Some('#') else { return None }
  #|  let end = @lexer.take_while_view(line, from + 1, c => c == '#')
  #|  if free || end == line.length() {
  #|    self.pos += end - from
  #|  } else if line[end] == ' ' {
  #|    self.pos += end - from + 1
  #|  } else {
  #|    return None
  #|  }
  #|  Some(end - from)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::list_marker(self : Cursor[T]) -> String? {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let (marker, kind) = match line.get(from) {
  #|    Some('*' | '-' | '+') => (from + 1, "ul")
  #|    Some('0'..<='9') => {
  #|      let stop = @lexer.take_while_view(line, from + 1, c => c is ('0'..<='9'))
  #|      guard line.get(stop) is Some('.' | ')') else { return None }
  #|      (stop + 1, "ol")
  #|    }
  #|    _ => return None
  #|  }
  #|  let end = @lexer.take_while_view(line, marker, @tokenizer.is_space)
  #|  guard end > marker else { return None }
  #|  self.pos += end - from
  #|  Some(kind)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::open_fence(self : Cursor[T]) -> (String, String)? {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  guard line.get(from) is Some(marker) && marker is ('~' | '`') else {
  #|    return None
  #|  }
  #|  let end = @lexer.take_while_view(line, from + 1, c => c == marker)
  #|  guard end - from >= 3 else { return None }
  #|  let language = @lexer.take_while_view(line, end, c => c is (' ' | '\t'))
  #|  let info = @lexer.take_while_view(line, language, c => {
  #|    @lexer.ascii_word(c) || c is ('/' | '+' | '#' | '-')
  #|  })
  #|  guard first_of(line, info, fence_info_delimiters) == line.length() else {
  #|    return None
  #|  }
  #|  self.pos += line.length() - from
  #|  Some(
  #|    (
  #|      line.unsafe_view(start=from, end~).to_owned(),
  #|      line.unsafe_view(start=language, end=info).to_owned(),
  #|    ),
  #|  )
  #|}
  #|
  #|///|
  #|fn[T] Cursor::horizontal_rule(self : Cursor[T]) -> Bool {
  #|  let from = slice_index(self.string, self.pos)
  #|  let line = self.string
  #|  guard line.get(from) is Some(marker) && marker is ('*' | '-' | '_') else {
  #|    return false
  #|  }
  #|  guard (self.lookahead)().horizontal_rule(from) else { return false }
  #|  self.pos += line.length() - from
  #|  true
  #|}
  #|
  #|///|
  #|fn[T] Cursor::task(self : Cursor[T], consume : Bool) -> Bool? {
  #|  let i = slice_index(self.string, self.pos)
  #|  let line = self.string
  #|  guard line.get(i) == Some('[') &&
  #|    line.get(i + 1) is Some(c) &&
  #|    c is (' ' | 'X' | 'x') &&
  #|    line.get(i + 2) == Some(']') &&
  #|    line.get(i + 3) is Some(ws) &&
  #|    @tokenizer.is_space(ws) else {
  #|    return None
  #|  }
  #|  if consume {
  #|    self.pos += 3
  #|  }
  #|  Some(c == ' ')
  #|}
  #|
  #|///|
  #|fn is_space(ch : String) -> Bool {
  #|  ch.get(0) is Some(c) && @tokenizer.is_space(c)
  #|}
  #|
  #|///|
  #|fn dot(c : UInt16) -> Bool {
  #|  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
  #|}
  #|
  #|///|
  #|fn definition_bounds(line : StringView, leading : Int32) -> (Int32, Int32)? {
  #|  guard line.get(leading) == Some('[') else { return None }
  #|  let from = leading + 1
  #|  guard line.unsafe_view(start=from, end=line.length()).find_code_unit(']')
  #|    is Some(n) &&
  #|    n > 0 else {
  #|    return None
  #|  }
  #|  let colon = from + n + 1
  #|  guard line.get(colon) == Some(':') else { return None }
  #|  let start = colon + 1
  #|  Some((start, first_line_terminator(line, start)))
  #|}
  #|
  #|///|
  #|fn link_definition(line : StringView) -> Bool {
  #|  let leading = @lexer.take_while_view(line, 0, @tokenizer.is_space)
  #|  definition_bounds(line, leading) is Some((_, end)) && end == line.length()
  #|}
  #|
  #|///|
  #|let line_terminators : FixedArray[UInt16] = ['\r', '\n', 0x2028, 0x2029]
  #|
  #|///|
  #|let fence_info_delimiters : FixedArray[UInt16] = ['`', '\n']
  #|
  #|///|
  #|fn first_line_terminator(line : StringView, from : Int32) -> Int32 {
  #|  first_of(line, from, line_terminators)
  #|}
  #|
  #|///|
  #|// Each new window is at most as large as the already examined prefix, after
  #|// the initial small window. An early match bounds the work; long runs benefit
  #|// from the core's fast UTF-16 search primitives.
  #|fn first_of(
  #|  line : StringView,
  #|  from : Int32,
  #|  markers : FixedArray[UInt16],
  #|) -> Int32 {
  #|  let from = from.max(0)
  #|  for start = from; start < line.length(); {
  #|    let size = (start - from).max(128).min(line.length() - start)
  #|    let end = start + size
  #|    let mut first = end
  #|    for marker in markers {
  #|      let part = line.unsafe_view(start~, end=first)
  #|      if part.find_code_unit(marker) is Some(n) {
  #|        first = start + n
  #|        if first == start {
  #|          return first
  #|        }
  #|      }
  #|    }
  #|    if first < end {
  #|      return first
  #|    }
  #|    continue end
  #|  }
  #|  line.length()
  #|}
  #|
  #|///|
  #|fn[T] Cursor::continued_title(self : Cursor[T], closing : String) -> Bool {
  #|  let marker = closing.get(0)
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let first = @lexer.take_while_view(line, from, @tokenizer.is_space)
  #|  let end = if line.get(first) == Some('\\') &&
  #|    line.get(first + 1) is Some(c) &&
  #|    dot(c) {
  #|    first + 2
  #|  } else {
  #|    @lexer.take_while_view(line, first, c => Some(c) != marker && c != '\\')
  #|  }
  #|  // A raw callback before offset zero exposes an empty opening delimiter.
  #|  // Its title ends with the body itself, just as an empty closing literal does.
  #|  guard marker is Some(marker) else {
  #|    self.pos += end - from
  #|    return end > from
  #|  }
  #|  if end > first && line.get(end) == Some(marker) {
  #|    self.pos += end + 1 - from
  #|    return true
  #|  }
  #|  // The leading whitespace is greedy but may give back a unit for the
  #|  // required title body, including when the delimiter is itself whitespace.
  #|  for i = first; i > from; i = i - 1 {
  #|    if line.get(i) == Some(marker) && line[i - 1] != marker {
  #|      self.pos += i + 1 - from
  #|      return true
  #|    }
  #|  }
  #|  false
  #|}
  #|
  #|///|
  #|// The first ']' or ECMAScript line terminator determines every nested label
  #|// lookup in the intervening text. A rewind can extend the known run to its left.
  #|fn Lookahead::label_boundary(self : Lookahead, from : Int32) -> Int32 {
  #|  let run = scanned_run(self.line, from, self.label, c => c != ']' && dot(c))
  #|  self.label = Some(run)
  #|  run.1
  #|}
  #|
  #|///|
  #|fn[T] Cursor::finish_link_label(self : Cursor[T]) -> Bool {
  #|  let from = slice_index(self.string, self.pos)
  #|  let end = (self.lookahead)().label_boundary(from)
  #|  guard self.string.get(end) == Some(']') else { return false }
  #|  self.pos += end + 1 - from
  #|  true
  #|}
  #|
  #|///|
  #|fn[T] Cursor::link_body(self : Cursor[T], closing : String) -> Unit {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let close = closing[0]
  #|  let open : UInt16 = if close == ')' { '(' } else { '[' }
  #|  let ahead = (self.lookahead)()
  #|  let cached = if close == ')' { ahead.parens } else { ahead.brackets }
  #|  if cached is Some((origin, hits)) &&
  #|    from >= origin &&
  #|    from - origin < hits.length() - 2 {
  #|    let hit = hits[from - origin]
  #|    if hit >= 0 {
  #|      self.pos += hit - from
  #|      return
  #|    }
  #|    if hit == -1 {
  #|      return
  #|    }
  #|  }
  #|  let mut nested = false
  #|  let mut i = from
  #|  while i < line.length() {
  #|    let c = line[i]
  #|    if c == '\\' {
  #|      guard line.get(i + 1) is Some(next) && dot(next) else { break }
  #|      i += 2
  #|      continue
  #|    }
  #|    if c == open {
  #|      if nested {
  #|        break
  #|      }
  #|      nested = true
  #|    } else if c == close {
  #|      if !nested {
  #|        self.pos += i - from
  #|        return
  #|      }
  #|      nested = false
  #|    }
  #|    i += 1
  #|  }
  #|  // Ordinary successful links scan only the text they consume. A long failed
  #|  // match, however, leaves the next raw callback just one unit further along.
  #|  if i - from >= 32 {
  #|    let stop = (i + 1).min(line.length())
  #|    let hits = (from, link_closers(line, from, stop, open, close))
  #|    if close == ')' {
  #|      ahead.parens = Some(hits)
  #|    } else {
  #|      ahead.brackets = Some(hits)
  #|    }
  #|  }
  #|}
  #|
  #|///|
  #|fn indentation_width(text : StringView) -> Int32 {
  #|  let mut width = text.length()
  #|  for i in 0..<text.length() {
  #|    if text[i] == '\t' {
  #|      width += 3
  #|    }
  #|  }
  #|  width
  #|}
  #|
  #|///|
  #|// A horizontal rule can start in the final run of identical markers, up
  #|// through the third from the right. A clipped buffer examines only the
  #|// suffix after its first query. Earlier queries extend that suffix on demand.
  #|priv struct Horizontal {
  #|  mut next : Int32
  #|  mut first : Int32
  #|  mut third : Int32
  #|  mut count : Int32
  #|}
  #|
  #|///|
  #|fn Lookahead::horizontal_rule(self : Lookahead, from : Int32) -> Bool {
  #|  let line = self.line
  #|  let run = self.horizontal
  #|  let marker = line[from]
  #|  let mut head = from + 1
  #|  while run.next > from {
  #|    // Check the local prefix alongside the shared suffix so an early mismatch
  #|    // returns immediately. Each additional prefix step pays for one suffix step.
  #|    if head < run.next {
  #|      let c = line[head]
  #|      if c != marker && !@tokenizer.is_space(c) {
  #|        return false
  #|      }
  #|      head += 1
  #|    }
  #|    run.next -= 1
  #|    let i = run.next
  #|    let c = line[i]
  #|    if @tokenizer.is_space(c) {
  #|      continue
  #|    }
  #|    if !(c is ('*' | '-' | '_')) ||
  #|      (run.first < line.length() && c != line[run.first]) {
  #|      run.next = 0
  #|      break
  #|    }
  #|    run.first = i
  #|    run.count += 1
  #|    if run.count == 3 {
  #|      run.third = i
  #|    }
  #|  }
  #|  run.first <= from && from <= run.third
  #|}
  #|
  #|///|
  #|priv struct Lookahead {
  #|  line : StringView
  #|  horizontal : Horizontal
  #|  mut fence : FenceSuffix?
  #|  mut label : (Int32, Int32)?
  #|  mut spaces : (Int32, Int32)?
  #|  mut indentation : (Int32, Int32)?
  #|  mut parens : (Int32, FixedArray[Int32])?
  #|  mut brackets : (Int32, FixedArray[Int32])?
  #|}
  #|
  #|///|
  #|fn Lookahead::new(line : StringView) -> Lookahead {
  #|  {
  #|    line,
  #|    horizontal: {
  #|      next: line.length(),
  #|      first: line.length(),
  #|      third: -1,
  #|      count: 0,
  #|    },
  #|    fence: None,
  #|    label: None,
  #|    spaces: None,
  #|    indentation: None,
  #|    parens: None,
  #|    brackets: None,
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::remaining_spaces(self : Cursor[T]) -> Bool {
  #|  let from = slice_index(self.string, self.pos)
  #|  guard self.string.get(from) == Some(' ') else { return false }
  #|  (self.lookahead)().space_end(from) == self.string.length()
  #|}
  #|
  #|///|
  #|// Only extend the known contiguous run when a query lies outside it.
  #|// The first rejected unit determines the result for every offset in the run.
  #|fn scanned_run(
  #|  line : StringView,
  #|  from : Int32,
  #|  previous : (Int32, Int32)?,
  #|  accept : (UInt16) -> Bool,
  #|) -> (Int32, Int32) {
  #|  let (limit, next) = match previous {
  #|    Some((start, end)) if start <= from && from <= end => return (start, end)
  #|    Some((start, end)) if from < start => (start, end)
  #|    _ => (line.length(), line.length())
  #|  }
  #|  let end = for i in from..<limit {
  #|    if !accept(line[i]) {
  #|      break i
  #|    }
  #|  } nobreak {
  #|    next
  #|  }
  #|  (from, end)
  #|}
  #|
  #|///|
  #|fn Lookahead::space_end(self : Lookahead, from : Int32) -> Int32 {
  #|  let run = scanned_run(self.line, from, self.spaces, c => c == ' ')
  #|  self.spaces = Some(run)
  #|  run.1
  #|}
  #|
  #|///|
  #|/// For each possible start, find the next closer under Markdown's one-level
  #|/// nesting rule. 'nested' is the outcome starting inside a matched opener:
  #|/// a second opener fails, while a closer returns to the outer state.
  #|fn link_closers(
  #|  line : StringView,
  #|  from : Int32,
  #|  stop : Int32,
  #|  open : UInt16,
  #|  close : UInt16,
  #|) -> FixedArray[Int32] {
  #|  // -1 is a proven failure; -2 needs input beyond the examined region.
  #|  let boundary = if stop == line.length() { -1 } else { -2 }
  #|  let hits = FixedArray::make(stop - from + 2, boundary)
  #|  let mut nested = boundary
  #|  let mut nested_after_next = boundary
  #|  for j = stop - from - 1; j >= 0; j = j - 1 {
  #|    let i = from + j
  #|    let old_nested = nested
  #|    let c = line[i]
  #|    if c == close {
  #|      hits[j] = i
  #|      nested = hits[j + 1]
  #|    } else if c == open {
  #|      hits[j] = nested
  #|      nested = -1
  #|    } else if c == '\\' {
  #|      if line.get(i + 1) is Some(next) && dot(next) {
  #|        hits[j] = hits[j + 2]
  #|        nested = nested_after_next
  #|      } else {
  #|        hits[j] = -1
  #|        nested = -1
  #|      }
  #|    } else {
  #|      hits[j] = hits[j + 1]
  #|    }
  #|    nested_after_next = old_nested
  #|  }
  #|  hits
  #|}
  #|
  #|///|
  #|// An observed marker run and its trailing spaces. Only a syntactically valid
  #|// closer needs to inspect the indentation to the left of its marker.
  #|priv struct FenceSuffix {
  #|  mut indent : Int32
  #|  mut ascii_indent : Int32
  #|  marker : Int32
  #|  end : Int32
  #|  closes : Bool
  #|  tabs : Array[Int32] // Descending offsets in the verified indentation.
  #|}
  #|
  #|///|
  #|fn Lookahead::fence_suffix(self : Lookahead, at : Int32) -> FenceSuffix {
  #|  let line = self.line
  #|  let marker = line[at]
  #|  let previous = match self.fence {
  #|    Some(saved) if saved.marker <= at && at < saved.end => return saved
  #|    Some(saved) if line[saved.marker] == marker =>
  #|      Some((saved.marker, saved.end))
  #|    _ => None
  #|  }
  #|  let (start, end) = scanned_run(line, at, previous, c => c == marker)
  #|  let suffix = {
  #|    indent: start,
  #|    ascii_indent: start,
  #|    marker: start,
  #|    end,
  #|    closes: self.space_end(end) == line.length(),
  #|    tabs: [],
  #|  }
  #|  self.fence = Some(suffix)
  #|  suffix
  #|}
  #|
  #|///|
  #|fn Lookahead::fence_indent(
  #|  self : Lookahead,
  #|  opening : String,
  #|  origin : Int32,
  #|  from : Int32,
  #|  child~ : Bool = false,
  #|) -> (Int32, Int32)? {
  #|  let line = self.line
  #|  let run = scanned_run(line, from, self.indentation, @tokenizer.is_space)
  #|  self.indentation = Some(run)
  #|  let marker = run.1
  #|  guard marker >= origin && line.get(marker) == Some(opening[0]) else {
  #|    return None
  #|  }
  #|  let suffix = self.fence_suffix(marker)
  #|  guard suffix.closes && suffix.end - marker >= opening.length() else {
  #|    return None
  #|  }
  #|  // An origin inside the marker run hides all its earlier markers. Its own
  #|  // remaining run can close only when the callback is at that exact origin.
  #|  if marker > suffix.marker {
  #|    return if from == marker && origin == marker {
  #|      Some((marker, 0))
  #|    } else {
  #|      None
  #|    }
  #|  }
  #|  let first = origin.min(from)
  #|  while suffix.indent > first {
  #|    let i = suffix.indent - 1
  #|    let unit = line[i]
  #|    guard @tokenizer.is_space(unit) else { return None }
  #|    if suffix.indent == suffix.ascii_indent && unit is (' ' | '\t') {
  #|      suffix.ascii_indent = i
  #|    }
  #|    if unit == '\t' {
  #|      suffix.tabs.push(i)
  #|    }
  #|    suffix.indent = i
  #|  }
  #|  // A nested mode decides whether it consumes non-ASCII indentation together
  #|  // with the marker, e.g. as one token inside a multiline comment.
  #|  guard !child || from >= suffix.ascii_indent else { return None }
  #|  let tabs = if suffix.tabs.is_empty() {
  #|    0
  #|  } else {
  #|    match suffix.tabs.binary_search_by(i => origin.compare(i)) {
  #|      Ok(i) => i + 1
  #|      Err(i) => i
  #|    }
  #|  }
  #|  Some((marker, marker - origin + tabs * 3))
  #|}
  #|
  #|///|
  #|// An unescaped delimiter or a backslash without a following dot-matching
  #|// code unit ends these runs in link labels, titles and angle autolinks.
  #|fn escaped_end(line : StringView, from : Int32, close : UInt16) -> Int32 {
  #|  for i = from; i < line.length(); {
  #|    let c = line[i]
  #|    if c == close {
  #|      break i
  #|    }
  #|    if c == '\\' {
  #|      guard line.get(i + 1) is Some(next) && dot(next) else { break i }
  #|      continue i + 2
  #|    }
  #|    continue i + 1
  #|  } nobreak {
  #|    line.length()
  #|  }
  #|}
  #|
  #|///|
  #|fn link_argument(line : StringView, from : Int32) -> Bool {
  #|  let start = if line.get(from) == Some(' ') { from + 1 } else { from }
  #|  let close : UInt16 = match line.get(start) {
  #|    Some('(') if start == from => ')'
  #|    Some('[') => ']'
  #|    _ => return false
  #|  }
  #|  let end = @lexer.take_while_view(line, start + 1, c => c != close && dot(c))
  #|  line.get(end) == Some(close)
  #|}
  #|
  #|///|
  #|fn[T] Cursor::image_label(self : Cursor[T], alt : Bool) -> Bool {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  if !alt && line.get(from) != Some('[') {
  #|    return false
  #|  }
  #|  let start = if alt { from } else { from + 1 }
  #|  guard line.unsafe_view(start~, end=line.length()).find_code_unit(']')
  #|    is Some(n) else {
  #|    return false
  #|  }
  #|  let after = start + n + 1
  #|  if alt {
  #|    return link_argument(line, after)
  #|  }
  #|  let argument = if line.get(after) == Some(' ') { after + 1 } else { after }
  #|  line.get(argument) is Some('(' | '[')
  #|}
  #|
  #|///|
  #|fn[T] Cursor::angle_link(self : Cursor[T]) -> String? {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let rest = line.unsafe_view(start=from, end=line.length())
  #|  let scheme = if rest.has_prefix("https://") {
  #|    8
  #|  } else if rest.has_prefix("http://") || rest.has_prefix("ftps://") {
  #|    7
  #|  } else if rest.has_prefix("ftp://") {
  #|    6
  #|  } else {
  #|    0
  #|  }
  #|  if scheme > 0 {
  #|    let end = escaped_end(line, from + scheme, '>')
  #|    if end > from + scheme && line.get(end) == Some('>') {
  #|      return Some("linkInline")
  #|    }
  #|  }
  #|  // The first usable @ leaves the longest possible address body.
  #|  guard line.get(from) is Some(c) && !(c is ('>' | ' ' | '\\')) else {
  #|    return None
  #|  }
  #|  let at = @lexer.take_while_view(line, from + 1, c => {
  #|    !(c is ('@' | '>' | ' ' | '\\'))
  #|  })
  #|  guard line.get(at) == Some('@') else { return None }
  #|  let end = escaped_end(line, at + 1, '>')
  #|  if end > at + 1 && line.get(end) == Some('>') {
  #|    Some("linkEmail")
  #|  } else {
  #|    None
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::footnote_body(self : Cursor[T], definition : Bool) -> Bool {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let end = escaped_end(line, from, ']')
  #|  if definition {
  #|    return line.get(end) == Some(']') && line.get(end + 1) == Some(':')
  #|  }
  #|  self.pos += end - from
  #|  end > from
  #|}
  #|
  #|///|
  #|fn[T] Cursor::link_title(self : Cursor[T]) -> Unit {
  #|  let line = self.string
  #|  let from = slice_index(line, self.pos)
  #|  let quote = @lexer.take_while_view(line, from, @tokenizer.is_space)
  #|  guard quote > from else { return }
  #|  let marker : UInt16 = match line.get(quote) {
  #|    Some('(') => ')'
  #|    Some(c) if c is ('\u0022' | '\'') => c
  #|    _ => return
  #|  }
  #|  let end = escaped_end(line, quote + 1, marker)
  #|  if end > quote + 1 && line.get(end) == Some(marker) {
  #|    self.pos += end + 1 - from
  #|  }
  #|}
  #|
  #|///|
  #|fn[T] Cursor::html_open(self : Cursor[T]) -> Bool {
  #|  guard self.match_re(html_open_re, consume=false) is Some(m) else {
  #|    return false
  #|  }
  #|  let from = slice_index(self.string, self.pos)
  #|  let end = from + m.content().length()
  #|  // The upstream attribute value [^>]+ accepts any nonempty run up to the
  #|  // next > or EOL, even a single space or one surrogate exposed by a host.
  #|  self.string[end - 1] != '=' || (self.string.get(end) is Some(c) && c != '>')
  #|}
  #|
  #|///|
  #|fn markdown_attribute(line : StringView, from : Int32, end : Int32) -> Bool {
  #|  for start = from; start < end; {
  #|    guard line.unsafe_view(start~, end~).find("markdown"[:]) is Some(offset) else {
  #|      return false
  #|    }
  #|    let at = start + offset
  #|    if md_attr_re.execute(line.unsafe_view(start=at, end~)) is Some(_) {
  #|      return true
  #|    }
  #|    continue at + "markdown".length()
  #|  }
  #|  false
  #|}
  #|
  #|///|
  #|/// An immutable source line shared by an outer language and its embedded
  #|/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
  #|/// column and indentation, after tabs expand from the physical column zero.
  #|pub struct Line {
  #|  text : String
  #|  start : Int32
  #|  priv offset : Int32
  #|  priv origin_column : Int32
  #|  priv indentation_end : Int32
  #|  priv columns : Columns
  #|}
  #|
  #|///|
  #|priv struct Columns {
  #|  text : String
  #|  tab_size : Int32
  #|  mut block_comments : (Int32, Map[Int32, Int32])?
  #|  mut space_run : (Int32, Int32)
  #|  mut searches : Map[(String, Bool), DelimiterHits]?
  #|  mut backslashes : @sorted_map.SortedMap[Int32, Int32]?
  #|  mut scanned : Int32
  #|  // Physical offset after each tab and the extra width accumulated there.
  #|  tabs : Array[(Int32, Int32)]
  #|}
  #|
  #|///|
  #|/// Compute a physical column. A clipped or negative offset outside the line
  #|/// has one column per additional code unit, as in an editor StringStream.
  #|fn Columns::at(self : Columns, offset : Int32) -> Int32 {
  #|  let end = offset.clamp(min=0, max=self.text.length())
  #|  let size = if self.tab_size == 0 { 8 } else { self.tab_size }
  #|  let mut extra = self.tabs.last().map(t => t.1).unwrap_or(0)
  #|  if end > self.scanned {
  #|    for i in self.scanned..<end {
  #|      if self.text[i] == '\t' {
  #|        extra += size - (i + extra) % size - 1
  #|        self.tabs.push((i + 1, extra))
  #|      }
  #|    }
  #|    self.scanned = end
  #|  } else if self.tabs.last() is Some(last) && end < last.0 {
  #|    extra = match self.tabs.binary_search_by(t => t.0.compare(end)) {
  #|      Ok(i) => self.tabs[i].1
  #|      Err(i) => if i == 0 { 0 } else { self.tabs[i - 1].1 }
  #|    }
  #|  }
  #|  offset + extra
  #|}
  #|
  #|///|
  #|/// The optional virtual start is a signed UTF-16 offset. Embedding modes
  #|/// can place it outside a short line. Each unit beyond either end has width one.
  #|pub fn Line::new(
  #|  text : String,
  #|  tab_size~ : Int32 = 8,
  #|  start~ : Int32 = 0,
  #|) -> Line {
  #|  let columns : Columns = {
  #|    text,
  #|    tab_size,
  #|    block_comments: None,
  #|    space_run: (0, 0),
  #|    searches: None,
  #|    backslashes: None,
  #|    scanned: 0,
  #|    tabs: [],
  #|  }
  #|  {
  #|    text,
  #|    start,
  #|    offset: 0,
  #|    origin_column: columns.at(start),
  #|    indentation_end: whitespace_end(text, 0),
  #|    columns,
  #|  }
  #|}
  #|
  #|///|
  #|/// The visual width of this line's leading ECMAScript whitespace.
  #|pub fn Line::indentation(self : Line) -> Int32 {
  #|  self.columns.at(self.indentation_end) - self.origin_column
  #|}
  #|
  #|///|
  #|fn Line::physical_offset(self : Line, offset : Int32) -> Int32 {
  #|  self.offset + offset.clamp(min=-self.offset, max=self.text.length())
  #|}
  #|
  #|///|
  #|/// The visual column of a UTF-16 offset. Embedded fragments share the physical
  #|/// tab index, including when an outer mode alternates between virtual origins.
  #|pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  #|  self.columns.at(self.physical_offset(offset)) - self.origin_column
  #|}
  #|
  #|///|
  #|/// Read an embedded fragment with local offsets, inherited indentation
  #|/// and the same physical tab stops.
  #|pub fn Line::segment(self : Line, from : Int32, to : Int32) -> Line {
  #|  self.fragment(from, to, None)
  #|}
  #|
  #|///|
  #|/// Read an embedded fragment with a virtual start relative to this source.
  #|/// Code units beyond its visible end each have width one.
  #|pub fn Line::segment_with_start(
  #|  self : Line,
  #|  from : Int32,
  #|  to : Int32,
  #|  start : Int32,
  #|) -> Line {
  #|  self.fragment(from, to, Some(start))
  #|}
  #|
  #|///|
  #|fn Line::fragment(
  #|  self : Line,
  #|  from : Int32,
  #|  to : Int32,
  #|  start : Int32?,
  #|) -> Line {
  #|  let view = self.text.clamped_view(start=from, end=to)
  #|  let from = view.start_offset()
  #|  let end = self.offset + from + view.length()
  #|  let (origin, indent_end) = match start {
  #|    None => {
  #|      let limit = end - self.offset
  #|      let origin = if self.start > limit {
  #|        self.columns.at(end) + (self.start - limit)
  #|      } else {
  #|        self.origin_column
  #|      }
  #|      (origin, self.indentation_end.min(end))
  #|    }
  #|    Some(start) => {
  #|      let limit = end - self.offset
  #|      let origin = if start <= limit {
  #|        self.columns.at(self.offset + start)
  #|      } else {
  #|        self.columns.at(end) + (start - limit)
  #|      }
  #|      (origin, self.indentation_end.min(end))
  #|    }
  #|  }
  #|  {
  #|    text: if from == 0 && view.length() == self.text.length() {
  #|      self.text
  #|    } else {
  #|      view.to_owned()
  #|    },
  #|    start: start.unwrap_or(self.start).max(@int.MIN_VALUE + from) - from,
  #|    offset: self.offset + from,
  #|    origin_column: origin,
  #|    indentation_end: indent_end,
  #|    columns: self.columns,
  #|  }
  #|}
  #|
  #|///|
  #|/// Offset of the physical line's first non-whitespace code unit, relative to
  #|/// this segment. A negative value places it before the embedded fragment.
  #|pub fn Line::whitespace_end(self : Line) -> Int32 {
  #|  self.indentation_end - self.offset
  #|}
  #|
  #|///|
  #|/// A view of this fragment backed by the physical line. Its start offset
  #|/// and backing text support lookbehind without allocating a prefix.
  #|pub fn Line::physical_view(self : Line) -> StringView {
  #|  self.columns.text.unsafe_view(
  #|    start=self.offset,
  #|    end=self.offset + self.text.length(),
  #|  )
  #|}
  #|
  #|///|
  #|/// Find a nonempty literal at or after a UTF-16 offset, within this fragment.
  #|/// Embedded readers of one physical line share forward delimiter searches.
  #|/// Set shared=false for a progressive reader restricted to its current segment.
  #|pub fn Line::find_literal(
  #|  self : Line,
  #|  needle : String,
  #|  from : Int32,
  #|  shared~ : Bool = true,
  #|) -> Int32? {
  #|  if shared {
  #|    return self.cached_find(needle, from, false)
  #|  }
  #|  guard !needle.is_empty() && from >= 0 && from <= self.text.length() else {
  #|    return None
  #|  }
  #|  self.text
  #|  .unsafe_view(start=from, end=self.text.length())
  #|  .find(needle[:])
  #|  .map(i => from + i)
  #|}
  #|
  #|///|
  #|// An entry covers candidate starts [first, end). Its last candidate can be
  #|// a hit; all earlier candidates in the interval are known misses.
  #|priv struct CheckedStarts {
  #|  first : Int32
  #|  last_matches : Bool
  #|}
  #|
  #|///|
  #|type DelimiterHits = @sorted_map.SortedMap[Int32, CheckedStarts]
  #|
  #|///|
  #|fn Line::cached_find(
  #|  self : Line,
  #|  needle : String,
  #|  from : Int32,
  #|  unescaped : Bool,
  #|) -> Int32? {
  #|  let width = needle.length()
  #|  guard width > 0 && from >= 0 && from <= self.text.length() - width else {
  #|    return None
  #|  }
  #|  let physical = self.columns
  #|  let searches = match physical.searches {
  #|    Some(cached) => cached
  #|    None => {
  #|      let table = Map([])
  #|      physical.searches = Some(table)
  #|      table
  #|    }
  #|  }
  #|  let start = self.offset + from
  #|  let limit = self.offset + (self.text.length() - width + 1)
  #|  let ranges = searches.get_or_init((needle, unescaped), () => {
  #|    @sorted_map.SortedMap([])
  #|  })
  #|  // Adjacent fragments can each test just one new start. Extend the previous
  #|  // miss immediately so these sequential calls retain a single interval.
  #|  let mut first = match ranges.get(start) {
  #|    Some(previous) if !previous.last_matches => {
  #|      ranges.remove(start)
  #|      previous.first
  #|    }
  #|    _ => start
  #|  }
  #|  for pos = start {
  #|    let next = ranges.first_gt(pos)
  #|    let stop = next.map(entry => entry.1.first).unwrap_or(limit).min(limit)
  #|    if pos < stop {
  #|      // Include the tail of a needle starting at stop - 1. Its last unit is
  #|      // inside this fragment, even when a different view established 'next'.
  #|      let hit = next_occurrence(
  #|        physical.text,
  #|        needle,
  #|        pos,
  #|        stop + (width - 1),
  #|        i => unescaped && escaped_at(physical.text, start, i),
  #|      )
  #|      if hit is Some(i) {
  #|        ranges[i + 1] = { first, last_matches: true, }
  #|        return Some(i - self.offset)
  #|      }
  #|    }
  #|    match next {
  #|      Some((end, checked)) if checked.first <= limit => {
  #|        first = first.min(checked.first)
  #|        if checked.last_matches || end >= limit {
  #|          if first < checked.first {
  #|            ranges[end] = { ..checked, first, }
  #|          }
  #|          return if checked.last_matches && end <= limit {
  #|            Some(end - 1 - self.offset)
  #|          } else {
  #|            None
  #|          }
  #|        }
  #|        // Join this known miss to the new interval as we continue forward.
  #|        ranges.remove(end)
  #|        continue end
  #|      }
  #|      _ => {
  #|        ranges[limit] = { first, last_matches: false, }
  #|        return None
  #|      }
  #|    }
  #|  }
  #|}
  #|
  #|///|
  #|// Find the contiguous backslashes touching a cursor within [lo, hi). A
  #|// forward query needs only the part after its origin, and a trailing-parity
  #|// query needs only the part before the visible end. Join observed intervals
  #|// when a later lookup reaches them from either direction.
  #|fn Columns::backslash_run(
  #|  self : Columns,
  #|  lo : Int32,
  #|  pos : Int32,
  #|  hi : Int32,
  #|) -> (Int32, Int32) {
  #|  guard (pos > lo && self.text[pos - 1] == '\\') ||
  #|    (pos < hi && self.text[pos] == '\\') else {
  #|    return (pos, pos)
  #|  }
  #|  let runs = match self.backslashes {
  #|    Some(known) => known
  #|    None => {
  #|      let runs = @sorted_map.SortedMap([])
  #|      self.backslashes = Some(runs)
  #|      runs
  #|    }
  #|  }
  #|  let known = match runs.first_ge(pos) {
  #|    Some((end, start)) if start <= pos => (start, end)
  #|    _ => (pos, pos)
  #|  }
  #|  let mut start = known.0
  #|  let mut end = known.1
  #|  if start <= lo && end >= hi {
  #|    return (lo, hi)
  #|  }
  #|  while start > lo {
  #|    let prev = runs.last_le(start)
  #|    let bound = prev.map(r => r.0).unwrap_or(lo).max(lo)
  #|    while start > bound && self.text[start - 1] == '\\' {
  #|      start -= 1
  #|    }
  #|    guard prev is Some((right, left)) && start == right else { break }
  #|    runs.remove(right)
  #|    start = left
  #|  }
  #|  while end < hi {
  #|    let next = runs.first_gt(end)
  #|    let bound = next.map(r => r.1).unwrap_or(hi).min(hi)
  #|    while end < bound && self.text[end] == '\\' {
  #|      end += 1
  #|    }
  #|    guard next is Some((right, left)) && end == left else { break }
  #|    runs.remove(right)
  #|    end = right
  #|  }
  #|  if end != known.1 {
  #|    runs.remove(known.1)
  #|  }
  #|  runs[end] = start
  #|  (start.max(lo), end.min(hi))
  #|}
  #|
  #|///|
  #|fn escaped_at(line : String, from : Int32, pos : Int32) -> Bool {
  #|  let mut i = pos
  #|  while i > from && line[i - 1] == '\\' {
  #|    i -= 1
  #|  }
  #|  (pos - i) % 2 == 1
  #|}
  #|
  #|///|
  #|fn next_occurrence(
  #|  line : String,
  #|  needle : String,
  #|  pos : Int32,
  #|  limit : Int32,
  #|  escaped : (Int32) -> Bool,
  #|) -> Int32? {
  #|  for i = pos; i < limit; {
  #|    guard line.unsafe_view(start=i, end=limit).find(needle[:]) is Some(delta) else {
  #|      return None
  #|    }
  #|    let hit = i + delta
  #|    if !escaped(hit) {
  #|      return Some(hit)
  #|    }
  #|    continue hit + 1
  #|  }
  #|  None
  #|}
  #|
  #|///|
  #|/// Find the first literal closer that follows an even number of backslashes.
  #|/// When there is no closer, the boolean reports an unmatched final backslash.
  #|pub fn closing_delimiter(
  #|  line : String,
  #|  needle : String,
  #|  from : Int32,
  #|) -> (Int32?, Bool) {
  #|  guard !needle.is_empty() && from >= 0 && from <= line.length() else {
  #|    return (None, false)
  #|  }
  #|  let hit = next_occurrence(line, needle, from, line.length(), i => {
  #|    escaped_at(line, from, i)
  #|  })
  #|  (hit, hit is None && escaped_at(line, from, line.length()))
  #|}
  #|
  #|///|
  #|/// Share closing-delimiter searches across embedded readers on an immutable
  #|/// line. Escape parity starts at the caller's offset, including inside a run.
  #|pub fn Line::closing_delimiter(
  #|  self : Line,
  #|  needle : String,
  #|  from : Int32,
  #|  shared~ : Bool = true,
  #|) -> (Int32?, Bool) {
  #|  let text = self.text
  #|  guard !needle.is_empty() && from >= 0 && from <= text.length() else {
  #|    return (None, false)
  #|  }
  #|  if !shared || needle[0] == '\\' {
  #|    return closing_delimiter(text, needle, from)
  #|  }
  #|  let start = self.offset + from
  #|  let end = self.offset + text.length()
  #|  if from <= text.length() - needle.length() {
  #|    // Only the first non-backslash can have different local and physical
  #|    // escape parity. Inspect it from this query’s origin, then share the rest.
  #|    let (_, after) = self.columns.backslash_run(start, start, end)
  #|    if after == end {
  #|      return (None, (end - start) % 2 == 1)
  #|    }
  #|    let at = after - self.offset
  #|    if (after - start) % 2 == 0 &&
  #|      at <= text.length() - needle.length() &&
  #|      text.unsafe_range_equal(
  #|        start=at,
  #|        needle,
  #|        other_start=0,
  #|        len=needle.length(),
  #|      ) {
  #|      return (Some(at), false)
  #|    }
  #|    if self.cached_find(needle, at + 1, true) is Some(hit) {
  #|      return (Some(hit), false)
  #|    }
  #|  }
  #|  let (run_start, _) = self.columns.backslash_run(start, end, end)
  #|  (None, (end - run_start) % 2 == 1)
  #|}
  #|
  #|///|
  #|/// Start of the physical whitespace run immediately before this offset, relative
  #|/// to the visible fragment. A negative result lies in the enclosing prefix.
  #|pub fn Line::whitespace_start(self : Line, at : Int32) -> Int32 {
  #|  let physical = self.columns
  #|  let end = self.physical_offset(at)
  #|  let (lo, hi) = physical.space_run
  #|  if lo <= end && end <= hi {
  #|    return lo - self.offset
  #|  }
  #|  let mut i = end
  #|  while i > 0 && is_space(physical.text[i - 1]) {
  #|    if i == hi {
  #|      i = lo
  #|      break
  #|    }
  #|    i -= 1
  #|  }
  #|  physical.space_run = (i, end)
  #|  i - self.offset
  #|}
  #|
  #|///|
  #|/// The caller-supplied tab size, including zero, passed to embedded readers.
  #|pub fn Line::tab_size(self : Line) -> Int32 {
  #|  self.columns.tab_size
  #|}
  #|
  #|///|
  #|/// Half-open UTF-16 code-unit offsets into a well-formed source line.
  #|/// Standalone tokenizers return endpoints on Unicode scalar boundaries.
  #|#derive(Eq, Debug)
  #|pub(all) struct Span {
  #|  start : Int32
  #|  end : Int32
  #|  style : String?
  #|}
  #|
  #|///|
  #|/// Number of UTF-16 code units in a scalar, given its first code unit in
  #|/// well-formed source text.
  #|pub fn scalar_width(first : UInt16) -> Int32 {
  #|  if first.is_leading_surrogate() {
  #|    2
  #|  } else {
  #|    1
  #|  }
  #|}
  #|
  #|///|
  #|/// Visit tokens in a well-formed UTF-16 line. The mode returns an exclusive end offset and style
  #|/// for the token at start. Every token must advance to a scalar boundary within the line.
  #|pub fn spans(line : String, read : (Int32) -> (Int32, String?)) -> Iter[Span] {
  #|  let mut pos = 0
  #|  Iter(() => {
  #|    guard pos < line.length() else { return None }
  #|    let start = pos
  #|    let (end, style) = read(start)
  #|    guard start < end && end <= line.length() else {
  #|      abort("invalid token end offset")
  #|    }
  #|    guard end == line.length() || !line[end].is_trailing_surrogate() else {
  #|      abort("token end splits a UTF-16 surrogate pair")
  #|    }
  #|    pos = end
  #|    Some({ start, end, style, })
  #|  })
  #|}
  #|
  #|///|
  #|/// Iterate over lines split by LF, CRLF or CR, including a final empty line.
  #|pub fn lines(text : String) -> Iter[String] {
  #|  let mut start = 0
  #|  let mut done = false
  #|  Iter(() => {
  #|    guard !done else { return None }
  #|    let mut end = start
  #|    while end < text.length() && text[end] != '\n' && text[end] != '\r' {
  #|      end += 1
  #|    }
  #|    let line = text.clamped_view(start~, end~).to_owned()
  #|    done = end == text.length()
  #|    if !done {
  #|      start = end + 1
  #|      if text[end] == '\r' && start < text.length() && text[start] == '\n' {
  #|        start += 1
  #|      }
  #|    }
  #|    Some(line)
  #|  })
  #|}
  #|
