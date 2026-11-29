///|
priv struct EditorChild {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct EditorState {
  engine : MdState[EditorChild]
  own_mode : @mode.Mode
  mut lookahead : Lookahead?
  mut previous : @mode.StringStream?
}

///|
fn named_mode(config : @mode.ModeConfig, name : String) -> @mode.Mode? {
  let name = match @mode.find_mode_by_name(name) {
    Some(n) => n
    None => name
  }
  let m = @mode.get_mode(config, @mode.ModeSpec::new(name))
  if m.name == "null" {
    None
  } else {
    Some(m)
  }
}

///|
fn html_block_ended(child : EditorChild) -> Bool {
  let (inner_mode, inner_state) = @mode.inner_mode(child.mode, child.state)
  inner_mode.name == "xml" &&
  inner_state.get("tagStart") is Null &&
  inner_state.get("context") is Null &&
  (match inner_state.get("tokenize") {
    Object(o) => o.get("isInText") is Some(True)
    _ => false
  })
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  {
    ..self,
    lookahead: None,
    engine: self.engine.copy(child => { ..child, state: child.state.copy(), }),
  }
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.engine.property(key)
}

///|
// A detached stream resets Markdown's paragraph state, but identical visible
// text retains its regex projection and other immutable line facts.
fn EditorState::line_lookahead(self : EditorState, line : String) -> Lookahead {
  match self.lookahead {
    Some(saved) if saved.line.length() == line.length() &&
      physical_equal(saved.line, line) => saved
    _ => {
      let saved = Lookahead::new(line)
      self.lookahead = Some(saved)
      saved
    }
  }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let same_line = self.engine.this_line.is_blank is Some(_) &&
    self.previous is Some(last) &&
    physical_equal(last, stream)
  self.previous = Some(stream)
  let cursor : Cursor[EditorChild] = {
    string: stream.string,
    line_start: stream.line_start,
    pos: stream.pos,
    start: stream.start,
    visual_column: _ => stream.column(),
    next_heading: () => next_heading(stream.look_ahead(1)),
    lookahead: () => self.line_lookahead(stream.string),
    is_blank: () => {
      @tokenizer.whitespace_end(stream.string, 0) == stream.string.length()
    },
    has_link_definition: () => {
      link_def_re.execute(self.line_lookahead(stream.string).regex_input(0))
      is Some(_)
    },
    delegate: (child, start, pos) => {
      stream.start = start
      stream.pos = pos
      let style = child.state.token(stream)
      (stream.start, stream.pos, style)
    },
  }
  let style = self.engine.read(cursor, same_line)
  stream.start = cursor.start
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for EditorState with fn blank_line(self) {
  blank_line(self.engine)
}

///|
impl @mode.ModeState for EditorState with fn inner_mode(self) {
  match self.engine.active_child() {
    Some(child) => Some((child.mode, child.state))
    None => Some((self.own_mode, self))
  }
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, line) {
  match self.engine.active_child() {
    Some(child) if child.mode.has_indent => child.state.indent(after, line)
    _ => None
  }
}

///|
/// Construct the Markdown editor mode with the configured HTML and fenced modes.
pub fn markdown_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let html = @mode.get_mode(config, @mode.ModeSpec::new("text/html"))
  let own : Ref[@mode.Mode?] = { val: None, }
  let make = (mode : @mode.Mode) => {
    ({ mode, state: @mode.start_state(mode), } : EditorChild)
  }
  let conf = Conf::new(
    spec.options,
    () => make(html),
    name => named_mode(config, name).map(make),
    html_block_ended,
    html.name == "null",
  )
  let m = @mode.Mode::new(
    "markdown",
    _ => {
      (
        {
          own_mode: own.val.unwrap(),
          previous: None,
          lookahead: None,
          engine: MdState::new(conf),
        } : EditorState)
    },
    has_inner_mode=true,
    has_indent=true,
    block_comment_start="<!--",
    block_comment_end="-->",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("markdown"),
    },
  )
  own.val = Some(m)
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("markdown", markdown_mode)
  @mode.define_mime("text/markdown", @mode.ModeSpec::new("markdown"))
  @mode.define_mime("text/x-markdown", @mode.ModeSpec::new("markdown"))
}

///|
fn init {
  register()
}

///|
fn[T] MdState::copy(self : MdState[T], clone : (T) -> T) -> MdState[T] {
  {
    ..self,
    html_state: self.html_state.map(clone),
    local_state: self.local_state.map(clone),
    formatting: None,
    list_stack: self.list_stack.copy(),
    // Not copied by the original (undefined in the copy).
    task_open: false,
    task_closed: false,
    image: false,
    image_alt_text: false,
    image_marker: false,
    // An editor copy skips recomputing this line's indentation delta.
    indentation_diff: Some(-1),
  }
}

///|
fn[T] MdState::property(self : MdState[T], key : String) -> Json {
  let b = x => Json::boolean(x)
  match key {
    "code" => Json::number(self.code.to_double())
    "header" => Json::number(self.header.to_double())
    "quote" => Json::number(self.quote.to_double())
    "em" =>
      match self.em {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "strong" =>
      match self.strong {
        Some(c) => Json::string(c)
        None => b(false)
      }
    "linkText" => b(self.link_text)
    "linkHref" => b(self.link_href)
    "strikethrough" => b(self.strikethrough)
    "list" =>
      match self.list {
        No => b(false)
        Nul => Json::null()
        Yes => b(true)
      }
    "listStack" =>
      Json::array(self.list_stack.map(n => Json::number(n.to_double())))
    "indentation" => Json::number(self.indentation.to_double())
    "taskList" => b(self.task_list)
    "hr" => b(self.hr)
    _ => Json::null()
  }
}
