// Sass (indented syntax) mode (port of mode/sass/sass.js).

///|
using @js {type RegExp}

///|
let keywords_regexp : RegExp = RegExp::new(
  "^" + ["true", "false", "null", "auto"].join("|"),
)

///|
let op_regexp : RegExp = RegExp::new(
  "^" +
  [
    "\\(", "\\)", "=", ">", "<", "==", ">=", "<=", "\\+", "-", "\\!=", "/", "\\*",
    "%", "and", "or", "not", ";", "\\{", "\\}", ":",
  ].join("|"),
)

///|
let pseudo_elements_regexp : RegExp = RegExp::new("^::?[a-zA-Z_][\\w\\-]*")

///|
let end_space_re : RegExp = RegExp::new("\\s+$")

///|
let vendor_re : RegExp = RegExp::new("^-\\w+-")

///|
let name_re : RegExp = RegExp::new("^[\\w-]+")

///|
let word_re : RegExp = RegExp::new("[\\w-]")

///|
let number_re : RegExp = RegExp::new("^-?[0-9\\.]+")

///|
let unit_re : RegExp = RegExp::new("^(px|em|in)\\b")

///|
let url_re : RegExp = RegExp::new("^url")

///|
let mixin_def_re : RegExp = RegExp::new("^=[\\w-]+")

///|
let mixin_use_re : RegExp = RegExp::new("^\\+[\\w-]+")

///|
let extend_arg_re : RegExp = RegExp::new("\\s*[\\w]")

///|
let indent_directive_re : RegExp = RegExp::new(
  "^@(else if|if|media|else|for|each|while|mixin|function)",
)

///|
let prop_value_re : RegExp = RegExp::new(" *: *[\\w-\\+\\$#!\\(\"']")

///|
let colon_re : RegExp = RegExp::new(" *:")

///|
let comma_re : RegExp = RegExp::new(" *,")

///|
let hex_re : RegExp = RegExp::new("[0-9a-fA-F]{6}|[0-9a-fA-F]{3}")

///|
let bang_word_re : RegExp = RegExp::new("^[\\w]+")

///|
priv struct Tables {
  property_keywords : Map[String, Unit]
  color_keywords : Map[String, Unit]
  value_keywords : Map[String, Unit]
  font_properties : Map[String, Unit]
}

///|
priv enum Tok {
  Base
  Url
  Comment(Int32, Bool)
  Str(String, Bool)
  Interpolation(Tok)
}

///|
priv struct SassState {
  tables : Tables
  indent_unit : Int32
  mut tokenizer : Tok
  mut scopes : Array[Int32]
  mut indent_count : Int32
  mut cursor_half : Bool
  mut prev_prop : String?
}

///|
fn is_end_line(stream : @mode.StringStream) -> Bool {
  stream.peek() is None || stream.matches(end_space_re, consume=false)
}

///|
fn indent(state : SassState) -> Unit {
  if state.indent_count == 0 {
    state.indent_count += 1
    let last_scope_offset = state.scopes[0]
    state.scopes.insert(0, last_scope_offset + state.indent_unit)
  }
}

///|
fn dedent(state : SassState) -> Unit {
  if state.scopes.length() == 1 {
    return
  }
  ignore(state.scopes.remove(0))
}

///|
fn end_half(stream : @mode.StringStream, state : SassState) -> Unit {
  if is_end_line(stream) {
    state.cursor_half = false
  }
}

///|
fn token_base(stream : @mode.StringStream, state : SassState) -> String? {
  let tables = state.tables
  let ch = stream.peek().unwrap_or("")
  // Comment
  if stream.match_str("/*") {
    state.tokenizer = Comment(stream.indentation(), true)
    return run(state.tokenizer, stream, state)
  }
  if stream.match_str("//") {
    state.tokenizer = Comment(stream.indentation(), false)
    return run(state.tokenizer, stream, state)
  }
  // Interpolation
  if stream.match_str("#{") {
    state.tokenizer = Interpolation(Base)
    return Some("operator")
  }
  // Strings
  if ch == "\"" || ch == "'" {
    ignore(stream.next())
    state.tokenizer = Str(ch, true)
    return Some("string")
  }
  if !state.cursor_half {
    // first half i.e. before : for key-value pairs, including selectors
    if ch == "-" {
      if stream.matches(vendor_re) {
        return Some("meta")
      }
    }
    if ch == "." {
      ignore(stream.next())
      if stream.matches(name_re) {
        indent(state)
        return Some("qualifier")
      } else if stream.peek() == Some("#") {
        indent(state)
        return Some("tag")
      }
    }
    if ch == "#" {
      ignore(stream.next())
      // ID selectors
      if stream.matches(name_re) {
        indent(state)
        return Some("builtin")
      }
      if stream.peek() == Some("#") {
        indent(state)
        return Some("tag")
      }
    }
    // Variables
    if ch == "$" {
      ignore(stream.next())
      ignore(stream.eat_while_re(word_re))
      return Some("variable-2")
    }
    // Numbers
    if stream.matches(number_re) {
      return Some("number")
    }
    // Units
    if stream.matches(unit_re) {
      return Some("unit")
    }
    if stream.matches(keywords_regexp) {
      return Some("keyword")
    }
    if stream.matches(url_re) && stream.peek() == Some("(") {
      state.tokenizer = Url
      return Some("atom")
    }
    if ch == "=" {
      // Match shortcut mixin definition
      if stream.matches(mixin_def_re) {
        indent(state)
        return Some("meta")
      }
    }
    if ch == "+" {
      // Match shortcut mixin definition
      if stream.matches(mixin_use_re) {
        return Some("variable-3")
      }
    }
    if ch == "@" {
      if stream.match_str("@extend") {
        if !stream.matches(extend_arg_re) {
          dedent(state)
        }
      }
    }
    // Indent Directives
    if stream.matches(indent_directive_re) {
      indent(state)
      return Some("def")
    }
    // Other Directives
    if ch == "@" {
      ignore(stream.next())
      ignore(stream.eat_while_re(word_re))
      return Some("def")
    }
    if stream.eat_while_re(word_re) {
      if stream.matches(prop_value_re, consume=false) {
        let word = @js.to_lower(stream.current())
        let prop = state.prev_prop.unwrap_or("undefined") + "-" + word
        if tables.property_keywords.contains(prop) {
          return Some("property")
        } else if tables.property_keywords.contains(word) {
          state.prev_prop = Some(word)
          return Some("property")
        } else if tables.font_properties.contains(word) {
          return Some("property")
        }
        return Some("tag")
      } else if stream.matches(colon_re, consume=false) {
        indent(state)
        state.cursor_half = true
        state.prev_prop = Some(@js.to_lower(stream.current()))
        return Some("property")
      } else if stream.matches(comma_re, consume=false) {
        return Some("tag")
      } else {
        indent(state)
        return Some("tag")
      }
    }
    if ch == ":" {
      if stream.matches(pseudo_elements_regexp) {
        // could be a pseudo-element
        return Some("variable-3")
      }
      ignore(stream.next())
      state.cursor_half = true
      return Some("operator")
    }
  } else {
    if ch == "#" {
      ignore(stream.next())
      // Hex numbers
      if stream.matches(hex_re) {
        end_half(stream, state)
        return Some("number")
      }
    }
    // Numbers
    if stream.matches(number_re) {
      end_half(stream, state)
      return Some("number")
    }
    // Units
    if stream.matches(unit_re) {
      end_half(stream, state)
      return Some("unit")
    }
    if stream.matches(keywords_regexp) {
      end_half(stream, state)
      return Some("keyword")
    }
    if stream.matches(url_re) && stream.peek() == Some("(") {
      state.tokenizer = Url
      end_half(stream, state)
      return Some("atom")
    }
    // Variables
    if ch == "$" {
      ignore(stream.next())
      ignore(stream.eat_while_re(word_re))
      end_half(stream, state)
      return Some("variable-2")
    }
    // bang character for !important, !default, etc.
    if ch == "!" {
      ignore(stream.next())
      state.cursor_half = false
      return if stream.matches(bang_word_re) {
        Some("keyword")
      } else {
        Some("operator")
      }
    }
    if stream.matches(op_regexp) {
      end_half(stream, state)
      return Some("operator")
    }
    // attributes
    if stream.eat_while_re(word_re) {
      end_half(stream, state)
      let word = @js.to_lower(stream.current())
      if tables.value_keywords.contains(word) {
        return Some("atom")
      } else if tables.color_keywords.contains(word) {
        return Some("keyword")
      } else if tables.property_keywords.contains(word) {
        state.prev_prop = Some(@js.to_lower(stream.current()))
        return Some("property")
      } else {
        return Some("tag")
      }
    }
    if is_end_line(stream) {
      state.cursor_half = false
      return None
    }
  }
  if stream.matches(op_regexp) {
    return Some("operator")
  }
  // If we haven't returned by now, we move 1 character and return an error
  ignore(stream.next())
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : SassState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Url => {
      let ch = stream.peek()
      if ch == Some(")") {
        ignore(stream.next())
        state.tokenizer = Base
        Some("operator")
      } else if ch == Some("(") {
        ignore(stream.next())
        ignore(stream.eat_space())
        Some("operator")
      } else if ch == Some("'") || ch == Some("\"") {
        state.tokenizer = Str(stream.next().unwrap(), true)
        Some("string")
      } else {
        state.tokenizer = Str(")", false)
        Some("string")
      }
    }
    Comment(indentation, multi_line) => {
      if stream.sol() && stream.indentation() <= indentation {
        state.tokenizer = Base
        return token_base(stream, state)
      }
      if multi_line && stream.skip_to("*/") {
        ignore(stream.next())
        ignore(stream.next())
        state.tokenizer = Base
      } else {
        stream.skip_to_end()
      }
      Some("comment")
    }
    Str(quote, greedy) => {
      let next_char = stream.next()
      let peek_char = stream.peek()
      let previous_char = @js.str_char_at(stream.string, stream.pos - 2)
      let ending_string = (next_char != Some("\\") && peek_char == Some(quote)) ||
        (next_char == Some(quote) && previous_char != "\\")
      if ending_string {
        if next_char != Some(quote) && greedy {
          ignore(stream.next())
        }
        if is_end_line(stream) {
          state.cursor_half = false
        }
        state.tokenizer = Base
        Some("string")
      } else if next_char == Some("#") && peek_char == Some("{") {
        state.tokenizer = Interpolation(tok)
        ignore(stream.next())
        Some("operator")
      } else {
        Some("string")
      }
    }
    Interpolation(current) =>
      if stream.peek() == Some("}") {
        ignore(stream.next())
        state.tokenizer = current
        Some("operator")
      } else {
        token_base(stream, state)
      }
  }
}

///|
impl @mode.ModeState for SassState with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for SassState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.indent_count = 0
  }
  let style = run(state.tokenizer, stream, state)
  let current = stream.current()
  if current == "@return" || current == "}" {
    dedent(state)
  }
  if style is Some(_) {
    let start_of_token = stream.pos - current.length()
    let with_current_indent = start_of_token +
      state.indent_unit * state.indent_count
    state.scopes = state.scopes.filter(offset => offset <= with_current_indent)
  }
  style
}

///|
impl @mode.ModeState for SassState with fn indent(self, _text_after, _line) {
  Some(self.scopes[0])
}

///|
fn css_table(key : String) -> Map[String, Unit] {
  let m = Map([])
  match @mode.mime_spec("text/css") {
    Some(spec) =>
      match spec.get(key) {
        Some(Object(o)) =>
          for k, _ in o {
            m[k] = ()
          }
        _ => ()
      }
    None => ()
  }
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sass", (config, _) => {
    let tables : Tables = {
      property_keywords: css_table("propertyKeywords"),
      color_keywords: css_table("colorKeywords"),
      value_keywords: css_table("valueKeywords"),
      font_properties: css_table("fontProperties"),
    }
    @mode.Mode::new(
      "sass",
      _ => {
        let st : SassState = {
          tables,
          indent_unit: config.indent_unit,
          tokenizer: Base,
          scopes: [0],
          indent_count: 0,
          cursor_half: false,
          prev_prop: None,
        }
        st
      },
      has_indent=true,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-sass", @mode.ModeSpec::new("sass"))
}

///|
fn init {
  register()
}
