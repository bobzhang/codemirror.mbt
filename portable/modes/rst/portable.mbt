///|
priv enum Inner {
  Py(@python.State)
  TeX(@stex.State)
}

///|
struct State {
  base : Base[Inner]
}

///|
/// Start a reStructuredText document with its inline overlay and default
/// Python and TeX modes for examples, directives and math roles.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    base: Base::new(lang => {
      match lang {
        Python => Py(@python.State::new())
        Tex => TeX(@stex.State::new())
      }
    }),
  }
}

///|
/// Read one physical line, retaining directive, verbatim and inner-mode state.
/// Styles combine the base and inline markup as in the CodeMirror overlay.
/// Token spans enclose whole Unicode scalars at half-open UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(@rst.State::new().tokenize_line("====")[0].style, Some("header"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    // The editor forwards blank lines to the innermost active mode.
    let inner = self.base.active_inner()
    if inner is Some(TeX(tex)) {
      ignore(tex.tokenize_line(""))
    }
    return []
  }
  let source = @tokenizer.Line::new(line, tab_size~)
  let cursor : Cursor = {
    line,
    origin: 0,
    start: 0,
    pos: 0,
    names: { immutable: true, run: None, },
  }
  let mut last : (Inner, (Int32) -> (Int32, String?))? = None
  let embedded = (inner : Inner, input : Cursor) => {
    let read = match last {
      Some((cached, f)) if physical_equal(cached, inner) => f
      _ => {
        let f = match inner {
          Py(p) => p.line_reader(source)
          TeX(t) => t.line_reader(line)
        }
        last = Some((inner, f))
        f
      }
    }
    let (end, style) = read(input.pos)
    input.pos = end
    style
  }
  let mut base_end = 0
  let mut base_style = None
  let mut overlay_end = 0
  let mut overlay_style = None
  @lexer.spans_from_code_units(line, pos => {
    cursor.start = pos
    if base_end == pos {
      cursor.pos = pos
      base_style = self.base.read(cursor, embedded)
      while cursor.pos == pos {
        base_style = self.base.read(cursor, embedded)
      }
      base_end = cursor.pos
    }
    if overlay_end == pos {
      cursor.pos = pos
      overlay_style = overlay_token(cursor)
      overlay_end = cursor.pos
    }
    let style = match overlay_style {
      Some(k) => Some(base_style.unwrap_or("null") + " " + k)
      None => base_style
    }
    (base_end.min(overlay_end), style)
  })
}

///|
/// Highlight a document, preserving its empty and trailing lines.
///
/// ```mbt check
/// test {
///   assert_eq(@rst.tokenize("a\r\n\r").length(), 3)
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
