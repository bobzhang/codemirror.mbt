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
/// Start a parser with a new scope and the same JavaScript mode configuration.
/// Embedded blocks of one mode share its last lexical classification.
pub fn State::fresh(self : State, base~ : Int32 = 0) -> State {
  State::with_config(self.conf, base)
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
  @tokenizer.spans(
    line,
    self.line_reader(@tokenizer.Line::new(line, tab_size~)),
  ).collect()
}

///|
/// Read one token at a scalar-aligned UTF-16 offset in an immutable line.
/// An embedded mode can begin in the middle of the line and stop at its closing tag.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.reader(source, raw=false)
  pos => read(pos, pos)
}

///|
/// Read one child transition at the current UTF-16 position while retaining
/// the enclosing token start. A transition can return an empty token.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, raw=true)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  raw~ : Bool,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let mut pos = 0
  let stream : Cursor = {
    string: line,
    pos: 0,
    start: 0,
    physical: source.physical_view(),
    line_start: source.start,
    closing_delimiter: (needle, from) => {
      source.closing_delimiter(needle, from, shared=raw)
    },
    find_literal: (needle, from) => {
      source.find_literal(needle, from, shared=raw)
    },
    block_trivia_end: if raw {
      pos => source.block_trivia_end(pos)
    } else {
      pos => @tokenizer.block_trivia_end(line, pos)
    },
    whitespace_end: () => source.whitespace_end(),
    width: if raw {
      _ => 1
    } else {
      @tokenizer.scalar_width
    },
    indentation: () => source.indentation(),
    column: () => @lexer.token_column(source, pos),
  }
  (start, at) => {
    pos = start
    stream.start = start
    stream.pos = at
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

///|
/// Advance the JavaScript parser past one expression supplied by an embedded mode.
pub fn State::skip_expression(self : State) -> Unit {
  ignore(parse_js(self, Some("atom"), "atom", "true", Cursor::empty()))
}

///|
/// The indentation of the current JavaScript lexical context.
pub fn State::lexical_indent(self : State) -> Int32 {
  self.lexical.indented
}

///|
fn Cursor::empty() -> Cursor {
  {
    string: "",
    physical: ""[:],
    find_literal: (_, _) => None,
    closing_delimiter: (_, _) => (None, false),
    block_trivia_end: _ => 0,
    pos: 0,
    start: 0,
    line_start: 0,
    whitespace_end: () => 0,
    column: () => 0,
    indentation: () => 0,
    width: _ => 1,
  }
}

///|
/// Prepare a mode with a word-character predicate and independent JSON and
/// TypeScript flags. Fresh documents reuse this parser configuration.
pub fn State::configured(
  dialect~ : Dialect,
  indent_unit~ : Int32,
  statement_indent? : Int32,
  track_scope~ : Bool,
  double_indent_switch~ : Bool,
  json~ : Bool,
  jsonld~ : Bool,
  word_at? : (String, Int32) -> Bool,
) -> State {
  let conf = configuration(
    dialect,
    indent_unit,
    statement_indent,
    track_scope,
    double_indent_switch,
    word_at.unwrap_or(default_word),
  )
  State::with_config({ ..conf, json_mode: json, jsonld_mode: jsonld, }, 0)
}
