// The editor's view on gpui.mbt: a `@headless.Editor` (document, commands,
// highlighting, monospace layout) shown in a scrolled viewport. It turns
// gpui.mbt input into editor operations (keys, committed text, mouse,
// scrolling) and paints the visible lines into a scene: line numbers, the
// selection, each line's text colored by token (color runs), and the cursors.
// It depends only on gpui.mbt's portable scene and event types; the host
// window delivers events and presents the scene.

///|
/// Colors of the view.
pub(all) struct Theme {
  background : @primitives.Color
  gutter : @primitives.Color
  line_number : @primitives.Color
  text : @primitives.Color
  selection : @primitives.Color
  cursor : @primitives.Color
  /// The scroll bars' thumbs.
  scrollbar : @primitives.Color
  /// A fold's replacement text, and the box behind it.
  fold : @primitives.Color
  fold_box : @primitives.Color
  /// The color of a CodeMirror token style, if it has one.
  token : (String) -> @primitives.Color?
}

///|
fn rgb(r : Int32, g : Int32, b : Int32) -> @primitives.Color {
  @primitives.Color::rgba(r, g, b, 255).unwrap()
}

///|
/// A light theme close to CodeMirror's default.
pub fn Theme::light() -> Theme {
  {
    background: rgb(253, 253, 250),
    gutter: rgb(245, 245, 242),
    line_number: rgb(153, 153, 153),
    text: rgb(30, 30, 30),
    selection: rgb(200, 220, 255),
    cursor: rgb(20, 80, 220),
    scrollbar: @primitives.Color::rgba(0, 0, 0, 80).unwrap(),
    fold: rgb(0, 0, 238),
    fold_box: rgb(232, 236, 248),
    token: style => {
      let first = match style.split(" ").next() {
        Some(v) => v.to_owned()
        None => return None
      }
      match first {
        "keyword" => Some(rgb(119, 0, 136))
        "string" | "string-2" => Some(rgb(170, 17, 17))
        "comment" => Some(rgb(120, 120, 120))
        "number" => Some(rgb(17, 102, 68))
        "atom" | "builtin" => Some(rgb(34, 17, 153))
        "def" | "variable-2" | "variable-3" | "type" => Some(rgb(0, 85, 170))
        "operator" | "meta" => Some(rgb(90, 90, 90))
        _ => None
      }
    },
  }
}

///|
pub struct EditorView {
  ed : @headless.Editor
  priv theme : Theme
  font_family : String
  font_size : Double
  line_height : Double
  char_width : Double
  /// The view's size (the editor's viewport is its text area, less the
  /// scroll bars).
  mut width : Double
  mut height : Double
  /// Whether the gutter has a fold markers' column.
  fold_gutter : Bool
  /// Whether the host has given the view a size yet (until then the
  /// editor's viewport is left as it was made).
  priv mut sized : Bool
  priv mut drag : Drag?
  /// A scroll bar's thumb being dragged.
  priv mut thumb : ThumbDrag?
}

///|
/// A view of `ed`, whose layout metrics (character width, line height) it
/// shares. Only one `EditorView` may be attached to an `Editor` at a time
/// (it installs `ed.on_before_scroll`). On native, call `EditorView::dispose()`
/// when done to break the view <-> editor reference cycle.
#alias(new, pending_deprecated="Use `EditorView(...)` instead")
pub fn EditorView::EditorView(
  ed : @headless.Editor,
  font_family~ : String,
  font_size~ : Double,
  line_height~ : Double,
  char_width~ : Double,
  theme~ : Theme = Theme::light(),
  fold_gutter~ : Bool = false,
) -> EditorView {
  let view = {
    ed,
    theme,
    font_family,
    font_size,
    line_height,
    char_width,
    width: 0.0,
    height: 0.0,
    sized: false,
    fold_gutter,
    drag: None,
    thumb: None,
  }
  // Every operation's scrolls resolve against the viewport its edits left
  // (a scroll bar come or gone), as upstream updates its bars first.
  ed.on_before_scroll(() => ignore(view.sync_viewport()))
  view
}

///|
pub fn EditorView::editor(self : EditorView) -> @headless.Editor {
  self.ed
}

///|
/// Detach this view from its editor, breaking the `before_scroll` reference
/// cycle on native. Call `view.editor().dispose()` afterwards if this view
/// was the sole owner of the editor.
pub fn EditorView::dispose(self : EditorView) -> Unit {
  self.ed.on_before_scroll(() => ())
  self.drag = None
  self.thumb = None
}

///|
/// The width of the line-number gutter: room for the last line's number
/// (at least two digits), so it grows as the document does.
fn EditorView::gutter_width(self : EditorView) -> Double {
  let doc = self.ed.doc()
  let digits = (doc.first_line() + doc.line_count()).to_string().length()
  digits.max(2).to_double() * self.char_width + 16.0 + self.fold_column()
}

///|
/// The width of the fold markers' column, right of the line numbers (none
/// without a fold gutter).
fn EditorView::fold_column(self : EditorView) -> Double {
  if self.fold_gutter {
    self.char_width + 8.0
  } else {
    0.0
  }
}

///|
/// A press in the gutter, as upstream's clickInGutter: on a fold marker's
/// column, the fold there toggles; it never moves the cursor. Whether the
/// press was in the gutter.
fn EditorView::press_gutter(
  self : EditorView,
  point : @primitives.Point,
) -> Bool {
  let gutter = self.gutter_width()
  if point.x() >= gutter {
    return false
  }
  if self.fold_gutter &&
    point.x() >= gutter - self.fold_column() &&
    point.y() >= 0.0 &&
    point.y() < self.height {
    let doc = self.ed.doc()
    let y = point.y() + self.ed.scroll_top()
    if y >= 0.0 && y < doc.height() {
      self.ed.toggle_fold_line(@model.line_at_height(doc, y))
    }
  }
  true
}

///|
/// The left edge of the text, in view coordinates.
fn EditorView::text_left(self : EditorView) -> Double {
  self.gutter_width() + 6.0
}

///|
/// The view was resized (the host reports its size before each frame).
pub fn EditorView::set_size(
  self : EditorView,
  width : Double,
  height : Double,
) -> Unit {
  self.width = width
  self.height = height
  self.sized = true
  ignore(self.sync_viewport())
}

///|
/// Keep the editor's viewport the view's text area less the scroll bars
/// shown (which an edit can change: a wider line, more lines, a wider
/// gutter).
fn EditorView::sync_viewport(self : EditorView) -> Bool {
  if !self.sized {
    return false
  }
  let width = self.width
  let height = self.height
  // The editor's viewport is the text area less the scroll bars shown, as
  // upstream's scroller leaves room for its bars, so that what is scrolled
  // into view is not under one.
  let (vertical, horizontal) = self.bars_shown()
  let text_width = (width - self.text_left()).max(0.0)
  let w = (text_width - (if vertical { bar_size } else { 0.0 })).max(0.0)
  let h = (height - (if horizontal { bar_size } else { 0.0 })).max(0.0)
  if h != self.ed.viewport_height() || w != self.ed.viewport_width() {
    self.ed.set_viewport(width=w, height=h)
    true
  } else {
    false
  }
}

///|
/// Around input: the viewport is in step before it and after it (the
/// operations it runs resize it before they scroll, through the editor's
/// before-scroll hook). Whether the view changed.
fn EditorView::around_input(self : EditorView, f : () -> Bool) -> Bool {
  ignore(self.sync_viewport())
  let changed = f()
  self.sync_viewport() || changed
}

///|
/// The document position at a point of the view.
pub fn EditorView::pos_at(
  self : EditorView,
  point : @primitives.Point,
) -> @selection.Pos {
  let x = (point.x() - self.text_left() + self.ed.scroll_left()).max(0.0)
  @commands.CommandHost::hit_test(self.ed, x, point.y() + self.ed.scroll_top())
}

///|
/// CodeMirror's name for a key chord (without Shift, which is passed
/// separately), or None for a plain character, which arrives as text.
pub fn key_name(key : @primitives.Key, mods : @primitives.Modifiers) -> String? {
  let chord = mods.control() || mods.alt() || mods.meta()
  let base = match key {
    Character(c) => if chord { c.to_upper() } else { return None }
    Space => if chord { "Space" } else { return None }
    Enter => "Enter"
    Escape => "Esc"
    Backspace => "Backspace"
    Delete => "Delete"
    Tab => "Tab"
    ArrowLeft => "Left"
    ArrowRight => "Right"
    ArrowUp => "Up"
    ArrowDown => "Down"
    Home => "Home"
    End => "End"
    PageUp => "PageUp"
    PageDown => "PageDown"
  }
  // As the browser's add_modifier_names: Alt, then Ctrl, then Cmd.
  let mut name = base
  if mods.alt() {
    name = "Alt-" + name
  }
  if mods.control() {
    name = "Ctrl-" + name
  }
  if mods.meta() {
    name = "Cmd-" + name
  }
  Some(name)
}

///|
/// Handle the host's text input: typing commits text directly, an input
/// method composes it first (shown in the document, underlined) and then
/// commits or cancels it. A commit outside a composition goes through the
/// key bindings when it is one character (`'c'` bindings, electric keys).
pub fn EditorView::handle_composition(
  self : EditorView,
  event : @primitives.CompositionEvent,
) -> Unit {
  ignore(
    self.around_input(() => {
      match event {
        Start => self.ed.compose_start()
        Update(text~, ..) => self.ed.compose_update(text)
        Commit(text~) =>
          if self.ed.is_composing() {
            self.ed.compose_commit(text)
          } else {
            self.commit(text)
          }
        Cancel => self.ed.compose_cancel()
      }
      true
    }),
  )
}

///|
/// Committed text outside a composition: one character (a code point) goes
/// through its binding (`'c'` bindings, electric keys), longer text is
/// inserted as one input.
fn EditorView::commit(self : EditorView, text : String) -> Unit {
  let one_char = text.length() == 1 ||
    (
      text.length() == 2 &&
      text[0].is_leading_surrogate() &&
      text[1].is_trailing_surrogate()
    )
  if one_char {
    ignore(self.ed.type_char(text))
  } else if text != "" {
    self.ed.insert_text(text)
  }
}

///|
/// Handle an input event; whether the view changed.
pub fn EditorView::handle_input(
  self : EditorView,
  event : @primitives.InputEvent,
) -> Bool {
  self.around_input(() => self.input(event))
}

///|
fn EditorView::input(self : EditorView, event : @primitives.InputEvent) -> Bool {
  match event {
    KeyPressed(key~, modifiers~, ..) =>
      match key_name(key, modifiers) {
        Some(name) => {
          let result = self.ed.press_key(name, shift=modifiers.shift())
          // Repaint when a binding ran or a multi-key sequence is pending.
          result.consumed() || self.ed.pending_keys() is Some(_)
        }
        None => {
          // Shift is tracked as upstream's display.shift, from every event.
          self.ed.set_shift(modifiers.shift())
          false
        }
      }
    KeyReleased(modifiers~, ..) => {
      self.ed.set_shift(modifiers.shift())
      false
    }
    TextInput(text~) => {
      self.commit(text)
      text != ""
    }
    PointerButtonPressed(position~, button=Primary, modifiers~) => {
      self.ed.set_shift(modifiers.shift())
      self.thumb = None
      if self.press_bar(position) || self.press_gutter(position) {
        // A gesture whose release was lost is over.
        self.end_drag()
      } else {
        self.press(position, modifiers, 1)
      }
      true
    }
    PointerButtonMultiClick(position~, button=Primary, modifiers~, click_count~) => {
      self.ed.set_shift(modifiers.shift())
      // As upstream's clickRepeat: a fourth click starts over.
      self.thumb = None
      if self.press_bar(position) || self.press_gutter(position) {
        self.end_drag()
      } else {
        self.press(position, modifiers, (click_count - 1) % 3 + 1)
      }
      true
    }
    PointerMoved(position~) =>
      if self.thumb is Some(_) {
        self.drag_thumb(position)
      } else {
        self.drag_to(position)
      }
    PointerButtonReleased(button=Primary, modifiers~, ..) => {
      self.ed.set_shift(modifiers.shift())
      self.thumb = None
      self.end_drag()
      false
    }
    Scroll(delta~, ..) => {
      let top = self.ed.scroll_top()
      let left = self.ed.scroll_left()
      self.ed.scroll_to(top - delta.y())
      self.ed.set_scroll_left(left - delta.x())
      top != self.ed.scroll_top() || left != self.ed.scroll_left()
    }
    _ => false
  }
}

///|
/// The primary cursor's box in view coordinates, if it is in the view: where
/// an input method puts its candidate window.
pub fn EditorView::cursor_rect(self : EditorView) -> @primitives.Rect? {
  let head = self.ed.doc().get_cursor()
  let box = @commands.CommandHost::cursor_box(self.ed, head)
  let y = box.top - self.ed.scroll_top()
  let x = self.text_left() + box.left - self.ed.scroll_left()
  if y + self.line_height <= 0.0 ||
    y >= self.ed.viewport_height() ||
    x < self.text_left() ||
    x >= self.text_left() + self.ed.viewport_width() {
    return None
  }
  @primitives.Rect::new(x, y, 2.0, self.line_height).to_option()
}

///|
/// Where `pos` (clipped to the document) is in the view: the top left of a
/// cursor there (upstream's cursorCoords, in view coordinates).
pub fn EditorView::point_of(
  self : EditorView,
  pos : @selection.Pos,
) -> @primitives.Point {
  let pos = self.ed.doc().clip_pos(pos)
  let box = @commands.CommandHost::cursor_box(self.ed, pos)
  @primitives.Point::new(
    self.text_left() + box.left - self.ed.scroll_left(),
    box.top - self.ed.scroll_top(),
  ).unwrap()
}
