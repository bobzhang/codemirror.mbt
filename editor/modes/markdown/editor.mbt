///|
priv struct EditorChild {
  mode : @mode.Mode
  state : &@mode.ModeState
}

///|
priv struct EditorState {
  engine : @shared.HostState[EditorChild]
  own_mode : @mode.Mode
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
    engine: self.engine.copy_for_editor(child => {
      ..child,
      state: child.state.copy(),
    }),
  }
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.engine.property(key)
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let same = self.previous is Some(last) && physical_equal(last, stream)
  self.previous = Some(stream)
  let (start, end, style) = self.engine.read(
    () => stream.string,
    stream.line_start,
    stream.start,
    stream.pos,
    same,
    () => stream.column(),
    () => stream.look_ahead(1),
    (child, start, pos) => {
      stream.start = start
      stream.pos = pos
      let style = child.state.token(stream)
      (stream.start, stream.pos, style)
    },
  )
  stream.start = start
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn blank_line(self) {
  self.engine.blank_line()
}

///|
/// Handled here, as upstream's `blankLine` is: the highlighter does not
/// call a fenced block's mode (Markdown resets its own state only).
impl @mode.ModeState for EditorState with fn blank_line_in(self, _) {
  Handled(self.engine.blank_line())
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
  let start = @shared.host_mode(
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
        { own_mode: own.val.unwrap(), previous: None, engine: start(), } :
        EditorState)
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
