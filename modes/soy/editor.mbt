///|
priv struct EditorChild {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct Registry {
  html : @mode.Mode
  text : @mode.Mode
  css : @mode.Mode
  js : @mode.Mode
}

///|
fn Registry::mode(self : Registry, kind : String) -> @mode.Mode {
  match kind {
    "attributes" | "text" | "uri" | "trusted_resource_uri" => self.text
    "css" => self.css
    "js" => self.js
    _ => self.html
  }
}

///|
priv struct Editor {
  state : Model[EditorChild]
  mut previous : (@mode.StringStream, String, Lookahead)?
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  {
    previous: None,
    state: {
      ..self.state,
      soy_state: self.state.soy_state.copy(),
      local_states: self.state.local_states.map(c => {
        ..c,
        state: c.state.copy(),
      }),
    },
  }
}

///|
fn Editor::lookahead(self : Editor, s : @mode.StringStream) -> Lookahead {
  let cached = match self.previous {
    Some((owner, text, cached)) if physical_equal(owner, s) &&
      text.length() == s.string.length() &&
      physical_equal(text, s.string) => cached
    _ => Lookahead::new()
  }
  // A host can replace a stream's string with separately allocated equal
  // text. Use the current string for its next window comparison.
  self.previous = Some((s, s.string, cached))
  cached
}

///|
impl @mode.ModeState for Editor with fn token(self, s) {
  let cursor : Stream = {
    lookahead: self.lookahead(s),
    string: s.string,
    start: s.start,
    pos: s.pos,
    line_start: s.line_start,
    slice: (a, b) => @js.str_slice(s.string, a, b),
  }
  let style = token(cursor, self.state, (child, limit, hidden) => {
    let line = s.string
    s.pos = cursor.pos
    s.string = @js.str_slice(line, 0, limit)
    let style = s.hide_first_chars(hidden, () => child.state.token(s))
    s.string = line
    (s.pos, style)
  })
  s.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, line) {
  self.state.indent(after, line)
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  if self.state.soy_state.length() > 0 &&
    last_soy(self.state) != Some("literal") {
    None
  } else {
    let l = last_local(self.state)
    Some((l.mode, l.state))
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("soy", (config, _) => {
    let text_mode = @mode.get_mode(config, @mode.ModeSpec::new("text/plain"))
    let registry : Registry = {
      html: @mode.get_mode(
        config,
        @mode.ModeSpec::new("text/html", options={
          "multilineTagIndentFactor": 2,
          "multilineTagIndentPastTag": false,
          "allowMissingTagName": true,
        }),
      ),
      text: text_mode,
      css: @mode.get_mode(config, @mode.ModeSpec::new("text/css")),
      js: @mode.get_mode(
        config,
        @mode.ModeSpec::new("text/javascript", options={
          "statementIndent": Json::number((2 * config.indent_unit).to_double()),
        }),
      ),
    }
    let conf : Config[EditorChild] = {
      indent_unit: config.indent_unit,
      child: kind => {
        let mode = registry.mode(kind)
        { mode, state: @mode.start_state(mode), }
      },
      indent: (child, after, line) => {
        if child.mode.has_indent {
          Some(child.state.indent(after, line))
        } else {
          None
        }
      },
    }
    @mode.Mode::new(
      "soy",
      _ => {
        let editor : Editor = { state: Model::new(conf), previous: None, }
        editor
      },
      has_indent=true,
      has_inner_mode=true,
      electric_input=@js.RegExp::new(
        "^\\s*\\{(\\/|\\/template|\\/deltemplate|\\/switch|fallbackmsg|elseif|else|case|default|ifempty|\\/literal\\})$",
      ),
      line_comment="//",
      block_comment_start="/*",
      block_comment_end="*/",
      block_comment_continue=" * ",
      props={ "useInnerComments": false, "fold": "indent" },
    )
  })
  @mode.register_helper(
    "wordChars",
    "soy",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
  let hint = @js.JsVal::array()
  for t in tag_list {
    hint.push(@js.JsVal::from_string(t.0))
  }
  hint.push(@js.JsVal::from_string("css"))
  hint.push(@js.JsVal::from_string("debugger"))
  @mode.register_helper("hintWords", "soy", hint)
  @mode.define_mime("text/x-soy", @mode.ModeSpec::new("soy"))
}

///|
fn init {
  register()
}
