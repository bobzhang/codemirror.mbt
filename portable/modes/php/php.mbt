///|
struct State {
  html : @htmlmixed.State
  routing : Routing[@clike.State]
  indent_unit : Int32
}

///|
/// Start an HTML document with embedded PHP or a document already in PHP.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  start_open~ : Bool = false,
  indent_unit~ : Int32 = 2,
) -> State {
  {
    html: @htmlmixed.State::new(indent_unit~),
    indent_unit,
    routing: {
      inside: start_open,
      php: if start_open {
        Some(@clike.State::new(dialect=Php, indent_unit~))
      } else {
        None
      },
      pending: None,
      in_token: p => p.in_token(),
      at_top: p => p.at_top(),
    },
  }
}

///|
/// Highlight one line using the active HTML, JavaScript, CSS or PHP parser.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let html = self.html.raw_line_reader(source)
  let mut active : (@clike.State, (Int32) -> (Int32, String?))? = None
  let start_php = () => {
    @clike.State::new(
      dialect=Php,
      indent_unit=self.indent_unit,
      base=self.html.indent("").unwrap_or(0),
    )
  }
  @lexer.spans_from_code_units(line, pos => {
    let read_php = p => {
      let read = match active {
        Some((child, read)) if physical_equal(child, p) => read
        _ => {
          let read = p.line_reader(source)
          active = Some((p, read))
          read
        }
      }
      read(pos)
    }
    while true {
      let (end, style) = self.routing.read(
        line,
        pos,
        pos == 0,
        start_php,
        read_php,
        () => html(pos, pos),
        end => line.unsafe_view(start=pos, end~),
      )
      if end > pos {
        break (end, style)
      }
    } nobreak {
      abort("unreachable")
    }
  })
}

///|
/// Preview indentation with the active child or the enclosing HTML for a close tag.
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  if self.routing.inside &&
    !after.has_prefix("?>") &&
    self.routing.php is Some(p) {
    p.indent_hint(after)
  } else {
    self.html.indent(after, full_line?)
  }
}

///|
/// Tokenize an HTML/PHP document into line-relative UTF-16 spans.
pub fn tokenize(
  text : String,
  start_open~ : Bool = false,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(start_open~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
