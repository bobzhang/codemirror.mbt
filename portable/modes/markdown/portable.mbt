///|
/// A fresh stateful highlighter for a fenced block. Its tokens use UTF-16
/// offsets relative to the line, including any leading indentation. Markdown
/// preserves the styles and scalar-aligned spans supplied by the resolver.
pub struct FencedMode {
  tokenize_line : (String, Int32) -> Array[@tokenizer.Span]
  priv raw : ((@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?))?
  indent : (String, String?) -> Int32?
}

///|
/// A whole-line tokenizer receives each physical content line, including blank lines.
#alias(new, pending_deprecated="Use `FencedMode(...)` instead")
pub fn FencedMode::FencedMode(
  tokenize_line : (String, Int32) -> Array[@tokenizer.Span],
  indent~ : (String, String?) -> Int32? = (_, _) => None,
) -> FencedMode {
  { tokenize_line, indent, raw: None, }
}

///|
/// Supply an incremental reader when a surrounding language may consume
/// parts of the same line (such as a Ruby interpolation in a Slim filter).
/// The callback receives signed UTF-16 offsets relative to the same input
/// fragment on every retry. A custom scanner that rewinds before zero can read
/// its physical prefix with Line::physical_view and translate offsets when
/// delegating to a reader of that prefix. Markdown handles blank lines itself.
pub fn FencedMode::from_reader(
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?),
  indent~ : (String, String?) -> Int32? = (_, _) => None,
) -> FencedMode {
  {
    raw: Some(read),
    indent,
    tokenize_line: (text, tab_size) => {
      let token = read(@tokenizer.Line::new(text, tab_size~))
      @lexer.spans_from_raw_tokens(text, token)
    },
  }
}

///|
fn FencedMode::line_reader(
  self : FencedMode,
  line : String,
  tab_size : Int32,
) -> (Int32) -> (Int32, String?) {
  let spans = (self.tokenize_line)(line, tab_size)
  let mut index = 0
  pos => {
    if index > 0 && spans[index - 1].end > pos {
      index = match spans.binary_search_by(span => span.end.compare(pos)) {
        Ok(i) => i + 1
        Err(i) => i
      }
    }
    while index < spans.length() && spans[index].end <= pos {
      index += 1
    }
    guard index < spans.length() else { return (line.length(), None) }
    let span = spans[index]
    if pos < span.start {
      (span.start, None)
    } else {
      (span.end, span.style)
    }
  }
}

///|
priv struct Builtin {
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?)
  indent : (String, String?) -> Int32?
  html_ended : () -> Bool
}

///|
priv enum Child {
  Raw(Builtin)
  Custom(FencedMode)
}

///|
fn html_child(indent_unit : Int32) -> Child {
  let html = @htmlmixed.State::new(indent_unit~)
  Raw({
    read: source => html.raw_line_reader(source),
    indent: (after, full_line) => html.indent(after, full_line?),
    html_ended: () => html.at_document_level(),
  })
}

///|
struct State {
  markdown : MdState[Child]
  mut current_reader : Ref[Unit]?
  mut heading : (String, Int32?)?
  mut definition : (String, Int32, (Int32, Int32)?)?
}

///|
/// A prefix is a link definition after the colon and through the first line
/// separator. Sibling windows share these bounds and only grow the search.
fn State::has_definition(
  self : State,
  line : StringView,
  leading : Int32,
) -> Bool {
  guard line.get(leading) == Some('[') else { return false }
  let physical = line.data()
  let end = line.length()
  let checked = match self.definition {
    Some((last, checked, range)) if physical_equal(last, physical) => {
      if checked >= end {
        self.definition = Some((physical, checked, range))
        return range is Some((lo, hi)) && end >= lo && end <= hi
      }
      checked
    }
    _ => 0
  }
  let limit = end.max(checked + checked.min(physical.length() - checked))
  let range = definition_bounds(
    physical.unsafe_view(start=0, end=limit),
    leading,
  )
  self.definition = Some((physical, limit, range))
  range is Some((lo, hi)) && end >= lo && end <= hi
}

///|
fn State::heading_after(self : State, next : String?) -> Int32? {
  guard next is Some(text) else { return None }
  let level = match self.heading {
    Some((previous, level)) if physical_equal(previous, text) => level
    _ => next_heading(Some(text))
  }
  self.heading = Some((text, level))
  level
}

///|
let json_mime_re : @string.Regex = re"^[A-Za-z0-9_\-]+/[A-Za-z0-9_\-]+\+json$"

///|
fn builtin_fence(name : String, indent_unit : Int32) -> Child? {
  // mode/meta folds display names and aliases, then the mode registry looks
  // up the resulting mode or MIME key using its original case.
  let spec = match name.to_lower() {
    "javascript" | "js" | "node" | "ecmascript" => "text/javascript"
    "typescript" | "ts" => "application/typescript"
    "json" | "json5" => "application/json"
    "jsonld" | "json-ld" => "application/ld+json"
    "css" => "text/css"
    "less" => "text/x-less"
    "scss" => "text/x-scss"
    "closure stylesheets (gss)" => "text/x-gss"
    "html" | "xhtml" => "text/html"
    _ => name
  }
  let dialect : @javascript.Dialect? = match spec {
    "text/javascript"
    | "text/ecmascript"
    | "application/javascript"
    | "application/x-javascript"
    | "application/ecmascript" => Some(JavaScript)
    "text/typescript" | "application/typescript" => Some(TypeScript)
    "application/json" | "application/x-json" | "application/manifest+json" =>
      Some(Json)
    "application/ld+json" => Some(JsonLd)
    _ if spec.has_suffix("+json") && json_mime_re.execute(spec[:]) is Some(_) =>
      Some(Json)
    _ => None
  }
  if dialect is Some(dialect) {
    let js = @javascript.State::new(dialect~, indent_unit~)
    return Some(
      Raw({
        read: source => js.raw_line_reader(source),
        indent: (after, _) => js.indentation(after),
        html_ended: () => false,
      }),
    )
  }
  let css_dialect : @css.Dialect? = match spec {
    "text/css" => Some(Css)
    "text/x-scss" => Some(Scss)
    "text/x-less" => Some(Less)
    "text/x-gss" => Some(Gss)
    _ => None
  }
  if css_dialect is Some(dialect) {
    let css = @css.State::new(dialect~, indent_unit~)
    return Some(
      Raw({
        read: source => css.raw_line_reader(source),
        indent: (after, _) => Some(css.indent(after)),
        html_ended: () => false,
      }),
    )
  }
  match spec {
    "htmlmixed" | "text/html" => Some(html_child(indent_unit))
    _ => None
  }
}

///|
/// Start a Markdown document. The optional resolver can supply a fresh state
/// for each fence. Built-in names cover JavaScript, TypeScript, JSON, CSS and
/// HTML. An unrecognized fence gets the Markdown code style.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  options~ : Map[String, Json] = {},
  indent_unit~ : Int32 = 2,
  resolve_fence~ : (String) -> FencedMode? = _ => None,
) -> State {
  let start_fence = (name : String) => {
    match resolve_fence(name) {
      Some(custom) => Some(Custom(custom))
      None => builtin_fence(name, indent_unit)
    }
  }
  {
    heading: None,
    definition: None,
    current_reader: None,
    markdown: MdState::new(
      Conf::new(
        options,
        () => html_child(indent_unit),
        start_fence,
        child => {
          match child {
            Raw(m) => (m.html_ended)()
            Custom(_) => false
          }
        },
        false,
      ),
    ),
  }
}

///|
/// Read a physical line. A SETEXT underline on the following line changes the
/// current line's style, so pass that line when it is available.
pub fn State::tokenize_line(
  self : State,
  text : String,
  next_line? : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let read = self.raw_line_reader(
    @tokenizer.Line::new(text, tab_size~),
    next_line?,
  )
  if text.is_empty() {
    ignore(read(0, 0))
    return []
  }
  @lexer.spans_from_raw_tokens(text, read)
}

///|
/// Read one Markdown transition on a physical line. A host can retain its
/// original token start and handle zero-width transitions. Set `detached_stream`
/// when the host constructs a distinct stream for each token of the same line.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
  next_line? : String,
  detached_stream~ : Bool = false,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(source, (text, offset) => {
    let mut raw : (Builtin, (Int32, Int32) -> (Int32, String?))? = None
    let mut expanded : @tokenizer.Line? = None
    let mut fenced : (FencedMode, (Int32, Int32) -> (Int32, String?))? = None
    // Detached streams share the immutable line but reset the Markdown paragraph
    // on each callback. Keep the three whole-line predicates with this reader.
    let leading = source.whitespace_end() + offset
    let blank = leading == text.length()
    fn custom_reader(mode : FencedMode) -> (Int32, Int32) -> (Int32, String?) {
      if fenced is Some((saved, read)) && physical_equal(saved, mode) {
        return read
      }
      let read = match mode.raw {
        Some(open_) => {
          // Preserve the callback's pending state when a retry rewinds.
          let read = open_(source)
          (start, pos) => {
            let (end, style) = read(start - offset, pos - offset)
            (end + offset, style)
          }
        }
        None => {
          if blank {
            ignore(blank_line(self.markdown))
          }
          let read = mode.line_reader(text.to_owned(), source.tab_size())
          (_, pos) => read(pos)
        }
      }
      fenced = Some((mode, read))
      read
    }
    let ahead = Lookahead::new(text)
    let definition = @lazy.Lazy(() => self.has_definition(text, leading))
    let heading = @lazy.Lazy(() => self.heading_after(next_line))
    let reader_id : Ref[Unit] = { val: (), }
    let cursor : Cursor[Child] = {
      string: text,
      host_line: None,
      line_start: source.start + offset,
      pos: 0,
      start: 0,
      lookahead: () => ahead,
      is_blank: () => blank,
      has_link_definition: () => definition.force(),
      next_heading: () => heading.force(),
      visual_column: at => source.column(at - offset),
      delegate: (child, start, pos) => {
        match child {
          Raw(s) => {
            // A child sees positions relative to its own input. A rewind across
            // the left edge makes the formerly hidden prefix part of that input.
            if offset > 0 && pos < offset && expanded is None {
              expanded = Some(
                @tokenizer.Line::new(
                  text.to_owned(),
                  tab_size=source.tab_size(),
                  start=source.start + offset,
                ),
              )
              raw = None
            }
            let (input, first) = match expanded {
              Some(full) => (full, 0)
              None => (source, offset)
            }
            let read = match raw {
              Some((state, read)) if physical_equal(state, s) => read
              _ => {
                let fn_ = (s.read)(input)
                raw = Some((s, fn_))
                fn_
              }
            }
            let (end, style) = read(start - first, pos - first)
            (start, end + first, style)
          }
          Custom(mode) => {
            let (end, style) = custom_reader(mode)(start, pos)
            (start, end, style)
          }
        }
      },
    }
    (start, pos) => {
      if blank &&
        self.markdown.local_state is Some(Custom(child)) &&
        child.raw is None {
        // A whole-line custom child owns whitespace too, including an empty line.
        self.current_reader = None
        return custom_reader(child)(start, pos)
      }
      cursor.start = start
      cursor.pos = pos
      let same_line = !detached_stream &&
        self.markdown.this_line.is_blank is Some(_) &&
        self.current_reader is Some(previous) &&
        physical_equal(previous, reader_id)
      self.current_reader = Some(reader_id)
      let style = self.markdown.read(cursor, same_line)
      (cursor.pos, style)
    }
  })
}

///|
/// Predict indentation when the active HTML or fenced mode provides it.
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  match self.markdown.active_child() {
    Some(Raw(m)) => (m.indent)(after, full_line)
    Some(Custom(m)) => (m.indent)(after, full_line)
    None => None
  }
}

///|
/// Highlight a complete document, providing one-line lookahead for SETEXT
/// headings and continuing nested language state over physical lines.
pub fn tokenize(
  text : String,
  options~ : Map[String, Json] = {},
  tab_size~ : Int32 = 8,
  resolve_fence~ : (String) -> FencedMode? = _ => None,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(options~, resolve_fence~)
  let lines = @tokenizer.lines(text)
  let result = []
  let mut current = lines.next()
  while current is Some(line) {
    let next_line = lines.next()
    result.push(state.tokenize_line(line, next_line?, tab_size~))
    current = next_line
  }
  result
}
