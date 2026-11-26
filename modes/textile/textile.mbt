// Textile mode (port of mode/textile/textile.js).

///|
using @js {type RegExp}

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
priv struct TxState {
  mut mode : M
  mut layout_type : String?
  mut header : Int32?
  /// Boolean flags by name (phrase modifiers, spanningLayout, ...).
  flags : Map[String, Bool]
}

///|
fn flag(state : TxState, name : String) -> Bool {
  state.flags.get(name).unwrap_or(false)
}

///|
fn set_flag(state : TxState, name : String, v : Bool) -> Unit {
  state.flags[name] = v
}

///|
fn textile_disabled(state : TxState) -> String? {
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
fn token_styles(state : TxState) -> String? {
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
fn token_styles_with(state : TxState, extra : String) -> String? {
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
let non_word_re : RegExp = RegExp::new("\\W")

///|
let non_space_re : RegExp = RegExp::new("\\S")

///|
fn toggle_phrase_modifier(
  stream : @mode.StringStream,
  state : TxState,
  modifier : String,
  close_source : String,
  open_size : Int32,
) -> String? {
  let char_before = if stream.pos > open_size {
    Some(@js.str_char_at(stream.string, stream.pos - open_size - 1))
  } else {
    None
  }
  let char_after = stream.peek()
  if flag(state, modifier) {
    if (char_after is None || non_word_re.matches(char_after.unwrap())) &&
      char_before is Some(b) &&
      b != "" &&
      non_space_re.matches(b) {
      let t = token_styles(state)
      set_flag(state, modifier, false)
      return t
    }
  } else if (match char_before {
      None => true
      Some(b) => b == "" || non_word_re.matches(b)
    }) &&
    char_after is Some(a) &&
    non_space_re.matches(a) &&
    stream.matches(
      RegExp::new("^.*\\S" + close_source + "(?:\\W|$)"),
      consume=false,
    ) {
    set_flag(state, modifier, true)
    state.mode = Attributes
  }
  token_styles(state)
}

///|
let foot_cite_re : RegExp = RegExp::new("\\d+\\]")

///|
let special_char_re : RegExp = RegExp::new("^(r|tm|c)\\)")

///|
let inline_html_re : RegExp = RegExp::new("(\\w+)[^>]+>[^<]+<\\/\\1>")

///|
let url_re : RegExp = RegExp::new("^:\\S+")

///|
fn handle_phrase_modifier(
  stream : @mode.StringStream,
  state : TxState,
  ch : String,
) -> String? {
  match ch {
    "_" =>
      if stream.eat("_") is Some(_) {
        toggle_phrase_modifier(stream, state, "italic", "__", 2)
      } else {
        toggle_phrase_modifier(stream, state, "em", "_", 1)
      }
    "*" =>
      if stream.eat("*") is Some(_) {
        toggle_phrase_modifier(stream, state, "bold", "\\*\\*", 2)
      } else {
        toggle_phrase_modifier(stream, state, "strong", "\\*", 1)
      }
    "[" => {
      if stream.matches(foot_cite_re) {
        set_flag(state, "footCite", true)
      }
      token_styles(state)
    }
    "(" if stream.matches(special_char_re) =>
      token_styles_with(state, token_style("specialChar"))
    "<" if stream.matches(inline_html_re) =>
      token_styles_with(state, token_style("html"))
    "?" if stream.eat("?") is Some(_) =>
      toggle_phrase_modifier(stream, state, "cite", "\\?\\?", 2)
    "=" if stream.eat("=") is Some(_) =>
      toggle_phrase_modifier(stream, state, "notextile", "==", 2)
    "-" if stream.eat("-") is None =>
      toggle_phrase_modifier(stream, state, "deletion", "-", 1)
    "+" => toggle_phrase_modifier(stream, state, "addition", "\\+", 1)
    "~" => toggle_phrase_modifier(stream, state, "sub", "~", 1)
    "^" => toggle_phrase_modifier(stream, state, "sup", "\\^", 1)
    "%" => toggle_phrase_modifier(stream, state, "span", "%", 1)
    "@" => toggle_phrase_modifier(stream, state, "code", "@", 1)
    "!" => {
      let t = toggle_phrase_modifier(
        stream, state, "image", "(?:\\([^\\)]+\\))?!", 1,
      )
      ignore(stream.match_re(url_re)) // optional Url portion
      t
    }
    _ => token_styles(state)
  }
}

///|
let space_end_re : RegExp = RegExp::new("\\s*$")

///|
let non_space_run_re : RegExp = RegExp::new("\\S+")

///|
fn run(m : M, stream : @mode.StringStream, state : TxState) -> String? {
  match m {
    NewLayout => {
      if stream.matches(re_type_layout, consume=false) {
        set_flag(state, "spanningLayout", false)
        state.mode = BlockType
        return run(BlockType, stream, state)
      }
      let mut new_mode = None
      if textile_disabled(state) is None {
        if stream.matches(re_list_layout, consume=false) {
          new_mode = Some(List)
        } else if stream.matches(re_draw_table, consume=false) {
          new_mode = Some(Table)
        } else if stream.matches(re_link_definition, consume=false) {
          new_mode = Some(LinkDefinition)
        } else if stream.matches(re_definition_list) {
          new_mode = Some(DefinitionList)
        } else if stream.matches(re_html, consume=false) {
          new_mode = Some(Html)
        }
      }
      let next = new_mode.unwrap_or(Text)
      state.mode = next
      run(next, stream, state)
    }
    BlockType => {
      state.layout_type = None
      let type_ = match stream.match_re(re_type) {
        Some(m) => m.text()
        None => {
          state.mode = Text
          return run(Text, stream, state)
        }
      }
      match re_header.match_str(type_) {
        Some(m) => {
          state.layout_type = Some("header")
          let digit = @js.str_char_at(m.text(), 1)
          state.header = Some(digit.code_unit_at(0).to_int() - 48)
        }
        None =>
          if re_bq.matches(type_) {
            state.layout_type = Some("quote")
          } else if re_bc.matches(type_) {
            state.layout_type = Some("code")
          } else if re_foot.matches(type_) {
            state.layout_type = Some("footnote")
          } else if re_notextile.matches(type_) {
            state.layout_type = Some("notextile")
          } else if re_pre.matches(type_) {
            state.layout_type = Some("pre")
          } else if re_div.matches(type_) {
            state.layout_type = Some("div")
          } else if re_table.matches(type_) {
            state.layout_type = Some("table")
          }
      }
      state.mode = Attributes
      token_styles(state)
    }
    Text => {
      if stream.matches(re_text) {
        return token_styles(state)
      }
      let ch = stream.next().unwrap_or("")
      if ch == "\"" {
        state.mode = Link
        return run(Link, stream, state)
      }
      handle_phrase_modifier(stream, state, ch)
    }
    Attributes => {
      state.mode = LayoutLength
      if stream.matches(re_attributes) {
        token_styles_with(state, token_style("attributes"))
      } else {
        token_styles(state)
      }
    }
    LayoutLength => {
      if stream.eat(".") is Some(_) && stream.eat(".") is Some(_) {
        set_flag(state, "spanningLayout", true)
      }
      state.mode = Text
      token_styles(state)
    }
    List => {
      let depth = match stream.match_re(re_list) {
        Some(m) => m.text().length()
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
      if stream.matches(re_link) {
        ignore(stream.match_re(non_space_run_re))
        return token_styles_with(state, token_style("link"))
      }
      token_styles(state)
    }
    LinkDefinition => {
      stream.skip_to_end()
      token_styles_with(state, token_style("linkDefinition"))
    }
    DefinitionList => {
      ignore(stream.match_re(re_definition_list))
      state.layout_type = Some("definitionList")
      if stream.matches(space_end_re) {
        set_flag(state, "spanningLayout", true)
      } else {
        state.mode = Attributes
      }
      token_styles(state)
    }
    Html => {
      stream.skip_to_end()
      token_styles_with(state, token_style("html"))
    }
    Table => {
      state.layout_type = Some("table")
      state.mode = TableCell
      run(TableCell, stream, state)
    }
    TableCell => {
      if stream.matches(re_table_heading) {
        set_flag(state, "tableHeading", true)
      } else {
        ignore(stream.eat("|"))
      }
      state.mode = TableCellAttributes
      token_styles(state)
    }
    TableCellAttributes => {
      state.mode = TableText
      if stream.matches(re_table_cell_attributes) {
        token_styles_with(state, token_style("attributes"))
      } else {
        token_styles(state)
      }
    }
    TableText => {
      if stream.matches(re_table_text) {
        return token_styles(state)
      }
      if stream.peek() == Some("|") {
        // end of cell
        state.mode = TableCell
        return token_styles(state)
      }
      let ch = stream.next().unwrap_or("")
      handle_phrase_modifier(stream, state, ch)
    }
  }
}

///|
impl @mode.ModeState for TxState with fn copy(self) {
  { ..self, flags: self.flags.copy(), }
}

///|
impl @mode.ModeState for TxState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.mode = NewLayout
    set_flag(state, "tableHeading", false)
    if state.layout_type == Some("definitionList") &&
      flag(state, "spanningLayout") &&
      stream.matches(re_definition_list_end, consume=false) {
      set_flag(state, "spanningLayout", false)
    }
  }
  run(state.mode, stream, state)
}

///|
impl @mode.ModeState for TxState with fn blank_line(self) {
  let spanning = flag(self, "spanningLayout")
  let type_ = self.layout_type
  self.flags.clear()
  self.layout_type = None
  self.header = None
  self.mode = NewLayout
  if spanning {
    self.layout_type = type_
    set_flag(self, "spanningLayout", true)
  }
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("textile", (_, _) => {
    @mode.Mode::new("textile", _ => {
      let st : TxState = {
        mode: NewLayout,
        layout_type: None,
        header: None,
        flags: Map([]),
      }
      st
    })
  })
  @mode.define_mime("text/x-textile", @mode.ModeSpec::new("textile"))
}

///|
fn init {
  register()
}
