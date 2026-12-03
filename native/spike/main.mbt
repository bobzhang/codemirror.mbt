// Spike: CodeMirror's engine in a native macOS window. A `@headless.Editor`
// holds the document, runs the commands and lays text out on a monospace
// grid; gpui.mbt draws each visible line as one text item, the selection and
// the cursor as quads, and delivers keys and typed text. Text items name
// their face (font_family), which the vendored gpui.mbt branch adds.

///|
let font_family : String = "Menlo"

///|
let font_size : Double = 14.0

///|
let line_height : Double = 20.0

///|
let sample : String =
  #|// A native code editor: CodeMirror's engine, ported to MoonBit,
  #|// drawn by gpui.mbt. Arrows, Home/End, Cmd-Left/Right, Alt-Left/Right,
  #|// Shift to select, Cmd-Z to undo, Tab to indent. Type away.
  #|
  #|package main
  #|
  #|import "fmt"
  #|
  #|func main() {
  #|	for i := 0; i < 3; i++ {
  #|		fmt.Println("hello", i)
  #|	}
  #|}

///|
struct Spike {
  ed : @headless.Editor
  char_width : Double
  /// The first line shown.
  mut top_line : Int32
  /// The scripted run of `--smoke`, if any.
  smoke : Smoke?
  /// The host and window, for placing the input method's candidate window.
  host : @macos.Host
  window : @platform.WindowId
}

///|
/// A smoke step: post a key to the window, or save the frame shown.
priv enum SmokeStep {
  Press(@primitives.Key, @primitives.Modifiers)
  Capture(String)
}

///|
/// A scripted run (`--smoke`, with GPUI_NATIVE_E2E=1): keys posted through
/// the host's test hooks, frames saved as PPM files in `dir`.
priv struct Smoke {
  host : @macos.Host
  window : @platform.WindowId
  dir : String
  steps : Array[SmokeStep]
  mut at : Int32
  /// Idle ticks to wait before the next step, so posted keys arrive and the
  /// frame they cause is presented.
  mut wait : Int32
}

///|
/// Run the next smoke step on an idle tick; exit after the last.
fn Smoke::tick(self : Smoke) -> @app.EventOutcome {
  if self.wait > 0 {
    self.wait -= 1
    return @app.EventOutcome::none()
  }
  if self.at >= self.steps.length() {
    return @app.EventOutcome::exit()
  }
  let step = self.steps[self.at]
  self.at += 1
  self.wait = 6
  match step {
    Press(key, mods) =>
      if self.host.post_test_key(self.window, key, mods) is Err(e) {
        println("smoke: posting a key failed: \{describe(e)}")
        return @app.EventOutcome::exit()
      }
    Capture(name) =>
      match @testing.capture_frame(self.host, self.window) {
        Ok(frame) =>
          match frame.write_ppm(self.dir + name + ".ppm") {
            Ok(_) => println("smoke: saved \{name}")
            Err(e) => println("smoke: writing \{name} failed: \{describe(e)}")
          }
        Err(e) => println("smoke: capture failed: \{describe(e)}")
      }
  }
  @app.EventOutcome::none()
}

///|
fn color(r : Int32, g : Int32, b : Int32) -> @primitives.Color {
  @primitives.Color::rgba(r, g, b, 255).unwrap()
}

///|
fn rect(x : Double, y : Double, w : Double, h : Double) -> @primitives.Rect {
  @primitives.Rect::new(x, y, w, h).unwrap()
}

///|
/// The width of one cell of the monospace font, as CoreText measures it.
fn measure_cell() -> Double {
  let doc = @text.TextDocument::new("MMMMMMMMMM").unwrap()
  match @macos_text.measure(doc, font_family, font_size) {
    Ok(m) => (m.logical_rect().right() - m.logical_rect().left()) / 10.0
    Err(_) => font_size * 0.6
  }
}

///|
/// CodeMirror's name for a key chord (without Shift, passed separately), or
/// None for a plain character, which arrives as typed text instead.
fn key_name(key : @primitives.Key, mods : @primitives.Modifiers) -> String? {
  let base = match key {
    Character(c) =>
      if mods.control() || mods.alt() || mods.meta() {
        c.to_upper()
      } else {
        return None
      }
    Enter => "Enter"
    Escape => "Esc"
    Backspace => "Backspace"
    Delete => "Delete"
    Tab => "Tab"
    Space =>
      if mods.control() || mods.alt() || mods.meta() {
        "Space"
      } else {
        return None
      }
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
fn Spike::visible_lines(_ : Spike, metrics : @app.WindowMetrics) -> Int32 {
  (metrics.height() / line_height).floor().to_int()
}

///|
/// Scroll so the primary cursor is on screen.
fn Spike::follow_cursor(self : Spike, metrics : @app.WindowMetrics) -> Unit {
  let line = self.ed.doc().get_cursor().line
  let rows = self.visible_lines(metrics).max(1)
  if line < self.top_line {
    self.top_line = line
  } else if line >= self.top_line + rows {
    self.top_line = line - rows + 1
  }
}

///|
impl @app.WindowView for Spike with fn handle_event(self, event, metrics) {
  match event.kind() {
    CloseRequested => Ok(@app.EventOutcome::exit())
    Input(KeyPressed(key~, modifiers~, ..)) =>
      match key_name(key, modifiers) {
        Some(name) => {
          ignore(self.ed.press_key(name, shift=modifiers.shift()))
          self.follow_cursor(metrics)
          Ok(@app.EventOutcome::repaint())
        }
        None => Ok(@app.EventOutcome::none())
      }
    // Typed text, committed through AppKit's text input (and input methods).
    Composition(Commit(text~)) => {
      if text.length() == 1 {
        ignore(self.ed.type_char(text))
      } else {
        self.ed.insert_text(text)
      }
      self.follow_cursor(metrics)
      Ok(@app.EventOutcome::repaint())
    }
    Input(TextInput(text~)) => {
      for i in 0..<text.length() {
        ignore(
          self.ed.type_char(text.unsafe_view(start=i, end=i + 1).to_owned()),
        )
      }
      self.follow_cursor(metrics)
      Ok(@app.EventOutcome::repaint())
    }
    Input(Scroll(delta~, ..)) => {
      let lines = self.ed.doc().line_count()
      let step = if delta.y() > 0.0 { -3 } else { 3 }
      self.top_line = (self.top_line + step).clamp(
        min=0,
        max=(lines - 1).max(0),
      )
      Ok(@app.EventOutcome::repaint())
    }
    _ => Ok(@app.EventOutcome::none())
  }
}

///|
impl @app.WindowView for Spike with fn scene(self, metrics) {
  let viewport = metrics.logical_rect()
  guard viewport is Ok(viewport) else { return Err(viewport.unwrap_err()) }
  let builder = match @scene.SceneBuilder::new(viewport, metrics.scale()) {
    Ok(b) => b
    Err(e) => return Err(fail(e))
  }
  let width = metrics.width()
  if builder.quad(rect(0.0, 0.0, width, metrics.height()), color(253, 253, 250))
    is Err(e) {
    return Err(fail(e))
  }
  let doc = self.ed.doc()
  let rows = self.visible_lines(metrics) + 1
  let first = self.top_line
  let last = (first + rows).min(doc.line_count())
  let gutter = 8.0
  // Selections, under the text: whole rows between the ends.
  for range in doc.list_selections() {
    let from = range.from()
    let to = range.to()
    if from.line == to.line && from.ch == to.ch {
      continue
    }
    for line in from.line.max(first)..<(to.line + 1).min(last) {
      let text = doc.get_line(line).unwrap_or("")
      let start = if line == from.line { from.ch } else { 0 }
      let end = if line == to.line { to.ch } else { text.length() + 1 }
      let x0 = gutter + start.to_double() * self.char_width
      let x1 = gutter + end.to_double() * self.char_width
      let y = (line - first).to_double() * line_height
      if builder.quad(rect(x0, y, x1 - x0, line_height), color(200, 220, 255))
        is Err(e) {
        return Err(fail(e))
      }
    }
  }
  // Highlight what is shown (resuming where highlighting stopped).
  ignore(self.ed.session().highlight_to(last))
  // The text, one item per line (tabs drawn as spaces, at the layout's stops),
  // colored by token through color runs.
  for line in first..<last {
    let (text, map) = expand_tabs(doc.get_line(line).unwrap_or(""), 4)
    if text == "" {
      continue
    }
    let runs : Array[@scene.TextColorRun] = []
    match self.ed.session().line_spans(line) {
      Some(spans) =>
        for span in spans {
          match span.style {
            Some(style) =>
              match style_color(style) {
                Some(c) => {
                  let start = map[span.start]
                  let end = map[span.end]
                  if end > start {
                    runs.push({ start, end, color: c, })
                  }
                }
                None => ()
              }
            None => ()
          }
        }
      None => ()
    }
    let y = (line - first).to_double() * line_height
    let w = (text.length().to_double() * self.char_width + 4.0).min(2040.0)
    if builder.text(
        rect(gutter, y, w, line_height),
        text,
        font_size,
        color(30, 30, 30),
        Left,
        Center,
        w,
        line_height,
        None,
        font_family~,
        color_runs=runs,
      )
      is Err(e) {
      return Err(fail(e))
    }
  }
  // Cursors.
  for range in doc.list_selections() {
    let head = range.head
    if head.line < first || head.line >= last {
      continue
    }
    let box = @commands.CommandHost::cursor_box(self.ed, head)
    let y = (head.line - first).to_double() * line_height
    if builder.quad(
        rect(gutter + box.left, y + 2.0, 2.0, line_height - 4.0),
        color(20, 80, 220),
      )
      is Err(e) {
      return Err(fail(e))
    }
  }
  match builder.snapshot() {
    Ok(s) => Ok(s)
    Err(e) => Err(fail(e))
  }
}

///|
impl @app.WindowView for Spike with fn after_present(self, _) {
  // Keep an input method's candidate window at the cursor.
  let head = self.ed.doc().get_cursor()
  let line = head.line - self.top_line
  if line >= 0 {
    let x = 8.0 + @commands.CommandHost::cursor_box(self.ed, head).left
    let y = line.to_double() * line_height
    ignore(
      self.host.set_text_composition_caret(
        self.window,
        rect(x, y, 2.0, line_height),
      ),
    )
  }
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for Spike with fn on_idle(self, _) {
  // CodeMirror ends a pending key sequence after a pause.
  self.ed.pause()
  match self.smoke {
    Some(smoke) => Ok(smoke.tick())
    None => Ok(@app.EventOutcome::none())
  }
}

///|
/// Tabs as spaces up to the next stop, so the drawn text matches the layout,
/// with where each UTF-16 offset of `text` lands in the result (one entry past
/// the end, for span ends).
fn expand_tabs(text : String, tab : Int32) -> (String, Array[Int32]) {
  let out = StringBuilder()
  let map = []
  let mut col = 0
  for i in 0..<text.length() {
    map.push(col)
    let unit = text.code_unit_at(i)
    if unit == '\t' {
      let n = tab - col % tab
      for _ in 0..<n {
        out.write_char(' ')
      }
      col += n
    } else {
      out.write_string(text.unsafe_view(start=i, end=i + 1).to_owned())
      col += 1
    }
  }
  map.push(col)
  (out.to_string(), map)
}

///|
/// The color of a CodeMirror token style (its first class).
fn style_color(style : String) -> @primitives.Color? {
  let first = match style.split(" ").next() {
    Some(v) => v.to_owned()
    None => return None
  }
  match first {
    "keyword" => Some(color(119, 0, 136))
    "string" | "string-2" => Some(color(170, 17, 17))
    "comment" => Some(color(120, 120, 120))
    "number" => Some(color(17, 102, 68))
    "atom" | "builtin" => Some(color(34, 17, 153))
    "def" | "variable-2" | "variable-3" | "type" => Some(color(0, 85, 170))
    "operator" | "meta" => Some(color(90, 90, 90))
    _ => None
  }
}

///|
fn main {
  let smoke_run = @env.args().contains("--smoke")
  match @macos.Host::start() {
    Err(e) => println("could not start the macOS host: \{describe(e)}")
    Ok(host) => {
      // Measured once AppKit is up.
      let cell = measure_cell()
      @go.register()
      let ed = @headless.Editor::new(
        sample,
        mode=@mode.ModeSpec::new("text/x-go"),
        config=@mode.ModeConfig::new(tab_size=4, indent_unit=4),
        metrics={ char_width: cell, line_height, page_height: 600.0, },
      )
      ed.set_key_map("macDefault")
      let title = "CodeMirror on gpui.mbt (spike)"
      if smoke_run {
        run_smoke(host, ed, cell, title)
        ignore(host.stop())
        return
      }
      match host.create_window(title, 900.0, 600.0) {
        Err(e) => println("no window: \{describe(e)}")
        Ok(window) => {
          ignore(host.set_text_composition(window, true))
          let spike = {
            ed,
            char_width: cell,
            top_line: 0,
            smoke: None,
            host,
            window,
          }
          match @app.run_window(host, window, spike) {
            Ok(outcome) => println("closed after \{outcome.frames()} frames")
            Err(e) => println("window failed: \{describe(e)}")
          }
        }
      }
      ignore(host.stop())
    }
  }
}

///|
fn fail(_ : @scene.SceneBuilderError) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    InvalidInput,
    "spike scene",
    message="scene builder failed",
  )
}

///|
fn describe(e : @diagnostics.FrameworkError) -> String {
  "\{e.operation()}: \{e.message().unwrap_or("")}"
}

///|
/// The scripted run: start, four lines down, to the line end, typing, an
/// undo, a selection by Shift-Left, and a frame after each.
fn run_smoke(
  host : @macos.Host,
  ed : @headless.Editor,
  cell : Double,
  title : String,
) -> Unit {
  let none = @primitives.Modifiers::none()
  let shift = @primitives.Modifiers::new(
    shift=true,
    control=false,
    alt=false,
    meta=false,
  )
  let cmd = @primitives.Modifiers::new(
    shift=false,
    control=false,
    alt=false,
    meta=true,
  )
  let dir = @env.get_env_var("GPUI_SMOKE_DIR").unwrap_or("./")
  match host.create_window(title, 900.0, 600.0) {
    Err(e) => println("smoke: no window: \{describe(e)}")
    Ok(window) => {
      let steps : Array[SmokeStep] = [
        Capture("01-start"),
        Press(ArrowDown, none),
        Press(ArrowDown, none),
        Press(ArrowDown, none),
        Press(ArrowDown, none),
        Press(End, none),
        Capture("02-moved"),
        Press(Character("x"), none),
        Press(Character("y"), none),
        Press(Enter, none),
        Capture("03-typed"),
        Press(Character("z"), cmd),
        Capture("04-undone"),
        Press(ArrowLeft, shift),
        Press(ArrowLeft, shift),
        Press(ArrowLeft, shift),
        Capture("05-selected"),
      ]
      ignore(host.set_text_composition(window, true))
      let smoke = { host, window, dir, steps, at: 0, wait: 10, }
      let spike = {
        ed,
        char_width: cell,
        top_line: 0,
        smoke: Some(smoke),
        host,
        window,
      }
      match @app.run_window(host, window, spike, max_ticks=Some(5000)) {
        Ok(outcome) => println("smoke: done after \{outcome.frames()} frames")
        Err(e) => println("smoke: window failed: \{describe(e)}")
      }
    }
  }
}
