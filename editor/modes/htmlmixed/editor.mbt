// HTML mode with embedded scripts and styles (port of
// mode/htmlmixed/htmlmixed.js). Relies on the "xml", "javascript" and
// "css" modes being registered.

///|
priv struct Conf {
  config : @mode.ModeConfig
  html_mode : @mode.Mode
  tags : Map[String, Array[TagSpec]]
}

///|
priv struct HtmlState {
  conf : Conf
  routing : @shared.Routing
  mut close : @shared.Closing?
  mut local_mode : @mode.Mode?
  mut local_state : &@mode.ModeState?
  html_state : &@mode.ModeState
}

///|
fn html(stream : @mode.StringStream, st : HtmlState) -> String? {
  let conf = st.conf
  let style = st.html_state.token(stream)
  let tag = () => {
    match st.html_state.get("tagName") {
      String(n) => Some(@mode.to_lower(n))
      _ => None
    }
  }
  let enter = st.routing.observe(
    style,
    stream.current(),
    tag,
    stream.eol(),
    n => @shared.default_tag(n) || conf.tags.contains(n),
    (name, attrs) => {
      if conf.tags.get(name) is Some(rules) &&
        find_matching_mode(rules, attrs) is Some(mode) {
        return mode
      }
      if @shared.default_tag(name) {
        @shared.mode_for_tag_fragment(name, attrs)
      } else {
        "null"
      }
    },
    "null",
  )
  if enter is Some((name, mode_spec)) {
    let mode = @mode.get_mode(conf.config, @mode.ModeSpec::new(mode_spec))
    st.close = Some(closing_for(name))
    st.local_mode = Some(mode)
    st.local_state = Some(
      @mode.start_state(mode, base=st.html_state.indent("", "").unwrap_or(0)),
    )
  }
  style
}

///|
impl @mode.ModeState for HtmlState with fn copy(self) {
  {
    ..self,
    routing: self.routing.copy(),
    local_state: self.local_state.map(s => s.copy()),
    html_state: self.html_state.copy(),
  }
}

///|
impl @mode.ModeState for HtmlState with fn token(self, stream) {
  if self.close is Some(close) {
    let pos = if stream.pos < 0 {
      (stream.string.length() + stream.pos).max(0)
    } else {
      stream.pos.min(stream.string.length())
    }
    if close.matches(stream.string, pos, stream.string.length()) {
      self.close = None
      self.local_state = None
      self.local_mode = None
      return None
    }
    let style = self.local_state.unwrap().token(stream)
    stream.pos = close.clip(stream.string[:], stream.start, stream.pos)
    return style
  }
  html(stream, self)
}

///|
impl @mode.ModeState for HtmlState with fn indent(self, text_after, line) {
  match (self.local_mode, self.local_state) {
    (Some(m), Some(ls)) if !@shared.closing_indent(text_after) =>
      if m.has_indent {
        ls.indent(text_after, line)
      } else {
        None
      }
    _ => self.html_state.indent(text_after, line)
  }
}

///|
impl @mode.ModeState for HtmlState with fn inner_mode(self) {
  match (self.local_mode, self.local_state) {
    (Some(m), Some(s)) => Some((m, s))
    _ => Some((self.conf.html_mode, self.html_state))
  }
}

///|
impl @mode.ModeState for HtmlState with fn get(self, key) {
  match key {
    "inTag" =>
      match self.routing.pending_tag() {
        Some(t) => Json::string(t)
        None => Json::null()
      }
    "localMode" =>
      match self.local_mode {
        Some(m) => { "name": Json::string(m.name) }
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
/// Create an HTML mode with embedded JavaScript and CSS.
pub fn htmlmixed_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let xml_opts : Map[String, Json] = { "htmlMode": Json::boolean(true) }
  for
    k in [
      "multilineTagIndentFactor", "multilineTagIndentPastTag", "allowMissingTagName",
    ] {
    match spec.get(k) {
      Some(v) => xml_opts[k] = v
      None => ()
    }
  }
  let html_mode = @mode.get_mode(
    config,
    @mode.ModeSpec::new("xml", options=xml_opts),
  )
  let tags = custom_tags(spec)
  let conf : Conf = { config, html_mode, tags, }
  @mode.Mode::new(
    "htmlmixed",
    _ => {
      let st : HtmlState = {
        conf,
        close: None,
        routing: @shared.Routing::new(),
        local_mode: None,
        local_state: None,
        html_state: @mode.start_state(html_mode),
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("htmlmixed", htmlmixed_mode)
  @mode.define_mime("text/html", @mode.ModeSpec::new("htmlmixed"))
}

///|
fn init {
  register()
}
