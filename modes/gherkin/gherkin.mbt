// Gherkin (Cucumber) mode (port of mode/gherkin/gherkin.js).

///|
priv struct GherkinState {
  mut line_number : Int32
  mut table_header_line : Bool
  allow_feature : Bool
  mut allow_background : Bool
  mut allow_scenario : Bool
  mut allow_steps : Bool
  mut allow_placeholders : Bool
  mut allow_multiline_argument : Bool
  mut in_multiline_string : Bool
  mut in_multiline_table : Bool
  mut in_keyword_line : Bool
}

///|
let rest_re : @js.RegExp = @js.RegExp::new("[^@\"<#]")

///|
impl @mode.ModeState for GherkinState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for GherkinState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.line_number += 1
    state.in_keyword_line = false
    if state.in_multiline_table {
      state.table_header_line = false
      if !stream.matches(res[0], consume=false) {
        state.allow_multiline_argument = false
        state.in_multiline_table = false
      }
    }
  }
  ignore(stream.eat_space())
  if state.allow_multiline_argument {
    // STRING
    if state.in_multiline_string {
      if stream.match_str("\"\"\"") {
        state.in_multiline_string = false
        state.allow_multiline_argument = false
      } else {
        ignore(stream.match_re(res[1]))
      }
      return Some("string")
    }
    // TABLE
    if state.in_multiline_table {
      if stream.matches(res[2]) {
        return Some("bracket")
      } else {
        ignore(stream.match_re(res[3]))
        return Some(if state.table_header_line { "header" } else { "string" })
      }
    }
    // DETECT START
    if stream.match_str("\"\"\"") {
      state.in_multiline_string = true
      return Some("string")
    } else if stream.match_str("|") {
      state.in_multiline_table = true
      state.table_header_line = true
      return Some("bracket")
    }
  }
  if stream.matches(res[4]) {
    // LINE COMMENT
    Some("comment")
  } else if !state.in_keyword_line && stream.matches(res[5]) {
    // TAG
    Some("tag")
  } else if !state.in_keyword_line &&
    state.allow_feature &&
    stream.matches(res[6]) {
    // FEATURE
    state.allow_scenario = true
    state.allow_background = true
    state.allow_placeholders = false
    state.allow_steps = false
    state.allow_multiline_argument = false
    state.in_keyword_line = true
    Some("keyword")
  } else if !state.in_keyword_line &&
    state.allow_background &&
    stream.matches(res[7]) {
    // BACKGROUND
    state.allow_placeholders = false
    state.allow_steps = true
    state.allow_background = false
    state.allow_multiline_argument = false
    state.in_keyword_line = true
    Some("keyword")
  } else if !state.in_keyword_line &&
    state.allow_scenario &&
    stream.matches(res[8]) {
    // SCENARIO OUTLINE
    state.allow_placeholders = true
    state.allow_steps = true
    state.allow_multiline_argument = false
    state.in_keyword_line = true
    Some("keyword")
  } else if state.allow_scenario && stream.matches(res[9]) {
    // EXAMPLES
    state.allow_placeholders = false
    state.allow_steps = true
    state.allow_background = false
    state.allow_multiline_argument = true
    Some("keyword")
  } else if !state.in_keyword_line &&
    state.allow_scenario &&
    stream.matches(res[10]) {
    // SCENARIO
    state.allow_placeholders = false
    state.allow_steps = true
    state.allow_background = false
    state.allow_multiline_argument = false
    state.in_keyword_line = true
    Some("keyword")
  } else if !state.in_keyword_line &&
    state.allow_steps &&
    stream.matches(res[11]) {
    // STEPS
    state.allow_placeholders = true
    state.allow_multiline_argument = true
    state.in_keyword_line = true
    Some("keyword")
  } else if state.allow_scenario && stream.matches(res[12]) {
    // RULE
    state.allow_placeholders = false
    state.allow_steps = true
    state.allow_background = false
    state.allow_multiline_argument = true
    Some("keyword")
  } else if state.allow_scenario && stream.matches(res[13]) {
    // EXAMPLE
    state.allow_placeholders = false
    state.allow_steps = true
    state.allow_background = false
    state.allow_multiline_argument = true
    Some("keyword")
  } else if stream.matches(res[14]) {
    // INLINE STRING
    Some("string")
  } else if state.allow_placeholders && stream.matches(res[15]) {
    // PLACEHOLDER
    Some("variable")
  } else {
    // Fall through
    ignore(stream.next())
    ignore(stream.eat_while_re(rest_re))
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gherkin", (_, _) => {
    @mode.Mode::new("gherkin", _ => {
      let st : GherkinState = {
        line_number: 0,
        table_header_line: false,
        allow_feature: true,
        allow_background: false,
        allow_scenario: false,
        allow_steps: false,
        allow_placeholders: false,
        allow_multiline_argument: false,
        in_multiline_string: false,
        in_multiline_table: false,
        in_keyword_line: false,
      }
      st
    })
  })
  @mode.define_mime("text/x-feature", @mode.ModeSpec::new("gherkin"))
}

///|
fn init {
  register()
}
