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
  /// The view's size (the editor keeps the height, as its viewport's).
  mut width : Double
  priv mut drag : Drag?
}

///|
/// A view of `ed`, whose layout metrics (character width, line height) it
/// shares.
pub fn EditorView::new(
  ed : @headless.Editor,
  font_family~ : String,
  font_size~ : Double,
  line_height~ : Double,
  char_width~ : Double,
  theme~ : Theme = Theme::light(),
) -> EditorView {
  {
    ed,
    theme,
    font_family,
    font_size,
    line_height,
    char_width,
    width: 0.0,
    drag: None,
  }
}

///|
pub fn EditorView::editor(self : EditorView) -> @headless.Editor {
  self.ed
}

///|
/// The width of the line-number gutter: room for the last line's number
/// (at least two digits), so it grows as the document does.
fn EditorView::gutter_width(self : EditorView) -> Double {
  let doc = self.ed.doc()
  let digits = (doc.first_line() + doc.line_count()).to_string().length()
  digits.max(2).to_double() * self.char_width + 16.0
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
  if height != self.ed.viewport_height() {
    self.ed.set_viewport_height(height)
  }
}

///|
/// The document position at a point of the view.
pub fn EditorView::pos_at(
  self : EditorView,
  point : @primitives.Point,
) -> @selection.Pos {
  let x = (point.x() - self.text_left()).max(0.0)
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
  match event {
    Start => self.ed.compose_start()
    Update(text~, ..) => self.ed.compose_update(text)
    Commit(text~) =>
      if self.ed.composing_range() is Some(_) {
        self.ed.compose_commit(text)
      } else if text.length() == 1 {
        ignore(self.ed.type_char(text))
      } else {
        self.ed.insert_text(text)
      }
    Cancel => self.ed.compose_cancel()
  }
}

///|
/// Handle an input event; whether the view changed.
pub fn EditorView::handle_input(
  self : EditorView,
  event : @primitives.InputEvent,
) -> Bool {
  match event {
    KeyPressed(key~, modifiers~, ..) =>
      match key_name(key, modifiers) {
        Some(name) => {
          ignore(self.ed.press_key(name, shift=modifiers.shift()))
          true
        }
        None => false
      }
    TextInput(text~) => {
      for i in 0..<text.length() {
        ignore(
          self.ed.type_char(text.unsafe_view(start=i, end=i + 1).to_owned()),
        )
      }
      true
    }
    PointerButtonPressed(position~, button=Primary, modifiers~) => {
      self.press(position, modifiers, 1)
      true
    }
    PointerButtonMultiClick(position~, button=Primary, modifiers~, click_count~) => {
      self.press(position, modifiers, click_count)
      true
    }
    PointerMoved(position~) => self.drag_to(position)
    PointerButtonReleased(button=Primary, ..) => {
      // As upstream's leftButtonSelect when done: the next click's selection
      // is a history event of its own.
      if self.drag is Some(_) {
        self.ed.doc().history().clear_last_sel_origin()
      }
      self.drag = None
      false
    }
    Scroll(delta~, ..) => {
      let before = self.ed.scroll_top()
      self.ed.scroll_to(before - delta.y())
      before != self.ed.scroll_top()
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
  if y + self.line_height <= 0.0 || y >= self.ed.viewport_height() {
    return None
  }
  @primitives.Rect::new(self.text_left() + box.left, y, 2.0, self.line_height).to_option()
}

///|
/// Where `pos` is in the view: the top left of a cursor there (upstream's
/// cursorCoords, in view coordinates).
pub fn EditorView::point_of(
  self : EditorView,
  pos : @selection.Pos,
) -> @primitives.Point {
  let box = @commands.CommandHost::cursor_box(self.ed, pos)
  @primitives.Point::new(
    self.text_left() + box.left,
    box.top - self.ed.scroll_top(),
  ).unwrap()
}
