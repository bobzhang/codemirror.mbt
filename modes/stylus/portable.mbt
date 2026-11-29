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
  let source = @tokenizer.Line::new(line, tab_size~)
  let words = self.conf.words(line)
  @lexer.spans_from_code_units(line, pos => {
    let stream : Stream = {
      string: line,
      words,
      start: pos,
      pos,
      line_start: 0,
      indent: () => source.indentation(),
      slice: (a, b) => {
        if a < b &&
          (
            line[a].is_trailing_surrogate() ||
            line[b - 1].is_leading_surrogate()
          ) {
          "\uFFFD"
        } else {
          line[a:b].to_owned()
        }
      },
    }
    let style = self.read(stream)
    if stream.pos == pos {
      let next = self.read(stream)
      (stream.pos, next)
    } else {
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
