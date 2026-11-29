///|
/// Syntax variants recognized by the JavaScript mode.
pub(all) enum Dialect {
  JavaScript
  TypeScript
  Json
  JsonLd
}

///|
fn configuration(
  dialect : Dialect,
  indent_unit : Int32,
  statement_indent : Int32?,
  track_scope : Bool,
  double_indent_switch : Bool,
  word_at : (String, Int32) -> Bool,
) -> Conf {
  {
    indent_unit,
    statement_indent,
    json_mode: dialect is (Json | JsonLd),
    jsonld_mode: dialect is JsonLd,
    is_ts: dialect is TypeScript,
    track_scope,
    double_indent_switch,
    word_at,
    ty: "",
    content: "",
    cx_state: None,
    cx_stream: None,
    cx_marked: None,
    cx_style: None,
  }
}

///|
fn State::with_config(conf : Conf, base : Int32) -> State {
  {
    conf,
    tokenize: Base,
    last_type: "sof",
    cc: [],
    lexical: {
      indented: base - conf.indent_unit,
      column: 0,
      ty: "block",
      prev: None,
      info: None,
      align: Some(false),
      pos: 0,
    },
    local_vars: None,
    context: None,
    indented: base,
    fat_arrow_at: None,
  }
}

///|
/// Start an incremental document. Keep the same state to resolve local
/// bindings, comments, template substitutions and TypeScript contexts.
pub fn State::new(
  dialect~ : Dialect = JavaScript,
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  track_scope~ : Bool = true,
  statement_indent? : Int32,
  double_indent_switch~ : Bool = true,
) -> State {
  State::with_config(
    configuration(
      dialect, indent_unit, statement_indent, track_scope, double_indent_switch,
      default_word,
    ),
    base,
  )
}

///|
fn columns(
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
/// Highlight a single line using UTF-16 offsets at complete character boundaries.
///
/// ```mbt check
/// test {
///   let state = @javascript.State::new()
///   assert_eq(state.tokenize_line("let n = 1")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, self.line_reader(line, tab_size~)).collect()
}

///|
/// Read one token at a scalar-aligned UTF-16 offset in an immutable line.
/// An embedded mode can begin in the middle of the line and stop at its closing tag.
pub fn State::line_reader(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> (Int32) -> (Int32, String?) {
  let tab = if tab_size == 0 { 8 } else { tab_size }
  let mut col = 0
  let mut last = 0
  let stream : Cursor = {
    string: line,
    pos: 0,
    start: 0,
    line_start: 0,
    width: @tokenizer.scalar_width,
    indentation: () => {
      columns(line, 0, @tokenizer.whitespace_end(line, 0), 0, tab)
    },
    column: () => col,
  }
  start => {
    if start < last {
      col = 0
      last = 0
    }
    col = columns(line, last, start, col, tab)
    last = start
    stream.start = start
    stream.pos = start
    let style = self.read_token(stream)
    (stream.pos, style)
  }
}

///|
/// Preview indentation before tokenizing a line. Pass the text after its
/// leading whitespace, as the editor does. An open block comment or template
/// string delegates indentation to the editor.
///
/// ```mbt check
/// test {
///   let state = @javascript.State::new()
///   ignore(state.tokenize_line("if (x) {"))
///   assert_eq(state.indentation("}"), Some(0))
/// }
/// ```
pub fn State::indentation(self : State, text_after : String) -> Int32? {
  self.indent_after(text_after)
}

///|
/// Highlight a document in the chosen JavaScript, TypeScript or JSON dialect.
///
/// ```mbt check
/// test {
///   assert_eq(@javascript.tokenize("{}\r\n", dialect=Json).length(), 2)
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = JavaScript,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
