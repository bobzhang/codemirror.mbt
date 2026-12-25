///|
priv enum Child {
  Html(@htmlmixed.State)
  Css(@css.State)
  Js(@javascript.State)
  Plain
}

///|
/// The state of a Soy document, including its active embedded language.
struct State {
  model : Model[Child]
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  let css = @css.State::new(indent_unit~)
  let js = @javascript.State::new(
    indent_unit~,
    statement_indent=2 * indent_unit,
  )
  let conf : Config[Child] = {
    indent_unit,
    child: kind => {
      match kind {
        "text" | "attributes" | "uri" | "trusted_resource_uri" => Plain
        "css" => Css(css.fresh())
        "js" => Js(js.fresh())
        _ =>
          Html(
            @htmlmixed.State::new(indent_unit~, xml_options={
              "multilineTagIndentFactor": 2,
              "multilineTagIndentPastTag": false,
              "allowMissingTagName": true,
            }),
          )
      }
    },
    indent: (c, after, line) => {
      match c {
        Html(s) => Some(s.indent(after, full_line=line))
        Js(s) => Some(s.indentation(after))
        Css(s) => Some(Some(s.indent(after)))
        Plain => None
      }
    },
  }
  { model: Model::new(conf), }
}

///|
fn Child::reader(
  self : Child,
  line : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  match self {
    Html(s) => s.raw_line_reader(line)
    Js(s) => s.raw_line_reader(line)
    Css(s) => s.raw_line_reader(line)
    Plain => (_, _) => (line.text.length(), None)
  }
}

///|
/// Suggested indentation for text following any leading whitespace.
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  self.model.indent(after, full_line.unwrap_or(after))
}

///|
/// Emit scalar-aligned UTF-16 ranges for one physical line.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let mut active : (Child, Int32, Int32, (Int32, Int32) -> (Int32, String?))? = None
  let physical = @tokenizer.Line::new(line, tab_size~)
  let lookahead = Lookahead::new(line)
  let mut bounded : (Int32, Int32, @tokenizer.Line)? = None
  fn slice(start, end) {
    line.clamped_view(start~, end~).to_owned()
  }
  @lexer.spans_from_code_units(line, start => {
    let cursor : Stream = {
      lookahead,
      string: line,
      start,
      pos: start,
      line_start: 0,
      slice,
    }
    // Closing a nested record or union can unwind multiple parser frames at
    // one cursor. Only callbacks that neither consume input nor unwind count
    // toward the stalled-reader limit.
    for stalled = 0, depth = self.model.soy_state.length() {
      let style = token(cursor, self.model, (child, limit, hidden) => {
        let read = match active {
          Some((c, lim, origin, r)) if physical_equal(c, child) &&
            lim == limit &&
            origin == hidden => r
          _ => {
            // An HTML tag can change the virtual start while the next Soy
            // boundary stays put. Reuse the visible text and its physical map.
            let (from, visible) = match bounded {
              Some((first, end, source)) if end == limit => (first, source)
              _ => {
                let first = cursor.start
                let source = physical.segment(first, limit)
                bounded = Some((first, limit, source))
                (first, source)
              }
            }
            let segment = visible.segment_with_start(
              0,
              visible.text.length(),
              hidden - from,
            )
            let read_child = child.reader(segment)
            let r = (start, pos) => {
              let (end, style) = read_child(start - from, pos - from)
              (from + end, style)
            }
            active = Some((child, limit, hidden, r))
            r
          }
        }
        read(cursor.start, cursor.pos)
      })
      if cursor.pos > start {
        break (cursor.pos.min(line.length()), style)
      }
      let next_depth = self.model.soy_state.length()
      if next_depth < depth {
        continue 0, next_depth
      }
      if stalled >= 9 {
        break (start + 1, None)
      }
      continue stalled + 1, depth
    }
  })
}

///|
/// Tokenize a Soy document, preserving template scopes and child states.
pub fn tokenize(
  text : String,
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(indent_unit~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
