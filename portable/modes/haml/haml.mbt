///|
struct State {
  routing : Routing
  html : @htmlmixed.State
  ruby : @ruby.State
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    routing: Routing::new(),
    html: @htmlmixed.State::new(indent_unit~),
    ruby: @ruby.State::new(indent_unit~),
  }
}

///|
/// Highlight Haml declarations, continuing Ruby expressions and embedded HTML.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let html = self.html.raw_line_reader(source)
  let ruby = self.ruby.code_unit_reader(source)
  @lexer.spans_from_code_units(line, pos => {
    while true {
      let (end, style) = self.routing.read(
        line,
        pos,
        pos == 0,
        () => source.indentation(),
        at => html(pos, at),
        ruby,
        () => self.ruby.at_base(),
      )
      if end != pos {
        break (end, style)
      }
    } nobreak {
      abort("unreachable")
    }
  })
}

///|
/// Highlight a Haml template using line-relative UTF-16 offsets.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line, tab_size~)).collect()
}
