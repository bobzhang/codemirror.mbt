///|
fn token_style(name : String) -> String {
  match name {
    "addition" => "positive"
    "attributes" => "attribute"
    "bold" => "strong"
    "cite" => "keyword"
    "code" => "atom"
    "definitionList" => "number"
    "deletion" => "negative"
    "div" => "punctuation"
    "em" => "em"
    "footnote" => "variable"
    "footCite" => "qualifier"
    "header" => "header"
    "html" => "comment"
    "image" => "string"
    "italic" => "em"
    "link" => "link"
    "linkDefinition" => "link"
    "list1" => "variable-2"
    "list2" => "variable-3"
    "list3" => "keyword"
    "notextile" => "string-2"
    "pre" => "operator"
    "p" => "property"
    "quote" => "bracket"
    "span" => "quote"
    "specialChar" => "tag"
    "strong" => "strong"
    "sub" => "builtin"
    "sup" => "builtin"
    "table" => "variable-3"
    "tableHeading" => "operator"
    _ => "undefined"
  }
}

///|
let active_style_names : Array[String] = [
  "addition", "bold", "cite", "code", "deletion", "em", "footCite", "image", "italic",
  "link", "span", "strong", "sub", "sup", "table", "tableHeading",
]

///|
priv enum M {
  NewLayout
  BlockType
  Text
  Attributes
  LayoutLength
  List
  Link
  LinkDefinition
  DefinitionList
  Html
  Table
  TableCell
  TableCellAttributes
  TableText
}

///|
struct State {
  mut phrase_search : PhraseSearch?
  mut mode : M
  mut layout_type : String?
  mut header : Int32?
  /// Boolean flags by name (phrase modifiers, spanningLayout, ...).
  flags : Map[String, Bool]
}

///|
fn flag(state : State, name : String) -> Bool {
  state.flags.get(name).unwrap_or(false)
}

///|
fn set_flag(state : State, name : String, v : Bool) -> Unit {
  state.flags[name] = v
}

///|
fn textile_disabled(state : State) -> String? {
  match state.layout_type {
    Some("notextile" | "code" | "pre" as t) => Some(token_style(t))
    t =>
      if flag(state, "notextile") {
        Some(
          token_style("notextile") +
          (match t {
            Some(t) => " " + token_style(t)
            None => ""
          }),
        )
      } else {
        None
      }
  }
}

///|
fn token_styles(state : State) -> String? {
  match textile_disabled(state) {
    Some(d) => return Some(d)
    None => ()
  }
  let styles = []
  match state.layout_type {
    Some(t) => styles.push(token_style(t))
    None => ()
  }
  for name in active_style_names {
    if flag(state, name) {
      styles.push(token_style(name))
    }
  }
  if state.layout_type == Some("header") {
    styles.push(
      token_style("header") +
      "-" +
      (match state.header {
        Some(h) => h.to_string()
        None => "undefined"
      }),
    )
  }
  if styles.length() > 0 {
    Some(styles.join(" "))
  } else {
    None
  }
}

///|
fn token_styles_with(state : State, extra : String) -> String? {
  match textile_disabled(state) {
    Some(d) => return Some(d)
    None => ()
  }
  match token_styles(state) {
    Some(t) => Some(t + " " + extra)
    None => Some(extra)
  }
}

///|
fn toggle_phrase_modifier(
  stream : Cursor,
  state : State,
  modifier : String,
  close_source : String,
  open_size : Int32,
) -> String? {
  let before = if stream.pos > open_size {
    stream.line.get(stream.pos - open_size - 1)
  } else {
    None
  }
  let after = stream.line.get(stream.pos)
  if flag(state, modifier) {
    if !(after is Some(c) && @lexer.ascii_word(c)) &&
      before is Some(c) &&
      !@tokenizer.is_space(c) {
      let style = token_styles(state)
      set_flag(state, modifier, false)
      return style
    }
  } else if !(before is Some(c) && @lexer.ascii_word(c)) &&
    after is Some(c) &&
    !@tokenizer.is_space(c) &&
    state.has_close(stream.line, stream.offset(), close_source) {
    set_flag(state, modifier, true)
    state.mode = Attributes
  }
  token_styles(state)
}

///|
fn handle_phrase_modifier(
  stream : Cursor,
  state : State,
  ch : UInt16?,
) -> String? {
  match ch {
    Some('_') =>
      if stream.eat('_') {
        toggle_phrase_modifier(stream, state, "italic", "__", 2)
      } else {
        toggle_phrase_modifier(stream, state, "em", "_", 1)
      }
    Some('*') =>
      if stream.eat('*') {
        toggle_phrase_modifier(stream, state, "bold", "**", 2)
      } else {
        toggle_phrase_modifier(stream, state, "strong", "*", 1)
      }
    Some('[') => {
      if stream.matches(FootCite) {
        set_flag(state, "footCite", true)
      }
      token_styles(state)
    }
    Some('(') if stream.matches(Special) =>
      token_styles_with(state, token_style("specialChar"))
    Some('<') if stream.matches(InlineHtml) =>
      token_styles_with(state, token_style("html"))
    Some('?') if stream.eat('?') =>
      toggle_phrase_modifier(stream, state, "cite", "??", 2)
    Some('=') if stream.eat('=') =>
      toggle_phrase_modifier(stream, state, "notextile", "==", 2)
    Some('-') if !stream.eat('-') =>
      toggle_phrase_modifier(stream, state, "deletion", "-", 1)
    Some('+') => toggle_phrase_modifier(stream, state, "addition", "+", 1)
    Some('~') => toggle_phrase_modifier(stream, state, "sub", "~", 1)
    Some('^') => toggle_phrase_modifier(stream, state, "sup", "^", 1)
    Some('%') => toggle_phrase_modifier(stream, state, "span", "%", 1)
    Some('@') => toggle_phrase_modifier(stream, state, "code", "@", 1)
    Some('!') => {
      let t = toggle_phrase_modifier(stream, state, "image", "!", 1)
      ignore(stream.matches(Url)) // optional Url portion
      t
    }
    _ => token_styles(state)
  }
}

///|
fn run(m : M, stream : Cursor, state : State) -> String? {
  match m {
    NewLayout => {
      if stream.matches(BlockLayout, consume=false) {
        set_flag(state, "spanningLayout", false)
        state.mode = BlockType
        return run(BlockType, stream, state)
      }
      let mut new_mode = None
      if textile_disabled(state) is None {
        if stream.matches(ListLayout, consume=false) {
          new_mode = Some(List)
        } else if stream.matches(DrawTable, consume=false) {
          new_mode = Some(Table)
        } else if stream.matches(LinkDef, consume=false) {
          new_mode = Some(LinkDefinition)
        } else if stream.matches(Definition) {
          new_mode = Some(DefinitionList)
        } else if stream.matches(HtmlLine, consume=false) {
          new_mode = Some(Html)
        }
      }
      let next = new_mode.unwrap_or(Text)
      state.mode = next
      run(next, stream, state)
    }
    BlockType => {
      state.layout_type = None
      let type_ = match stream.take(BlockName) {
        Some(m) => m
        None => {
          state.mode = Text
          return run(Text, stream, state)
        }
      }
      match type_ {
        ['h', _] => {
          state.layout_type = Some("header")
          state.header = Some(type_[1].to_int() - 48)
        }
        "bq" => state.layout_type = Some("quote")
        "bc" => state.layout_type = Some("code")
        ['f', 'n', ..] => state.layout_type = Some("footnote")
        "notextile" | "pre" | "div" | "table" => state.layout_type = Some(type_)
        _ => ()
      }
      state.mode = Attributes
      token_styles(state)
    }
    Text => {
      if stream.matches(TextChunk) {
        return token_styles(state)
      }
      let ch = stream.next()
      if ch == Some('"') {
        state.mode = Link
        return run(Link, stream, state)
      }
      handle_phrase_modifier(stream, state, ch)
    }
    Attributes => {
      state.mode = LayoutLength
      if stream.matches(Attrs) {
        token_styles_with(state, token_style("attributes"))
      } else {
        token_styles(state)
      }
    }
    LayoutLength => {
      if stream.eat('.') && stream.eat('.') {
        set_flag(state, "spanningLayout", true)
      }
      state.mode = Text
      token_styles(state)
    }
    List => {
      let depth = match stream.take(ListMark) {
        Some(m) => m.length()
        None => 0
      }
      let list_mod = (depth - 1) % 3
      state.layout_type = Some(
        if list_mod == 0 {
          "list1"
        } else if list_mod == 1 {
          "list2"
        } else {
          "list3"
        },
      )
      state.mode = Attributes
      token_styles(state)
    }
    Link => {
      state.mode = Text
      if stream.matches(LinkHead) {
        ignore(stream.matches(Nonspace))
        return token_styles_with(state, token_style("link"))
      }
      token_styles(state)
    }
    LinkDefinition => {
      stream.pos = stream.line.length()
      token_styles_with(state, token_style("linkDefinition"))
    }
    DefinitionList => {
      ignore(stream.matches(Definition))
      state.layout_type = Some("definitionList")
      if stream.matches(SpaceEnd) {
        set_flag(state, "spanningLayout", true)
      } else {
        state.mode = Attributes
      }
      token_styles(state)
    }
    Html => {
      stream.pos = stream.line.length()
      token_styles_with(state, token_style("html"))
    }
    Table => {
      state.layout_type = Some("table")
      state.mode = TableCell
      run(TableCell, stream, state)
    }
    TableCell => {
      if stream.matches(HeadingCell) {
        set_flag(state, "tableHeading", true)
      } else {
        ignore(stream.eat('|'))
      }
      state.mode = TableCellAttributes
      token_styles(state)
    }
    TableCellAttributes => {
      state.mode = TableText
      if stream.matches(CellAttrs) {
        token_styles_with(state, token_style("attributes"))
      } else {
        token_styles(state)
      }
    }
    TableText => {
      if stream.matches(TableChunk) {
        return token_styles(state)
      }
      if stream.line.get(stream.pos) == Some('|') {
        // end of cell
        state.mode = TableCell
        return token_styles(state)
      }
      let ch = stream.next()
      handle_phrase_modifier(stream, state, ch)
    }
  }
}

///|
fn State::read(self : State, stream : Cursor, sol : Bool) -> String? {
  let state = self
  if sol {
    state.mode = NewLayout
    set_flag(state, "tableHeading", false)
    if state.layout_type == Some("definitionList") &&
      flag(state, "spanningLayout") &&
      stream.matches(DefinitionEnd, consume=false) {
      set_flag(state, "spanningLayout", false)
    }
  }
  run(state.mode, stream, state)
}

///|
/// Apply the blank-line transition.
pub fn State::blank(self : State) -> Unit {
  let spanning = flag(self, "spanningLayout")
  let type_ = self.layout_type
  self.flags.clear()
  self.phrase_search = None
  self.layout_type = None
  self.header = None
  self.mode = NewLayout
  if spanning {
    self.layout_type = type_
    set_flag(self, "spanningLayout", true)
  }
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    mode: NewLayout,
    layout_type: None,
    header: None,
    flags: Map([]),
    phrase_search: None,
  }
}

///|
/// Highlight a Textile line and retain phrase modifiers and spanning block layouts.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    self.blank()
  }
  @lexer.spans_from_code_units(line, pos => {
    let cur : Cursor = { line: line[:], pos, }
    let mut style = self.read(cur, pos == 0)
    while cur.pos == pos {
      // Optional attributes, layout length and table cells hand off at the same offset.
      style = run(self.mode, cur, self)
    }
    (cur.pos, style)
  })
}

///|
/// A single Textile callback. Its tokenizer can hand off at the same position.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(source, (line, offset) => {
    (_, pos) => {
      let cur : Cursor = { line, pos, }
      let style = self.read(cur, pos == source.start + offset)
      (cur.pos, style)
    }
  })
}

///|
/// Highlight a Textile document with line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : StringView,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let cur : Cursor = { line, pos, }
  let style = self.read(cur, sol)
  (cur.pos, style)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, flags: self.flags.copy(), phrase_search: None, }
}
