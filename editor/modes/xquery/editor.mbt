///|
priv struct QuoteHint {
  units : String
  from : Int32
  hit : Int32?
}

///|
fn QuoteHint::new(line : String, from : Int32, hit : Int32?) -> QuoteHint {
  let end = match hit {
    None => line.length()
    Some(at) => if line[at] == '\'' { at + 2 } else { at + 1 }
  }
  { from, hit, units: line.unsafe_view(start=from, end~).to_owned(), }
}

///|
fn QuoteHint::applies(self : QuoteHint, line : String, from : Int32) -> Bool {
  let end = self.from + self.units.length()
  guard self.from <= from &&
    from <= self.hit.unwrap_or(end) &&
    end <= line.length() &&
    (self.hit is Some(_) || end == line.length()) else {
    return false
  }
  // A host can change its visible input in place. Compare only the suffix
  // whose units decide this query, including the delimiter or blocking quote.
  self.units
  .unsafe_view(start=from - self.from, end=self.units.length())
  .to_owned() ==
  line.unsafe_view(start=from, end~).to_owned()
}

///|
priv struct EditorState {
  lexer : State
  mut hint : (@mode.StringStream, QuoteHint)?
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { lexer: { ..self.lexer, stack: self.lexer.stack.copy(), }, hint: None, }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  if self.hint is Some((previous, _)) &&
    (stream.sol() || !physical_equal(previous, stream)) {
    self.hint = None
  }
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    quote_end: (quote, from) => {
      let line = stream.string
      if quote == '"' {
        return next_quote_boundary(line, quote, from)
      }
      if self.hint is Some((_, saved)) && saved.applies(line, from) {
        return saved.hit
      }
      let hit = next_quote_boundary(line, quote, from)
      self.hint = Some((stream, QuoteHint::new(line, from, hit)))
      hit
    },
  }
  let style = self.lexer.read(cursor)
  stream.pos = cursor.pos
  if stream.eol() {
    self.hint = None
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xquery", (_, _) => {
    @mode.Mode::new(
      "xquery",
      _ => ({ lexer: State::new(), hint: None, } : EditorState),
      block_comment_start="(:",
      block_comment_end=":)",
    )
  })
  @mode.define_mime("application/xquery", @mode.ModeSpec::new("xquery"))
}

///|
fn init {
  register()
}
