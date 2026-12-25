// An editor without a browser: a session's document and highlighting, plus
// CodeMirror's editing commands, key maps and typed input, run through the
// portable command layer (@commands). Positions on screen come from a
// monospace layout (`Metrics`): every visible row is one line high, no line
// wraps, tabs reach the next tab stop, wide characters take two cells,
// ordinary characters (including non-wide surrogate pairs) take one cell,
// and extending characters take none. Visual lines are laid out across
// collapsed/folded ranges (with any `replaced_text` widget measured inline).
// Text is laid out in storage order: right-to-left runs are not reordered
// (while the commands' notions of a visual line end still follow bidi order),
// and line widgets add height but are not hit-tested (vertical motion does
// not step over them). Headless
// editors share operation groups with each other; inside a browser editor's
// operation a headless one shares its batch of events, but not the reverse.
//
// The host turns its own input into key names and text: `press_key` for a
// key chord (CodeMirror's names, such as "Ctrl-Left", with Shift passed
// separately), `type_char` for a typed character, `insert_text` for text an
// input method committed. After a pause of about 50 ms without keys it calls
// `pause`, which ends a pending multi-key sequence.

///|
/// Text metrics of a monospace layout, in pixels (the commands nudge
/// positions by a few pixels, so a line should be well over 3 high).
pub(all) struct Metrics {
  /// The width of one cell.
  char_width : Double
  /// The height of one line.
  line_height : Double
  /// The viewport's height at the start (`Editor::set_viewport`
  /// changes it), for page motion and scrolling.
  page_height : Double
}

///|
/// Editor options the commands read.
pub(all) struct EditOptions {
  /// Indent with tabs as far as they go.
  mut indent_with_tabs : Bool
  /// Indent smartly (as the mode computes) by default.
  mut smart_indent : Bool
  /// Re-indent when an electric character is typed.
  mut electric_chars : Bool
  /// Refuse edits from commands and input.
  mut read_only : Bool
}

///|
pub struct Editor {
  session : Session
  ops : Ops
  metrics : Metrics
  options : EditOptions
  /// Key maps added at run time, consulted first.
  added_maps : Array[@commands.KeyMap[Editor]]
  /// The extra keys, consulted after the added maps.
  mut extra_keys : @commands.KeyMap[Editor]?
  /// The key map consulted last, by name.
  mut key_map : String
  /// The pending multi-key sequence.
  pending : Ref[String?]
  /// The sequence to drop at the next pause, if still pending.
  mut reset_at_pause : String?
  mut overwrite : Bool
  /// The named key map whose attach hook ran last, to detach it in turn.
  mut attached_map : @commands.KeyMap[Editor]?
  /// The map whose detach hook is running (a switch it makes attaches with
  /// it as predecessor, and does not detach it again).
  mut detaching : @commands.KeyMap[Editor]?
  /// The last error a key's command raised (other than `Pass`), which
  /// stopped that key's dispatch.
  mut last_error : Error?
  /// The input method's composition in progress, if any.
  priv mut composing : Composing?
  /// Run when an operation ends, before its scrolls apply: a host sizes the
  /// viewport there (as upstream updates its scroll bars first).
  priv mut before_scroll : (() -> Unit)?
  priv mut in_before_scroll : Bool
  /// Which lines a fold can start from, and the change count and mode
  /// generation it was found at (see `fold_mark`).
  priv foldable : Map[Int32, Bool]
  priv mut foldable_at : (Int32, Int32)
  /// The height of the part of the document a host shows (page motion moves
  /// by it and scrolls it). How far it is scrolled is the document's
  /// `scroll_top`.
  priv mut viewport_height : Double
  /// The viewport's width (the text's, without a host's gutter); unbounded
  /// until a host sets it, so nothing scrolls horizontally.
  priv mut viewport_width : Double
}

///|
/// The commands every headless editor runs: the built-in ones, and any a
/// host defines with `define_command`.
let commands : @commands.CommandTable[Editor] = @commands.CommandTable::new()

///|
/// The named key maps: the defaults ("default" is "pcDefault"), and any a
/// host defines with `define_key_map`.
let key_maps : @commands.KeyMapTable[Editor] = @commands.KeyMapTable::new()

///|
fn init {
  @commands.install_builtin_commands(commands)
  @commands.install_default_key_maps(key_maps, mac=false)
  install_fold_commands()
}

///|
/// Define (or override) a command for every headless editor.
pub fn define_command(name : String, f : @commands.Command[Editor]) -> Unit {
  commands.set(name, f)
}

///|
/// The command defined under `name`, if any.
pub fn get_command(name : String) -> @commands.Command[Editor]? {
  commands.get(name)
}

///|
/// Define (or override) a named key map for every headless editor.
pub fn define_key_map(name : String, map : @commands.KeyMap[Editor]) -> Unit {
  key_maps.set(name, map)
}

///|
/// An editor over `text`, highlighted with `mode`, laid out with `metrics`.
/// The document starts with its cursor at the start.
#alias(new, pending_deprecated="Use `Editor(...)` instead")
pub fn Editor::Editor(
  text : String,
  mode~ : @mode.ModeSpec = @mode.ModeSpec::new("null"),
  config~ : @mode.ModeConfig = @mode.ModeConfig::new(),
  metrics~ : Metrics = {
    char_width: 8.0,
    line_height: 16.0,
    page_height: 384.0,
  },
) -> Editor {
  let session = Session::new(text, mode~, config~)
  let ops = Ops::new(metrics.line_height)
  ops.doc = Some(session.doc)
  // Line heights in the layout's units, as an editor measures them.
  let doc = session.doc
  doc.iter_range(doc.first_line(), doc.first_line() + doc.line_count(), line => {
    @model.update_line_height(line, metrics.line_height)
    false
  })
  doc.attach_host(ops)
  let ed : Editor = {
    session,
    ops,
    metrics,
    options: {
      indent_with_tabs: false,
      smart_indent: true,
      electric_chars: true,
      read_only: false,
    },
    added_maps: [],
    extra_keys: None,
    key_map: "default",
    pending: { val: None, },
    reset_at_pause: None,
    overwrite: false,
    attached_map: None,
    detaching: None,
    last_error: None,
    composing: None,
    before_scroll: None,
    in_before_scroll: false,
    foldable: {},
    foldable_at: (-1, -1),
    viewport_height: metrics.page_height,
    viewport_width: 1.0e12,
  }
  // As the browser editor: an undo depth of 200, and the key map attached.
  doc.history().set_undo_depth(200)
  ed.attach_key_map(None)
  ops.after_operation = Some(() => ed.after_operation())
  ops.width_of = Some(line => ed.layout_line_obj(line).1)
  ops.tab_of = Some(() => ed.tab_width())
  ed
}

///|
/// An operation ended: scroll as it asked, as upstream's endOperation. The
/// requests apply in order to one offset per axis (a range to show resolves
/// against the offsets so far), which are kept within the (possibly
/// smaller) document.
fn Editor::after_operation(self : Editor) -> Unit {
  // What the operation did and asked, taken before the host's hook (which
  // may run operations of its own).
  let touched = self.ops.touched
  let requests = self.ops.scroll_requests.copy()
  self.ops.scroll_requests.clear()
  match self.before_scroll {
    Some(f) if !self.in_before_scroll => {
      self.in_before_scroll = true
      try_finally(f, () => self.in_before_scroll = false)
    }
    _ => ()
  }
  let mut top = self.scroll_top()
  let mut left = self.scroll_left()
  for request in requests {
    match request {
      Home => {
        top = 0.0
        left = 0.0
      }
      Top(t) => top = t
      Left(l) => left = l
      By(dy) => top = top + dy
      Show(from, to) => {
        top = self.scroll_target(from, to, self.clamp_scroll(top))
        left = self.scroll_target_x(from, to, self.clamp_scroll_x(left))
      }
    }
  }
  self.apply_scroll(top, left)
  // Then, as upstream's input.reset after an operation that moved on: an
  // input method's composition starts afresh (clearing its mark is an
  // operation of its own, so it comes last).
  if touched {
    self.compose_reset()
  }
}

///|
/// Set the scroll offsets, kept within the document.
fn Editor::apply_scroll(self : Editor, top : Double, left : Double) -> Unit {
  let doc = self.session.doc
  doc.set_scroll_top(self.clamp_scroll(top))
  doc.set_scroll_left(self.clamp_scroll_x(left))
}

///|
/// Run the attach hook of the configured key map, remembering the map.
fn Editor::attach_key_map(
  self : Editor,
  prev : @commands.KeyMap[Editor]?,
) -> Unit {
  let next = key_maps.get(self.key_map)
  self.attached_map = next
  match next {
    Some({ attach: Some(a), .. }) => a(self, prev)
    _ => ()
  }
}

///|
/// Run the detach hook of the attached key map, telling it the next one.
fn Editor::detach_key_map(
  self : Editor,
  next : @commands.KeyMap[Editor]?,
) -> Unit {
  match self.attached_map {
    Some({ detach: Some(d), .. }) => d(self, next)
    _ => ()
  }
}

///|
/// The session: the document and its highlighting.
pub fn Editor::session(self : Editor) -> Session {
  self.session
}

///|
/// The document.
pub fn Editor::doc(self : Editor) -> @model.Doc {
  self.session.doc
}

///|
/// The editing options.
pub fn Editor::options(self : Editor) -> EditOptions {
  self.options
}

///|
/// Whether typing replaces characters.
pub fn Editor::overwrite(self : Editor) -> Bool {
  self.overwrite
}

///|
/// The pending multi-key sequence, if any.
pub fn Editor::pending_keys(self : Editor) -> String? {
  self.pending.val
}

///|
/// Run `f` as one operation: its changes form one history event.
pub fn Editor::operation(self : Editor, f : () -> Unit) -> Unit {
  self.ops.run(f)
}

///|
/// Add a key map, consulted before the others (or after the other added
/// ones, with `bottom`).
pub fn Editor::add_key_map(
  self : Editor,
  map : @commands.KeyMap[Editor],
  bottom~ : Bool = false,
) -> Unit {
  if bottom {
    self.added_maps.push(map)
  } else {
    self.added_maps.insert(0, map)
  }
}

///|
/// Set the extra keys.
pub fn Editor::set_extra_keys(
  self : Editor,
  map : @commands.KeyMap[Editor]?,
) -> Unit {
  self.extra_keys = map
}

///|
/// Set the key map consulted last, by name.
pub fn Editor::set_key_map(self : Editor, name : String) -> Unit {
  // As the browser's keyMap option: unchanged, nothing happens; otherwise
  // detach the attached map, attach the new.
  if name == self.key_map &&
    physical_equal_opt(key_maps.get(name), self.attached_map) {
    return
  }
  self.key_map = name
  // Detach first, with nothing attached meanwhile: a detach hook that sets
  // the key map itself has then attached the map it chose.
  // The predecessor is the map being detached, also for a switch its detach
  // hook makes (which then attaches, with that predecessor).
  let old = match self.attached_map {
    Some(m) => Some(m)
    None => self.detaching
  }
  let outer = self.detaching
  self.attached_map = None
  self.detaching = old
  match old {
    Some({ detach: Some(d), .. }) if self.detaching is Some(_) &&
      !physical_equal_opt(outer, old) => d(self, key_maps.get(name))
    _ => ()
  }
  self.detaching = outer
  if self.attached_map is None {
    self.attach_key_map(old)
  }
}

///|
/// Run the command `name`, raising `Pass` (or the command's error) if it
/// declines. An unknown name does nothing, as in CodeMirror.
pub fn Editor::exec_command(self : Editor, name : String) -> Unit raise {
  match commands.find(name) {
    Some(f) => self.run_edit(() => f(self))
    None => ()
  }
}

///|
/// Whether edits are refused: the read-only option, or a document whose
/// atomic marks leave no place to edit.
pub fn Editor::is_read_only(self : Editor) -> Bool {
  self.options.read_only || self.doc().cant_edit
}

///|
/// Run `f` in one operation, with edits suppressed if the editor is
/// read-only.
fn Editor::run_edit(self : Editor, f : () -> Unit raise) -> Unit raise {
  self.ops.run_raise(() => {
    // Only for the command itself: listeners at the operation's end may
    // still edit, as they can after a key.
    let prev = self.ops.suppress
    if self.is_read_only() {
      self.ops.suppress = true
    }
    defer {
      self.ops.suppress = prev
    }
    f()
  })
}

///|
fn Editor::lookup(
  self : Editor,
  name : String,
  handle : (@commands.KeyBinding[Editor]) -> Bool,
) -> @commands.LookupResult? {
  @commands.lookup_key_stack(
    key_maps,
    self.added_maps,
    () => self.extra_keys,
    () => self.key_map,
    name,
    handle,
    self,
  )
}

///|
/// Run a bound command; whether it handled the key.
fn Editor::run_binding(
  self : Editor,
  binding : @commands.KeyBinding[Editor],
  drop_shift : Bool,
) -> Bool {
  guard @commands.resolve_binding(commands, binding) is Some(f) else {
    return false
  }
  let prev_shift = self.ops.shift
  if drop_shift {
    self.ops.shift = false
  }
  defer {
    self.ops.shift = prev_shift
  }
  self.run_edit(() => f(self)) catch {
    // A Pass hands the key on; any other failure stops it, kept for the host.
    @commands.Pass => return false
    e => {
      self.last_error = Some(e)
      return true
    }
  }
  true
}

///|
/// The error the last failing key binding raised (other than `Pass`, which
/// hands the key on), clearing it.
pub fn Editor::take_error(self : Editor) -> Error? {
  let e = self.last_error
  self.last_error = None
  e
}

///|
/// Press a key chord: `name` in CodeMirror's spelling without Shift
/// ("Ctrl-Left", "Enter", "Alt-F"), with `shift` held or not. Shift
/// extends the selection for motion that has no Shift- binding of its own.
/// As in the browser editor, the key sets the Shift state, which stays until
/// the next key or `set_shift`.
pub fn Editor::press_key(
  self : Editor,
  name : String,
  shift~ : Bool = false,
) -> @commands.KeyDispatchResult {
  self.ops.shift = shift
  let mut result = None
  self.ops.run(() => {
    result = Some(
      @commands.handle_key_name(
        self.pending,
        name,
        shift,
        seq => self.reset_at_pause = Some(seq),
        (n, handle) => self.lookup(n, handle),
        (b, drop_shift) => self.run_binding(b, drop_shift),
      ),
    )
  })
  result.unwrap()
}

///|
/// The host saw Shift go down or up on its own (the browser editor tracks
/// Shift's keydown and keyup the same way).
pub fn Editor::set_shift(self : Editor, held : Bool) -> Unit {
  self.ops.shift = held
}

///|
/// The host saw no key for a while (CodeMirror waits 50 ms): end a pending
/// multi-key sequence that no key has extended since. As upstream's timer,
/// this only applies once a key has followed the sequence's first: a prefix
/// alone stays pending until the next key.
pub fn Editor::pause(self : Editor) -> Unit {
  match self.reset_at_pause {
    Some(seq) => {
      if self.pending.val == Some(seq) {
        self.pending.val = None
      }
      self.reset_at_pause = None
    }
    None => ()
  }
}

///|
/// Type one character: its binding (`'c'`) if one handles it, otherwise it
/// is inserted as input (also when a binding disables it: that leaves the
/// default action). Returns whether a binding handled it.
pub fn Editor::type_char(self : Editor, ch : String) -> Bool {
  let mut handled = false
  self.ops.run(() => {
    let r = @commands.handle_char_name(
      self.pending,
      ch,
      seq => self.reset_at_pause = Some(seq),
      (n, handle) => self.lookup(n, handle),
      (b, drop_shift) => self.run_binding(b, drop_shift),
    )
    handled = r.consumed()
    if !handled {
      self.insert_text(ch)
    }
  })
  handled
}

///|
/// Insert committed text at every selection, as typed input: replacing the
/// selections (or, in overwrite mode, the characters after the cursors),
/// then re-indenting for electric characters. Nothing happens in a
/// read-only editor.
pub fn Editor::insert_text(self : Editor, text : String) -> Unit {
  self.apply_input(text, 0, "+input")
}

///|
/// Upstream's applyTextInput: insert `text` at every selection, replacing
/// `deleted` code units before each cursor, with `origin`.
fn Editor::apply_input(
  self : Editor,
  text : String,
  deleted : Int32,
  origin : String,
  sel? : @model.Selection,
) -> Unit {
  // Refused in a read-only editor (Shift is kept: no input happened).
  if self.is_read_only() {
    return
  }
  // Committed input ends a Shift-extension, as upstream's applyTextInput.
  self.ops.shift = false
  self.ops.run(() => {
    let doc = self.doc()
    @model.apply_text_input(
      doc,
      text,
      sel.unwrap_or(doc.sel),
      origin,
      deleted~,
      overwrite=() => self.overwrite,
    )
    if text != "" && self.options.electric_chars && self.options.smart_indent {
      @model.reindent_electric(
        doc,
        text,
        () => self.indent_options(),
        () => self.highlight_config(),
        _ => (),
      )
    }
    // As upstream's applyTextInput: the cursor is shown once the input ends.
    self.ops.show_cursor()
  })
}

///|
/// Stop using the document: detach it and release its memory (see
/// `Session::dispose`).
pub fn Editor::dispose(self : Editor) -> Unit {
  self.detach_key_map(None)
  self.attached_map = None
  self.session.doc.detach_host()
  self.ops.doc = None
  self.ops.after_operation = None
  self.ops.width_of = None
  self.ops.tab_of = None
  self.ops.widest = None
  self.foldable.clear()
  self.before_scroll = None
  self.compose_end()
  // Key maps may hold closures over this editor: drop them, slots included.
  self.extra_keys = None
  self.added_maps.clear()
  self.added_maps.shrink_to_fit()
  self.session.dispose()
}

///|
fn Editor::indent_options(self : Editor) -> @model.IndentOptions {
  {
    tab_size: self.tab_width(),
    indent_unit: self.session.config.indent_unit,
    indent_with_tabs: self.options.indent_with_tabs,
  }
}

///|
/// The tab width the layout and commands use: the configured one, or 8 if
/// that is not positive.
fn Editor::tab_width(self : Editor) -> Int32 {
  let t = self.session.config.tab_size
  if t > 0 {
    t
  } else {
    8
  }
}

///|
/// The highlighter's inputs, with the tab width the layout uses (a mode
/// reads columns through it).
fn Editor::highlight_config(self : Editor) -> @model.HighlightConfig {
  { ..self.session.highlight_config(), tab_size: self.tab_width(), }
}

///|
fn[T] physical_equal_opt(a : T?, b : T?) -> Bool {
  match (a, b) {
    (Some(x), Some(y)) => physical_equal(x, y)
    (None, None) => true
    _ => false
  }
}

///|
/// How far the document is scrolled: the layout's y at the viewport's top
/// (the document's `scroll_top`).
pub fn Editor::scroll_top(self : Editor) -> Double {
  self.session.doc.scroll_top()
}

///|
/// The viewport's height.
pub fn Editor::viewport_height(self : Editor) -> Double {
  self.viewport_height
}

///|
/// Scroll to `top`, kept within the document (as a browser's scroller: from
/// 0 to the document's height less the viewport's).
pub fn Editor::scroll_to(self : Editor, top : Double) -> Unit {
  // In an operation, in order with what it asked (upstream's scrollTo).
  if self.ops.active() {
    self.ops.scroll_requests.push(Top(top))
  } else {
    self.apply_scroll(top, self.scroll_left())
  }
}

///|
fn Editor::clamp_scroll(self : Editor, top : Double) -> Double {
  let max = (self.session.doc.height() - self.viewport_height).max(0.0)
  top.clamp(min=0.0, max~)
}

///|
/// The viewport was resized: `width` is the text's (without a host's
/// gutter). The scroll stays within the document.
pub fn Editor::set_viewport(
  self : Editor,
  width~ : Double,
  height~ : Double,
) -> Unit {
  self.viewport_width = width
  self.viewport_height = height
  self.apply_scroll(self.scroll_top(), self.scroll_left())
}

///|
/// The viewport's width.
pub fn Editor::viewport_width(self : Editor) -> Double {
  self.viewport_width
}

///|
/// How far the document is scrolled horizontally (the document's
/// `scroll_left`).
pub fn Editor::scroll_left(self : Editor) -> Double {
  self.session.doc.scroll_left()
}

///|
/// Scroll horizontally to `left`, kept within the widest line (with room
/// for a cursor after it).
pub fn Editor::set_scroll_left(self : Editor, left : Double) -> Unit {
  if self.ops.active() {
    self.ops.scroll_requests.push(Left(left))
  } else {
    self.apply_scroll(self.scroll_top(), left)
  }
}

///|
fn Editor::clamp_scroll_x(self : Editor, left : Double) -> Double {
  if left <= 0.0 {
    return 0.0
  }
  let max = (self.content_width() - self.viewport_width).max(0.0)
  left.min(max)
}

///|
/// The width of the widest line, with room for a cursor after it.
pub fn Editor::content_width(self : Editor) -> Double {
  (self.ops.widest_cells(self.session.doc, self.tab_width()) + 1).to_double() *
  self.metrics.char_width
}

///|
/// Where to scroll from `screen_left` to show the positions `from` and
/// `to`, as upstream's calculateScrollPos does horizontally.
fn Editor::scroll_target_x(
  self : Editor,
  from : @selection.Pos,
  to : @selection.Pos,
  screen_left : Double,
) -> Double {
  let doc = self.session.doc
  let a = @commands.CommandHost::cursor_box(self, doc.clip_pos(from)).left
  let b = @commands.CommandHost::cursor_box(self, doc.clip_pos(to)).left
  let left = a.min(b)
  let mut right = a.max(b)
  let screen = self.viewport_width
  let too_wide = right - left > screen
  if too_wide {
    right = left + screen
  }
  if left < 10.0 {
    0.0
  } else if left < screen_left {
    (left - (if too_wide { 0.0 } else { 10.0 })).max(0.0)
  } else if right > screen + screen_left - 3.0 {
    right + (if too_wide { 0.0 } else { 10.0 }) - screen
  } else {
    screen_left
  }
}

///|
/// Scroll as little as needed to show the lines from `from` to `to` (as
/// much of them as fits, from the top), and the positions horizontally.
pub fn Editor::scroll_into_view(
  self : Editor,
  from : @selection.Pos,
  to : @selection.Pos,
) -> Unit {
  // In an operation, in order with what it asked (upstream's
  // scrollIntoView).
  if self.ops.active() {
    self.ops.scroll_requests.push(Show(from, to))
  } else {
    self.apply_scroll(
      self.scroll_target(from, to, self.scroll_top()),
      self.scroll_target_x(from, to, self.scroll_left()),
    )
  }
}

///|
/// Where to scroll from `screen_top` to show the lines from `from` to `to`,
/// as upstream's calculateScrollPos does vertically: as little as needed,
/// and all the way to an end of the document within a line of it. Lines
/// folded into another are measured as the line they show in.
fn Editor::scroll_target(
  self : Editor,
  from : @selection.Pos,
  to : @selection.Pos,
  screen_top : Double,
) -> Double {
  let doc = self.session.doc
  let first = @model.visual_line(
    @model.get_line(doc, doc.clip_pos(@selection.min_pos(from, to)).line),
  )
  let last = @model.visual_line(
    @model.get_line(doc, doc.clip_pos(@selection.max_pos(from, to)).line),
  )
  let top = @model.height_at_line(first).max(0.0)
  let mut bottom = @model.height_at_line(last) + last.height
  let screen = self.viewport_height
  if bottom - top > screen {
    bottom = top + screen
  }
  let snap = self.metrics.line_height
  let doc_bottom = doc.height()
  if top < screen_top {
    if top < snap {
      0.0
    } else {
      top
    }
  } else if bottom > screen_top + screen {
    let end = if bottom > doc_bottom - snap { doc_bottom } else { bottom }
    top.min(end - screen)
  } else {
    screen_top
  }
}

///|
/// Run `f` whenever an operation ends, before its scrolls apply (as
/// upstream updates its scroll bars before scrolling): a host whose
/// viewport depends on the document (scroll bars) sizes it there.
pub fn Editor::on_before_scroll(self : Editor, f : () -> Unit) -> Unit {
  self.before_scroll = Some(f)
}
