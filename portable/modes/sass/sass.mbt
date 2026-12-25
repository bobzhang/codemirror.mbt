///|
priv enum Tok {
  Base
  Url
  Comment(Int32, Bool)
  Str(UInt16, Bool)
  Interpolation(Tok)
}

///|
struct State {
  has : (@css.KeywordGroup, String) -> Bool
  indent_unit : Int32
  mut tokenizer : Tok
  mut scopes : Array[Int32]
  mut indent_count : Int32
  mut cursor_half : Bool
  mut prev_prop : String?
}

///|
fn indent(state : State) -> Unit {
  if state.indent_count == 0 && state.indent_unit != 0 {
    state.indent_count += 1
    let last_scope_offset = state.scopes.last().unwrap()
    state.scopes.push(last_scope_offset + state.indent_unit)
  }
}

///|
fn dedent(state : State) -> Unit {
  if state.scopes.length() <= 1 {
    return
  }
  ignore(state.scopes.pop())
}

///|
fn end_half(stream : Cursor, state : State) -> Unit {
  if stream.at_line_end() {
    state.cursor_half = false
  }
}

///|
fn State::remember_property(self : State, word : String) -> Unit {
  self.prev_prop = if (self.has)(PropertyPrefix, word) {
    Some(word)
  } else {
    None
  }
}

///|
fn token_base(stream : Cursor, state : State) -> String? {
  let ch = stream.line.get(stream.pos)
  // Comment
  if stream.match_str("/*") {
    state.tokenizer = Comment((stream.indentation)(), true)
    return run(state.tokenizer, stream, state)
  }
  if stream.match_str("//") {
    state.tokenizer = Comment((stream.indentation)(), false)
    return run(state.tokenizer, stream, state)
  }
  // Interpolation
  if stream.match_str("#{") {
    state.tokenizer = Interpolation(Base)
    return Some("operator")
  }
  // Strings
  if ch == Some('"') || ch == Some('\'') {
    ignore(stream.next())
    state.tokenizer = Str(ch.unwrap(), true)
    return Some("string")
  }
  if !state.cursor_half {
    // first half i.e. before : for key-value pairs, including selectors
    if ch == Some('-') {
      if stream.matches(Vendor) {
        return Some("meta")
      }
    }
    if ch == Some('.') {
      ignore(stream.next())
      if stream.matches(Name) {
        indent(state)
        return Some("qualifier")
      } else if stream.line.get(stream.pos) == Some('#') {
        indent(state)
        return Some("tag")
      }
    }
    if ch == Some('#') {
      ignore(stream.next())
      // ID selectors
      if stream.matches(Name) {
        indent(state)
        return Some("builtin")
      }
      if stream.line.get(stream.pos) == Some('#') {
        indent(state)
        return Some("tag")
      }
    }
    // Variables
    if ch == Some('$') {
      ignore(stream.next())
      ignore(stream.eat_word())
      return Some("variable-2")
    }
    // Numbers
    if stream.matches(Number) {
      return Some("number")
    }
    // Units
    if stream.matches(UnitName) {
      return Some("unit")
    }
    if stream.matches(Keyword) {
      return Some("keyword")
    }
    if stream.matches(UrlWord) && stream.line.get(stream.pos) == Some('(') {
      state.tokenizer = Url
      return Some("atom")
    }
    if ch == Some('=') {
      // Match shortcut mixin definition
      if stream.matches(MixinDef) {
        indent(state)
        return Some("meta")
      }
    }
    if ch == Some('+') {
      // Match shortcut mixin definition
      if stream.matches(MixinUse) {
        return Some("variable-3")
      }
    }
    if ch == Some('@') {
      if stream.match_str("@extend") {
        if !stream.matches(ExtendArg) {
          dedent(state)
        }
      }
    }
    // Indent Directives
    if stream.matches(Directive) {
      indent(state)
      return Some("def")
    }
    // Other Directives
    if ch == Some('@') {
      ignore(stream.next())
      ignore(stream.eat_word())
      return Some("def")
    }
    if stream.eat_word() {
      if stream.matches(PropertyValue, consume=false) {
        let word = stream.word()
        if state.prev_prop is Some(parent) &&
          (state.has)(Property, parent + "-" + word) {
          return Some("property")
        } else if (state.has)(Property, word) {
          state.remember_property(word)
          return Some("property")
        } else if (state.has)(FontProperty, word) {
          return Some("property")
        }
        return Some("tag")
      } else if stream.matches(Colon, consume=false) {
        indent(state)
        state.cursor_half = true
        state.remember_property(stream.word())
        return Some("property")
      } else if stream.matches(Comma, consume=false) {
        return Some("tag")
      } else {
        indent(state)
        return Some("tag")
      }
    }
    if ch == Some(':') {
      if stream.matches(Pseudo) {
        // could be a pseudo-element
        return Some("variable-3")
      }
      ignore(stream.next())
      state.cursor_half = true
      return Some("operator")
    }
  } else {
    if ch == Some('#') {
      ignore(stream.next())
      // Hex numbers
      if stream.matches(Hex) {
        end_half(stream, state)
        return Some("number")
      }
    }
    // Numbers
    if stream.matches(Number) {
      end_half(stream, state)
      return Some("number")
    }
    // Units
    if stream.matches(UnitName) {
      end_half(stream, state)
      return Some("unit")
    }
    if stream.matches(Keyword) {
      end_half(stream, state)
      return Some("keyword")
    }
    if stream.matches(UrlWord) && stream.line.get(stream.pos) == Some('(') {
      state.tokenizer = Url
      end_half(stream, state)
      return Some("atom")
    }
    // Variables
    if ch == Some('$') {
      ignore(stream.next())
      ignore(stream.eat_word())
      end_half(stream, state)
      return Some("variable-2")
    }
    // bang character for !important, !default, etc.
    if ch == Some('!') {
      ignore(stream.next())
      state.cursor_half = false
      return if stream.matches(BangWord) {
        Some("keyword")
      } else {
        Some("operator")
      }
    }
    if stream.matches(Operator) {
      end_half(stream, state)
      return Some("operator")
    }
    // attributes
    if stream.eat_word() {
      end_half(stream, state)
      let word = stream.word()
      if (state.has)(Value, word) {
        return Some("atom")
      } else if (state.has)(Color, word) {
        return Some("keyword")
      } else if (state.has)(Property, word) {
        state.remember_property(stream.word())
        return Some("property")
      } else {
        return Some("tag")
      }
    }
    if stream.at_line_end() {
      state.cursor_half = false
      return None
    }
  }
  if stream.matches(Operator) {
    return Some("operator")
  }
  // If we haven't returned by now, we move 1 character and return an error
  ignore(stream.next())
  None
}

///|
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
  match tok {
    Base => token_base(stream, state)
    Url => {
      let ch = stream.line.get(stream.pos)
      if ch == Some(')') {
        ignore(stream.next())
        state.tokenizer = Base
        Some("operator")
      } else if ch == Some('(') {
        ignore(stream.next())
        stream.eat_space()
        Some("operator")
      } else if ch == Some('\'') || ch == Some('"') {
        state.tokenizer = Str(stream.next().unwrap(), true)
        Some("string")
      } else {
        state.tokenizer = Str(')', false)
        Some("string")
      }
    }
    Comment(indentation, multi_line) => {
      if stream.sol() && (stream.indentation)() <= indentation {
        state.tokenizer = Base
        return token_base(stream, state)
      }
      if multi_line && stream.skip_to("*/") {
        ignore(stream.next())
        ignore(stream.next())
        state.tokenizer = Base
      } else {
        stream.pos = stream.line.length()
      }
      Some("comment")
    }
    Str(quote, greedy) => {
      let next_char = stream.next()
      let peek_char = stream.line.get(stream.pos)
      let previous_char = stream.line.get(stream.pos - 2)
      let ending_string = (next_char != Some('\\') && peek_char == Some(quote)) ||
        (next_char == Some(quote) && previous_char != Some('\\'))
      if ending_string {
        if next_char != Some(quote) && greedy {
          ignore(stream.next())
        }
        if stream.at_line_end() {
          state.cursor_half = false
        }
        state.tokenizer = Base
        Some("string")
      } else if next_char == Some('#') && peek_char == Some('{') {
        state.tokenizer = Interpolation(tok)
        ignore(stream.next())
        Some("operator")
      } else {
        Some("string")
      }
    }
    Interpolation(current) =>
      if stream.line.get(stream.pos) == Some('}') {
        ignore(stream.next())
        state.tokenizer = current
        Some("operator")
      } else {
        token_base(stream, state)
      }
  }
}

///|
pub fn State::with_tables(
  indent_unit : Int32,
  has : (@css.KeywordGroup, String) -> Bool,
) -> State {
  {
    has,
    indent_unit,
    tokenizer: Base,
    scopes: [0],
    indent_count: 0,
    cursor_half: false,
    prev_prop: if has(PropertyPrefix, "undefined") {
      Some("undefined")
    } else {
      None
    },
  }
}

///|
/// Start an indented Sass document using the built-in CSS word tables.
/// A nonpositive indentation unit keeps standalone scopes flat.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  State::with_tables(indent_unit.max(0), @css.has_keyword)
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  if stream.sol() {
    self.indent_count = 0
  }
  let style = run(self.tokenizer, stream, self)
  if stream.current_is("@return") || stream.current_is("}") {
    dedent(self)
  }
  if style is Some(_) {
    let width = (index_at(stream.line, stream.pos) -
    index_at(stream.line, stream.start)).max(0)
    let bound = stream.pos - width + self.indent_unit * self.indent_count
    // Keep the base scope for a signed embedded cursor before the physical line.
    if self.indent_unit >= 0 {
      while self.scopes.length() > 1 && self.scopes.last().unwrap() > bound {
        ignore(self.scopes.pop())
      }
    } else {
      self.scopes = self.scopes.filter(offset => offset <= bound)
      if self.scopes.is_empty() {
        self.scopes.push(0)
      }
    }
  }
  style
}

///|
/// Tokenize one line and retain property, indentation, comment and string state.
/// Spans use half-open UTF-16 offsets at whole Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @sass.State::new().tokenize_line(".panel")[0].style,
///     Some("qualifier"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let read = self.raw_line_reader(@tokenizer.Line::new(line, tab_size~))
  @lexer.spans_from_code_units(line, pos => {
    while true {
      let (end, style) = read(pos, pos)
      if end != pos {
        break (end, style)
      }
    } nobreak {
      abort("unreachable")
    }
  })
}

///|
/// Read one Sass callback, including a zero-width transition into a new state.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(source, (line, offset) => {
    let trailing_start = Some(
      source.whitespace_start(source.text.length()) + offset,
    )
    (start, pos) => {
      let cursor : Cursor = {
        line,
        start,
        pos,
        line_start: source.start + offset,
        trailing_start,
        indentation: () => source.indentation(),
        lower: (a, b) => @lexer.token_text(line, a, b).to_lower(),
      }
      let style = self.read(cursor)
      (cursor.pos, style)
    }
  })
}

///|
/// Highlight a Sass document, keeping all blank and trailing lines.
///
/// ```mbt check
/// test {
///   assert_eq(@sass.tokenize(".a\r\n").length(), 2)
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

///|
/// Indentation of the active Sass scope.
pub fn State::indentation(self : State) -> Int32? {
  self.scopes.last()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, scopes: self.scopes.copy(), }
}

///|
/// Read one raw token using the host's indentation and lowercasing callbacks.
pub fn State::read_token(
  self : State,
  line : StringView,
  start : Int32,
  pos : Int32,
  line_start : Int32,
  indentation : () -> Int32,
  lower : (Int32, Int32) -> String,
) -> (Int32, String?) {
  let cursor : Cursor = {
    line,
    start,
    pos,
    line_start,
    trailing_start: None,
    indentation,
    lower,
  }
  let style = self.read(cursor)
  (cursor.pos, style)
}
