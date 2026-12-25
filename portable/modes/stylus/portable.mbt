///|
fn new_state(conf : Conf, base : Int32) -> State {
  {
    conf,
    tokenize: None,
    state: "block",
    context: {
      type_: "block",
      indent: base,
      prev: None,
      line: { first_word: "", indent: 0, },
    },
  }
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
  new_state({ indent_unit, override_style: None, recent: None, }, base)
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let read = self.raw_line_reader(@tokenizer.Line::new(line, tab_size~))
  @lexer.spans_from_code_units(line, pos => {
    let (end, style) = read(pos, pos)
    if end == pos {
      read(pos, pos)
    } else {
      (end, style)
    }
  })
}

///|
/// Read one Stylus transition, including zero-width callbacks.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(source, (line, offset) => {
    let words = self.conf.words(line, leading=source.whitespace_end() + offset)
    (start, pos) => {
      let stream : Stream = {
        string: line,
        words,
        start,
        pos,
        line_start: source.start + offset,
        indent: () => source.indentation(),
        slice: (a, b) => @lexer.token_text(line, a, b),
      }
      let style = self.read(stream)
      (stream.pos, style)
    }
  })
}

///|
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(l => s.tokenize_line(l, tab_size~)).collect()
}
