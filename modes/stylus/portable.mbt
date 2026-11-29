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
pub fn State::new(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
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
  let line = source.text
  let words = self.conf.words(line)
  (start, pos) => {
    let stream : Stream = {
      string: line,
      words,
      start,
      pos,
      line_start: source.start,
      indent: () => source.indentation(),
      slice: (a, b) => {
        if a >= 0 &&
          b <= line.length() &&
          a < b &&
          (
            line[a].is_trailing_surrogate() ||
            line[b - 1].is_leading_surrogate()
          ) {
          "\uFFFD"
        } else {
          line.clamped_view(start=a, end=b).to_owned()
        }
      },
    }
    let style = self.read(stream)
    (stream.pos, style)
  }
}

///|
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(l => s.tokenize_line(l, tab_size~)).collect()
}
