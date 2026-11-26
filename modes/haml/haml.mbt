// Haml mode (port of mode/haml/haml.js), with embedded Ruby and HTML.

///|
using @js {type RegExp}

///|
priv enum Tok {
  Html
  Ruby
  RubyInQuote(String)
}

///|
priv struct Conf {
  html_mode : @mode.Mode
  ruby_mode : @mode.Mode
}

///|
priv struct HamlState {
  conf : Conf
  html_state : &@mode.ModeState
  ruby_state : &@mode.ModeState
  mut indented : Int32
  mut previous_style : String?
  mut previous_indented : Int32
  mut tokenize : Tok
  mut start_of_line : Bool
}

///|
let assign_tag_re : RegExp = RegExp::new("^%[\\w:#\\.]+=")

///|
let tag_re : RegExp = RegExp::new("^%[\\w:]+")

///|
let attribute_re : RegExp = RegExp::new("[\\w-#\\.]*")

///|
let ruby_hash_re : RegExp = RegExp::new("^\\{%.*")

///|
fn ruby_depth(st : &@mode.ModeState) -> Int32 {
  match st.get("tokenize") {
    Array(a) => a.length()
    _ => 0
  }
}

///|
fn ruby(stream : @mode.StringStream, state : HamlState) -> String? {
  if stream.match_str("-#") {
    stream.skip_to_end()
    return Some("comment")
  }
  state.ruby_state.token(stream)
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : HamlState) -> String? {
  match tok {
    Html => html(stream, state)
    Ruby => ruby(stream, state)
    RubyInQuote(end_quote) =>
      if stream.peek() == Some(end_quote) && ruby_depth(state.ruby_state) == 1 {
        // step out of ruby context as it seems to complete processing all
        // the braces
        ignore(stream.next())
        state.tokenize = Html
        Some("closeAttributeTag")
      } else {
        ruby(stream, state)
      }
  }
}

///|
fn html(stream : @mode.StringStream, state : HamlState) -> String? {
  let ch = stream.peek()
  // handle haml declarations. All declarations that cant be handled here
  // will be passed to html mode
  if state.previous_style == Some("comment") {
    if state.indented > state.previous_indented {
      stream.skip_to_end()
      return Some("commentLine")
    }
  }
  if state.start_of_line {
    if ch == Some("!") && stream.match_str("!!") {
      stream.skip_to_end()
      return Some("tag")
    } else if stream.matches(assign_tag_re) {
      state.tokenize = Ruby
      return Some("hamlTag")
    } else if stream.matches(tag_re) {
      return Some("hamlTag")
    } else if ch == Some("/") {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if state.start_of_line || state.previous_style == Some("hamlTag") {
    if ch == Some("#") || ch == Some(".") {
      ignore(stream.match_re(attribute_re))
      return Some("hamlAttribute")
    }
  }
  // do not handle --> as valid ruby, make it HTML close comment instead
  if state.start_of_line &&
    !stream.match_str("-->", consume=false) &&
    (ch == Some("=") || ch == Some("-")) {
    state.tokenize = Ruby
    return ruby(stream, state)
  }
  if state.previous_style == Some("hamlTag") ||
    state.previous_style == Some("closeAttributeTag") ||
    state.previous_style == Some("hamlAttribute") {
    if ch == Some("(") {
      state.tokenize = RubyInQuote(")")
      return run(state.tokenize, stream, state)
    } else if ch == Some("{") {
      if !stream.matches(ruby_hash_re) {
        state.tokenize = RubyInQuote("}")
        return run(state.tokenize, stream, state)
      }
    }
  }
  state.html_state.token(stream)
}

///|
impl @mode.ModeState for HamlState with fn copy(self) {
  {
    ..self,
    html_state: self.html_state.copy(),
    ruby_state: self.ruby_state.copy(),
    // Not copied by the original.
    start_of_line: false,
  }
}

///|
impl @mode.ModeState for HamlState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.indented = stream.indentation()
    state.start_of_line = true
  }
  if stream.eat_space() {
    return None
  }
  let style = run(state.tokenize, stream, state)
  state.start_of_line = false
  // dont record comment line as we only want to measure comment line with
  // the opening comment block
  match style {
    Some(s) if s != "" && s != "commentLine" => {
      state.previous_style = Some(s)
      state.previous_indented = state.indented
    }
    _ => ()
  }
  // if current state is ruby and the previous token is not `,` reset the
  // tokenize to html
  if stream.eol() && state.tokenize is Ruby {
    stream.back_up(1)
    let ch = stream.peek()
    ignore(stream.next())
    if ch is Some(c) && c != "," {
      state.tokenize = Html
    }
  }
  // reprocess some of the specific style tag when finish setting
  // previousToken
  match style {
    Some("hamlTag") => Some("tag")
    Some("commentLine") => Some("comment")
    Some("hamlAttribute") => Some("attribute")
    Some("closeAttributeTag") => None
    s => s
  }
}

///|
pub fn haml_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let conf : Conf = {
    html_mode: @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed")),
    ruby_mode: @mode.get_mode(config, @mode.ModeSpec::new("ruby")),
  }
  @mode.Mode::new("haml", _ => {
    let st : HamlState = {
      conf,
      html_state: @mode.start_state(conf.html_mode),
      ruby_state: @mode.start_state(conf.ruby_mode),
      indented: 0,
      previous_style: None,
      previous_indented: 0,
      tokenize: Html,
      start_of_line: false,
    }
    st
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("haml", haml_mode)
  @mode.define_mime("text/x-haml", @mode.ModeSpec::new("haml"))
}

///|
fn init {
  register()
}
