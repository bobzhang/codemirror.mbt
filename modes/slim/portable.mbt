///|
/// An embedded filter reads one raw callback from its current physical line.
/// A reader returns an end offset and a style. It can yield an empty token
/// while changing its own state.
pub struct Filter {
  priv reader : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?)
  priv blank : () -> Unit
}

///|
pub fn Filter::new(
  reader : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?),
  blank~ : () -> Unit = () => (),
) -> Filter {
  { reader, blank, }
}

///|
priv enum Embedded {
  Ruby(@ruby.State)
  Other(Filter)
}

///|
fn Embedded::reader(
  self : Embedded,
  line : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  match self {
    Ruby(s) => s.raw_line_reader(line)
    Other(filter) => (filter.reader)(line)
  }
}

///|
pub struct State {
  priv model : SlimState[Embedded]
}

///|
pub fn State::new(
  indent_unit~ : Int32 = 2,
  resolve_filter? : (String) -> Filter?,
) -> State {
  fn fresh(name : String) -> Embedded {
    if name == "ruby" {
      return Ruby(@ruby.State::new(indent_unit~))
    }
    let filter = match name {
      "html" => {
        let s = @htmlmixed.State::new(indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "javascript" => {
        let s = @javascript.State::new(indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "css" | "less" | "scss" => {
        let dialect : @css.Dialect = match name {
          "less" => Less
          "scss" => Scss
          _ => Css
        }
        let s = @css.State::new(dialect~, indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "coffee" => {
        let s = @coffeescript.State::new(indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "erb" => {
        let s = @htmlembedded.State::new(script=Ruby, indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "sass" => {
        let s = @sass.State::new(indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "styl" => {
        let s = @stylus.State::new(indent_unit~)
        Filter::new(line => s.raw_line_reader(line))
      }
      "textile" => {
        let s = @textile.State::new()
        Filter::new(line => s.raw_line_reader(line), blank=() => {
          ignore(s.tokenize_line(""))
        })
      }
      "markdown" => {
        let s = @markdown.State::new(indent_unit~)
        // Slim hands Markdown a fresh StringStream for every callback, even on
        // the same line. Markdown uses that identity to reset its block state.
        Filter::new(line => s.raw_line_reader(line, detached_stream=true), blank=() => {
          ignore(s.tokenize_line(""))
        })
      }
      _ => Filter::new(line => (_, _) => (line.text.length(), None))
    }
    Other(filter)
  }
  {
    model: SlimState::new({
      fresh,
      filter: name => {
        if resolve_filter is Some(resolve) && resolve(name) is Some(filter) {
          Other(filter)
        } else {
          fresh(name)
        }
      },
      at_base: c => c is Ruby(s) && s.at_base(),
      has_parent: c => c is Ruby(s) && s.has_parent_context(),
    }),
  }
}

///|
/// Token spans have UTF-16 offsets and never split a supplementary character.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    if self.model.sub_state is Some(Other(s)) {
      (s.blank)()
    }
    return []
  }
  let source = @tokenizer.Line::new(line, tab_size~)
  // A named filter uses a detached stream. Ruby interpolations use the host
  // stream and must leave the current filter's line reader intact.
  let active : FixedArray[
    (Embedded, Int32?, (Int32, Int32) -> (Int32, String?))?,
  ] = FixedArray::make(2, None)
  let stream : Stream[Embedded] = {
    string: line,
    start: 0,
    pos: 0,
    line_start: 0,
    slice: (a, b) => @lexer.scalar_slice(line, a, b),
    token_column: at => source.column(at),
    column_at: at => source.column(at),
    find_column: (end, goal) => {
      let size = if tab_size == 0 { 8 } else { tab_size }
      let mut col = 0
      let mut i = 0
      while i < end && col < goal {
        col += if line[i] == '\t' {
          (size - col % size).min(goal - col)
        } else {
          1
        }
        i += 1
      }
      i
    },
    child: (child, s, offset) => {
      let origin = offset.unwrap_or(0)
      let slot = if offset is Some(_) { 1 } else { 0 }
      let read = match active[slot] {
        Some((prev, at, read)) if physical_equal(prev, child) && at == offset =>
          read
        _ => {
          let visible = if origin == 0 {
            source
          } else {
            @tokenizer.Line::new(
              line.clamped_view(start=origin).to_owned(),
              tab_size~,
            )
          }
          let read = child.reader(visible)
          active[slot] = Some((child, offset, read))
          read
        }
      }
      let (end, style) = read(s.start - origin, s.pos - origin)
      s.pos = end + origin
      style
    },
  }
  @lexer.spans_from_code_units(line, start => {
    stream.start = start
    stream.pos = start
    for _ in 0..<10 {
      let style = self.model.token(stream)
      if stream.pos > start {
        break (stream.pos, style)
      }
    } nobreak {
      abort("Slim mode did not advance")
    }
  })
}

///|
pub fn tokenize(
  text : String,
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 8,
  resolve_filter? : (String) -> Filter?,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(indent_unit~, resolve_filter?)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
