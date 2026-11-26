// YAML mode (port of mode/yaml/yaml.js).

///|
using @js {type RegExp}

///|
let keyword_regex : RegExp = RegExp::new(
  "\\b((" + ["true", "false", "on", "off", "yes", "no"].join(")|(") + "))$",
  flags="i",
)

///|
let space_re : RegExp = RegExp::new("\\s")

///|
let string_re : RegExp = RegExp::new("^('([^']|\\\\.)*'?|\"([^\"]|\\\\.)*\"?)")

///|
let list_item_re : RegExp = RegExp::new("\\s*-\\s+")

///|
let bracket_re : RegExp = RegExp::new("^(\\{|\\}|\\[|\\])")

///|
let block_literal_re : RegExp = RegExp::new("^\\s*(\\||\\>)\\s*")

///|
let reference_re : RegExp = RegExp::new(
  "^\\s*(\\&|\\*)[a-z0-9\\._-]+\\b",
  flags="i",
)

///|
let number_re : RegExp = RegExp::new("^\\s*-?[0-9\\.\\,]+\\s?$")

///|
let inline_number_re : RegExp = RegExp::new("^\\s*-?[0-9\\.\\,]+\\s?(?=(,|}))")

///|
let key_re : RegExp = RegExp::new(
  "^\\s*(?:[,\\[\\]{}&*!|>'\"%@`][^\\s'\":]|[^\\s,\\[\\]{}#&*!|>'\"%@`])[^#:]*(?=:($|\\s))",
)

///|
let pair_sep_re : RegExp = RegExp::new("^:\\s*")

///|
priv struct YamlState {
  mut pair : Bool
  mut pair_start : Bool
  mut key_col : Int32
  mut inline_pairs : Int32
  mut inline_list : Int32
  mut literal : Bool
  mut escaped : Bool
}

///|
impl @mode.ModeState for YamlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for YamlState with fn token(self, stream) {
  let state = self
  let ch = stream.peek().unwrap_or("")
  let esc = state.escaped
  state.escaped = false
  // comments
  if ch == "#" &&
    (
      stream.pos == 0 ||
      space_re.matches(@js.str_char_at(stream.string, stream.pos - 1))
    ) {
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.matches(string_re) {
    return Some("string")
  }
  if state.literal && stream.indentation() > state.key_col {
    stream.skip_to_end()
    return Some("string")
  } else if state.literal {
    state.literal = false
  }
  if stream.sol() {
    state.key_col = 0
    state.pair = false
    state.pair_start = false
    // document start
    if stream.match_str("---") {
      return Some("def")
    }
    // document end
    if stream.match_str("...") {
      return Some("def")
    }
    // array list item
    if stream.matches(list_item_re) {
      return Some("meta")
    }
  }
  // inline pairs/lists
  if stream.matches(bracket_re) {
    if ch == "{" {
      state.inline_pairs += 1
    } else if ch == "}" {
      state.inline_pairs -= 1
    } else if ch == "[" {
      state.inline_list += 1
    } else {
      state.inline_list -= 1
    }
    return Some("meta")
  }
  // list separator
  if state.inline_list > 0 && !esc && ch == "," {
    ignore(stream.next())
    return Some("meta")
  }
  // pairs separator
  if state.inline_pairs > 0 && !esc && ch == "," {
    state.key_col = 0
    state.pair = false
    state.pair_start = false
    ignore(stream.next())
    return Some("meta")
  }
  // start of value of a pair
  if state.pair_start {
    // block literals
    if stream.matches(block_literal_re) {
      state.literal = true
      return Some("meta")
    }
    // references
    if stream.matches(reference_re) {
      return Some("variable-2")
    }
    // numbers
    if state.inline_pairs == 0 && stream.matches(number_re) {
      return Some("number")
    }
    if state.inline_pairs > 0 && stream.matches(inline_number_re) {
      return Some("number")
    }
    // keywords
    if stream.matches(keyword_regex) {
      return Some("keyword")
    }
  }
  // pairs (associative arrays) -> key
  if !state.pair && stream.matches(key_re) {
    state.pair = true
    state.key_col = stream.indentation()
    return Some("atom")
  }
  if state.pair && stream.matches(pair_sep_re) {
    state.pair_start = true
    return Some("meta")
  }
  // nothing found, continue
  state.pair_start = false
  state.escaped = ch == "\\"
  ignore(stream.next())
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yaml", (_, _) => {
    @mode.Mode::new(
      "yaml",
      _ => {
        let st : YamlState = {
          pair: false,
          pair_start: false,
          key_col: 0,
          inline_pairs: 0,
          inline_list: 0,
          literal: false,
          escaped: false,
        }
        st
      },
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-yaml", @mode.ModeSpec::new("yaml"))
  @mode.define_mime("text/yaml", @mode.ModeSpec::new("yaml"))
}

///|
fn init {
  register()
}
