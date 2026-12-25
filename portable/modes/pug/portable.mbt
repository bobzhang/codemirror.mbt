///|
/// An embedded language reads raw tokens from the host's physical line. The
/// line's virtual start includes any indentation hidden by the Pug filter.
struct Filter {
  read : (@tokenizer.Line, String?) -> (Int32, Int32) -> (Int32, String?)
}

///|
/// Supply a filter that also reads the following physical line, including its
/// indentation. At the end of the document the second argument is `None`.
#alias(new, pending_deprecated="Use `Filter(...)` instead")
pub fn Filter::Filter(
  read : (@tokenizer.Line, String?) -> (Int32, Int32) -> (Int32, String?),
) -> Filter {
  { read, }
}

///|
struct State {
  model : PugState[Filter]
}

///|
/// Start a Pug document. The optional resolver can override embedded filters.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  resolve_filter? : (String) -> Filter?,
) -> State {
  fn js(base : Int32) -> Filter {
    let js = @javascript.State::new(indent_unit~, base~)
    Filter::new((line, _) => js.raw_line_reader(line))
  }
  fn resolve(name : String) -> ((Int32) -> Filter)? {
    if resolve_filter is Some(f) && f(name) is Some(filter) {
      return Some(_ => filter)
    }
    match name {
      "javascript"
      | "application/javascript"
      | "application/x-javascript"
      | "text/javascript"
      | "application/ecmascript"
      | "text/ecmascript" => Some(js)
      "htmlmixed" | "text/html" =>
        Some(_ => {
          let html = @htmlmixed.State::new(indent_unit~)
          Filter::new((line, _) => html.raw_line_reader(line))
        })
      "css" | "text/css" | "text/x-less" | "text/x-scss" =>
        Some(base => {
          let dialect : @css.Dialect = match name {
            "text/x-less" => Less
            "text/x-scss" => Scss
            _ => Css
          }
          let css = @css.State::new(indent_unit~, base~, dialect~)
          Filter::new((line, _) => css.raw_line_reader(line))
        })
      "markdown" | "text/markdown" | "text/x-markdown" =>
        Some(_ => {
          let md = @markdown.State::new(indent_unit~)
          Filter::new((line, next) => md.raw_line_reader(line, next_line?=next))
        })
      "coffeescript" | "text/x-coffeescript" =>
        Some(base => {
          let coffee = @coffeescript.State::new(indent_unit~, base~)
          Filter::new((line, _) => coffee.raw_line_reader(line))
        })
      "stylus" | "text/x-styl" =>
        Some(base => {
          let styl = @stylus.State::new(indent_unit~, base~)
          Filter::new((line, _) => styl.raw_line_reader(line))
        })
      "sass" | "text/x-sass" =>
        Some(_ => {
          let sass = @sass.State::new(indent_unit~)
          Filter::new((line, _) => sass.raw_line_reader(line))
        })
      _ => None
    }
  }
  { model: PugState::new(() => js(0), resolve), }
}

///|
/// Highlight a physical line, returning scalar-aligned spans with UTF-16 offsets.
/// Pass its unmodified successor for filters such as Markdown SETEXT headings.
pub fn State::tokenize_line(
  self : State,
  text : String,
  next_line? : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if text.is_empty() {
    return []
  }
  let line = @tokenizer.Line::new(text, tab_size~)
  let mut active : (Filter, Int32, (Int32, Int32) -> (Int32, String?))? = None
  let mut hidden : (Int32, Int32)? = None
  let s : Stream[Filter] = {
    text: () => text,
    start: 0,
    pos: 0,
    origin: () => 0,
    indentation: () => line.indentation(),
    hidden: columns => {
      if hidden is Some((old, at)) && old == columns {
        return at
      }
      let mut low = 0
      let mut high = columns.min(text.length())
      while low < high {
        let mid = low + (high - low) / 2
        if line.column(mid) < columns {
          low = mid + 1
        } else {
          high = mid
        }
      }
      hidden = Some((columns, low))
      low
    },
    child: (child, s, origin) => {
      let at = origin.unwrap_or(0)
      let read = match active {
        Some((prev, old, read)) if physical_equal(prev, child) && old == at =>
          read
        _ => {
          let source = if at == 0 {
            line
          } else {
            line.segment_with_start(0, text.length(), at)
          }
          let read = (child.read)(source, next_line)
          active = Some((child, at, read))
          read
        }
      }
      let (end, style) = read(s.start, s.pos)
      s.pos = end
      style
    },
  }
  @lexer.spans_from_raw_tokens(text, (start, pos) => {
    s.start = start
    s.pos = pos
    let token = self.model.token(s)
    (s.pos, token)
  })
}

///|
/// Tokenize a Pug document, preserving embedded language state across lines.
pub fn tokenize(
  text : String,
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 8,
  resolve_filter? : (String) -> Filter?,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(indent_unit~, resolve_filter?)
  let lines = @tokenizer.lines(text)
  let result = []
  let mut current = lines.next()
  while current is Some(line) {
    let next = lines.next()
    result.push(state.tokenize_line(line, next_line?=next, tab_size~))
    current = next
  }
  result
}
