///|
/// The built-in C-like grammars. PHP denotes PHP source without HTML.
pub(all) enum Dialect {
  C
  Cpp
  Java
  CSharp
  Scala
  Kotlin
  Shader
  NesC
  ObjectiveC
  ObjectiveCpp
  Squirrel
  Ceylon
  Php
  Dart
}

///|
fn Dialect::key(d : Dialect) -> String {
  match d {
    C => "c"
    Cpp => "cpp"
    Java => "java"
    CSharp => "csharp"
    Scala => "scala"
    Kotlin => "kotlin"
    Shader => "shader"
    NesC => "nesc"
    ObjectiveC => "objectivec"
    ObjectiveCpp => "objectivecpp"
    Squirrel => "squirrel"
    Ceylon => "ceylon"
    Php => "php"
    Dart => "dart"
  }
}

///|
fn new_state(conf : Conf, base : Int32, ceylon_resume : Ref[Tok?]) -> State {
  {
    conf,
    ceylon_resume,
    tokenize: None,
    context: {
      indented: base - conf.indent_unit,
      column: 0,
      type_: "top",
      info: None,
      align: Some(false),
      prev: None,
    },
    indented: 0,
    start_of_line: true,
    prev_token: None,
    type_at_end_of_line: false,
    cpp11_raw_string_delim: "",
    tok_stack: [],
    interpolation_stack: [],
  }
}

///|
/// Start a document in the selected dialect, using the editor's indentation unit
/// and initial indentation column.
pub fn State::new(
  dialect~ : Dialect = C,
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
) -> State {
  let config = {
    ..dialects[dialect.key()],
    indent_unit,
    statement_indent_unit: indent_unit,
  }
  new_state(config, base, Ref(None))
}

///|
/// Whether the next token continues a lexical construct such as a string or
/// block comment. Embedded PHP recognizes its closing tag in base mode.
pub fn State::in_token(self : State) -> Bool {
  self.tokenize is Some(_)
}

///|
/// Whether the document has returned to the outermost parser context.
pub fn State::at_top(self : State) -> Bool {
  self.context.prev is None
}

///|
// Embedded readers may start on either code unit. Keep the full token text
// for suffix-sensitive word classes, replacing only unmatched boundary units.
fn scalar_slice(line : String, start : Int32, end : Int32) -> String {
  let a = slice_index(line, start)
  let b = slice_index(line, end)
  if b <= a {
    return ""
  }
  let cut_left = line[a].is_trailing_surrogate()
  let cut_right = line[b - 1].is_leading_surrogate()
  if !cut_left && !cut_right {
    return line[a:b].to_owned()
  }
  let first = a + (if cut_left { 1 } else { 0 })
  let last = b - (if cut_right { 1 } else { 0 })
  (if cut_left { "�" } else { "" }) +
  line[first:last].to_owned() +
  (if cut_right { "�" } else { "" })
}

///|
/// Bind the scanner to a source line for use by an embedding language. Supply
/// the UTF-16 offset of the next token. The returned end is exclusive.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.raw_line_reader(source)
  pos => {
    let mut result = read(pos, pos)
    while result.0 == pos && pos < source.text.length() {
      result = read(pos, pos)
    }
    result
  }
}

///|
/// Read one raw callback, including zero-width tokenizer handoffs, with
/// the physical token start supplied by the enclosing language.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let mut at = 0
  let c : Cursor = {
    physical: source.physical_view(),
    whitespace_start: end => {
      let origin = source.physical_view().start_offset()
      origin + source.whitespace_start(end - origin)
    },
    line,
    start: 0,
    pos: 0,
    line_start: source.start,
    slice: (start, end) => scalar_slice(line, start, end),
    indentation: () => source.indentation(),
    column: () => source.column(at),
    hook: None,
  }
  (start, pos) => {
    at = start
    c.start = start
    c.pos = pos
    let style = self.read(c)
    (c.pos, style)
  }
}

///|
/// Tokenize one source line into scalar-aligned half-open UTF-16 spans,
/// retaining strings, interpolation and indentation context for the next line.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(
    line,
    self.line_reader(@tokenizer.Line::new(line, tab_size~)),
  )
}

///|
/// Tokenize a document, retaining empty lines and line-relative offsets.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @clike.tokenize("int main()", dialect=Cpp)[0][0].style,
///     Some("type"),
///   )
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = C,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
