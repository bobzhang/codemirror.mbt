// Embedded scripting in HTML (EJS, ASP.NET, JSP, ERB) (port of
// mode/htmlembedded/htmlembedded.js).

///|
using @shared {type Marks, type Part}

///|
fn spec_delim(
  spec : @mode.ModeSpec,
  keys : Array[String],
  default : String,
) -> @mode.Delim {
  for key in keys {
    match spec.get(key) {
      Some(String(s)) => return Lit(s)
      Some(Object({ "$regexp": String(src), .. })) =>
        return Re(@js.RegExp::new(src))
      Some(j) =>
        match @mode.foreign_value(j) {
          Some(v) if v.is_regexp() => return Re(@js.RegExp::from_jsval(v))
          Some(v) if v.is_string() => return Lit(v.as_string())
          _ => ()
        }
      None => ()
    }
  }
  Lit(default)
}

///|
priv struct EditorState {
  visible_prefix : (@mode.StringStream, String, Int32) -> String
  html_mode : @mode.Mode
  script_mode : @mode.Mode
  comment_mode : @mode.Mode
  marks : Marks[@mode.Delim]
  outer : &@mode.ModeState
  mut inner : &@mode.ModeState?
  mut part : Part
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, outer: self.outer.copy(), inner: self.inner.map(s => s.copy()), }
}

///|
fn EditorState::enter(self : EditorState, part : Part) -> Unit {
  let mode = if part is Script { self.script_mode } else { self.comment_mode }
  let base = if self.html_mode.has_indent {
    self.outer.indent("", "").unwrap_or(0)
  } else {
    0
  }
  self.part = part
  self.inner = Some(@mode.start_state(mode, base~))
}

///|
fn EditorState::active_mode(
  self : EditorState,
) -> (@mode.Mode, &@mode.ModeState) {
  match (self.part, self.inner) {
    (Script, Some(s)) => (self.script_mode, s)
    (Comment, Some(s)) => (self.comment_mode, s)
    _ => (self.html_mode, self.outer)
  }
}

///|
fn find_delimiter(
  line : String,
  pos : Int32,
  delimiter : @mode.Delim,
) -> Int32? {
  let found = match delimiter {
    Lit(text) => @js.str_index_of(line, text, pos)
    Re(re) => {
      let source = if pos == 0 {
        line
      } else {
        @js.str_slice(line, pos, line.length())
      }
      match re.exec(source) {
        Some(m) => m.index + pos
        None => -1
      }
    }
  }
  if found == -1 {
    None
  } else {
    Some(found)
  }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let line = stream.string
  let step = @shared.route(self.part, stream.pos, mark => {
    find_delimiter(line, stream.pos, self.marks.get(mark))
  })
  match step {
    Enter(_, mark) | Leave(mark) => {
      match self.marks.get(mark) {
        Lit(s) => ignore(stream.match_str(s))
        Re(re) => ignore(stream.match_re(re))
      }
      if step is Enter(part, _) {
        self.enter(part)
      } else {
        self.part = Html
        self.inner = None
      }
      mark.style()
    }
    Read(limit) => {
      if limit is Some(end) {
        stream.string = (self.visible_prefix)(stream, line, end)
      }
      let (_, s) = self.active_mode()
      let style = s.token(stream)
      if limit is Some(_) {
        stream.string = line
      }
      style
    }
  }
}

///|
impl @mode.ModeState for EditorState with fn inner_mode(self) {
  Some(self.active_mode())
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text, line) {
  let (mode, s) = self.active_mode()
  if mode.has_indent {
    s.indent(text, line)
  } else {
    None
  }
}

///|
impl @mode.ModeState for EditorState with fn blank_line(self) {
  self.blank(s => s.blank_line())
}

///|
/// Handled here, so the highlighter does not call the active mode again.
impl @mode.ModeState for EditorState with fn blank_line_in(self, stream) {
  Handled(self.blank(s => @mode.blank_line_of(s, stream)))
}

///|
/// The blank-line handler, calling the active mode's with `call`.
fn EditorState::blank(
  self : EditorState,
  call : (&@mode.ModeState) -> String?,
) -> String? {
  let (_, s) = self.active_mode()
  ignore(call(s))
  // CodeMirror multiplexing supports a literal newline as a region boundary.
  match self.part {
    Html => {
      if self.marks.open_comment is Lit("\n") {
        self.enter(Comment)
      }
      if self.marks.open_script is Lit("\n") {
        self.enter(Script)
      }
    }
    Comment | Script => {
      let close = self.marks.get(
        if self.part is Comment {
          CloseComment
        } else {
          CloseScript
        },
      )
      if close is Lit("\n") {
        self.part = Html
        self.inner = None
      }
    }
  }
  None
}

///|
pub fn htmlembedded_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let close_comment = spec.get_string("closeComment").unwrap_or("--%>")
  let comment_mode = @mode.Mode::stateless("htmlembedded-comment", stream => {
    if !stream.skip_to(close_comment) {
      stream.skip_to_end()
    }
    Some("comment")
  })
  let scripting = match spec.get("scriptingModeSpec") {
    Some(j) => @mode.ModeSpec::from_json(j)
    None => @mode.ModeSpec::new("null")
  }
  let html_mode = @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed"))
  let script_mode = @mode.get_mode(config, scripting)
  let marks : Marks[@mode.Delim] = {
    open_comment: Lit(spec.get_string("openComment").unwrap_or("<%--")),
    close_comment: Lit(close_comment),
    open_script: spec_delim(spec, ["open", "scriptStartRegex"], "<%"),
    close_script: spec_delim(spec, ["close", "scriptEndRegex"], "%>"),
  }
  let visible_prefix = @mode.visible_prefix_cache()
  @mode.Mode::new(
    html_mode.name,
    _ => {
      (
        {
          visible_prefix,
          html_mode,
          script_mode,
          comment_mode,
          marks,
          outer: @mode.start_state(html_mode),
          inner: None,
          part: Html,
        } : EditorState)
    },
    has_inner_mode=true,
    has_indent=true,
    electric_chars?=html_mode.electric_chars,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("htmlembedded", htmlembedded_mode)
  for
    entry in [
      ("application/x-ejs", "javascript"),
      ("application/x-aspx", "text/x-csharp"),
      ("application/x-jsp", "text/x-java"),
      ("application/x-erb", "ruby"),
    ] {
    let (mime, scripting) = entry
    @mode.define_mime(mime, {
      name: "htmlembedded",
      options: { "scriptingModeSpec": Json::string(scripting) },
    })
  }
}

///|
fn init {
  register()
}
