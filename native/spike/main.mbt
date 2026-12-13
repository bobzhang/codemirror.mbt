// Spike: CodeMirror's engine in a native macOS window. A `@headless.Editor`
// holds the document, runs the commands and lays text out on a monospace
// grid; the `view` package shows it (scrolling, mouse selection, painting);
// this shell puts the view in a gpui.mbt window, passing it the window's
// events and size and presenting what it paints.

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
  #|	fmt.Println(fib(20), primes(50))
  #|}
  #|
  #|// fib returns the nth Fibonacci number.
  #|func fib(n int) int {
  #|	a, b := 0, 1
  #|	for i := 0; i < n; i++ {
  #|		a, b = b, a+b
  #|	}
  #|	return a
  #|}
  #|
  #|// primes returns the primes below n, by the sieve of Eratosthenes.
  #|func primes(n int) []int {
  #|	composite := make([]bool, n)
  #|	var out []int
  #|	for i := 2; i < n; i++ {
  #|		if composite[i] {
  #|			continue
  #|		}
  #|		out = append(out, i)
  #|		for j := i * i; j < n; j += i {
  #|			composite[j] = true
  #|		}
  #|	}
  #|	return out
  #|}
  #|
  #|type point struct {
  #|	x, y float64
  #|}
  #|
  #|// dist is the distance between two points, squared.
  #|func (p point) dist(q point) float64 {
  #|	dx, dy := p.x-q.x, p.y-q.y
  #|	return dx*dx + dy*dy
  #|}
  #|
  #|func classify(n int) string {
  #|	switch {
  #|	case n < 0:
  #|		return "negative"
  #|	case n == 0:
  #|		return "zero"
  #|	case n%2 == 0:
  #|		return "even"
  #|	default:
  #|		return "odd"
  #|	}
  #|}
  #|
  #|var greeting = `a raw
  #|string over two lines`
  #|
  #|const limit = 1 << 10
  #|
  #|var banner = "a long line, wider than the window, so that End scrolls the view to the right to show where it ends: here"

///|
/// The window's view: the editor view, and the host and window it is in.
struct Spike {
  view : @view.EditorView
  /// The scripted run of `--smoke`, if any.
  smoke : Smoke?
  /// The host and window, for placing the input method's candidate window.
  host : @macos.Host
  window : @platform.WindowId
  /// Timestamp (ms) of the last key input, for CodeMirror's 50 ms sequence pause.
  mut last_key_ms : UInt64
}

///|
/// A smoke step: post a key or a click (of a count) to the window, or save
/// the frame shown.
priv enum SmokeStep {
  Press(@primitives.Key, @primitives.Modifiers)
  /// A click (of a count) at a point found when the step runs.
  Click(() -> (Double, Double), Int32)
  Compose(@primitives.CompositionEvent)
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
    Click(at, count) => {
      let (x, y) = at()
      let point = @primitives.Point::new(x, y).unwrap()
      if self.host.post_test_click_count(self.window, point, count) is Err(e) {
        println("smoke: posting a click failed: \{describe(e)}")
        return @app.EventOutcome::exit()
      }
    }
    Compose(event) =>
      if self.host.post_test_composition(self.window, event) is Err(e) {
        println("smoke: posting a composition failed: \{describe(e)}")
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
/// The width of one cell of the monospace font, as CoreText measures it.
fn measure_cell() -> Double {
  let doc = @text.TextDocument::new("MMMMMMMMMM").unwrap()
  match @macos_text.measure(doc, font_family, font_size) {
    Ok(m) => (m.logical_rect().right() - m.logical_rect().left()) / 10.0
    Err(_) => font_size * 0.6
  }
}

///|
impl @app.WindowView for Spike with fn handle_event(self, event, metrics) {
  self.view.set_size(metrics.width(), metrics.height())
  match event.kind() {
    CloseRequested | ExitRequested => Ok(@app.EventOutcome::exit())
    Resized(..) | ScaleChanged => Ok(@app.EventOutcome::repaint())
    Input(input) => {
      if input is KeyPressed(..) {
        self.last_key_ms = @env.now()
      }
      if self.view.handle_input(input) {
        Ok(@app.EventOutcome::repaint())
      } else {
        Ok(@app.EventOutcome::none())
      }
    }
    // Typed text and input methods' compositions, through AppKit's text
    // input.
    Composition(composition) => {
      self.view.handle_composition(composition)
      Ok(@app.EventOutcome::repaint())
    }
    _ => Ok(@app.EventOutcome::none())
  }
}

///|
impl @app.WindowView for Spike with fn scene(self, metrics) {
  let viewport = metrics.logical_rect()
  guard viewport is Ok(viewport) else { return Err(viewport.unwrap_err()) }
  self.view.set_size(metrics.width(), metrics.height())
  let builder = match @scene.SceneBuilder::new(viewport, metrics.scale()) {
    Ok(b) => b
    Err(e) => return Err(fail(e))
  }
  match self.view.paint(builder) {
    Ok(_) => ()
    Err(e) => return Err(fail(e))
  }
  match builder.snapshot() {
    Ok(s) => Ok(s)
    Err(e) => Err(fail(e))
  }
}

///|
impl @app.WindowView for Spike with fn after_present(self, _) {
  // Keep an input method's candidate window at the cursor.
  match self.view.cursor_rect() {
    Some(r) => ignore(self.host.set_text_composition_caret(self.window, r))
    None => ()
  }
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for Spike with fn on_idle(self, _) {
  // CodeMirror ends a pending key sequence after a 50 ms pause.
  let now = @env.now()
  if self.last_key_ms > 0UL &&
    now >= self.last_key_ms &&
    now - self.last_key_ms >= 50UL {
    self.view.editor().pause()
    self.last_key_ms = 0UL
  }
  // A drag held outside the view keeps scrolling it.
  if self.view.tick(now.to_double()) {
    return Ok(@app.EventOutcome::repaint())
  }
  match self.smoke {
    Some(smoke) => Ok(smoke.tick())
    None => Ok(@app.EventOutcome::none())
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
      // Ctrl-Q folds and unfolds, as upstream's folding demo binds it.
      ed.add_key_map(
        @commands.normalize_key_map(
          @commands.KeyMap::new({ "Ctrl-Q": @commands.Cmd("toggleFold") }),
        ),
      )
      let view = @view.EditorView::new(
        ed,
        font_family~,
        font_size~,
        line_height~,
        char_width=cell,
        fold_gutter=true,
      )
      let title = "CodeMirror on gpui.mbt (spike)"
      match host.create_window(title, 900.0, 600.0) {
        Err(e) => println("no window: \{describe(e)}")
        Ok(window) => {
          ignore(host.set_text_composition(window, true))
          let smoke = if smoke_run {
            Some(smoke_script(host, window, view))
          } else {
            None
          }
          let spike = { view, smoke, host, window, last_key_ms: 0UL, }
          let max_ticks = if smoke_run { Some(8000) } else { None }
          match @app.run_window(host, window, spike, max_ticks~) {
            Ok(outcome) => println("closed after \{outcome.frames()} frames")
            Err(e) => println("window failed: \{describe(e)}")
          }
        }
      }
      view.dispose()
      ed.dispose()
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
/// The scripted run (`--smoke`): four lines down, to the line end, typing,
/// an undo, a selection by Shift-Left, a click, an input method's
/// composition, a double and a triple click, paging down, the end of a long
/// line, and folds (Ctrl-Q, and a click on a fold marker); a frame after
/// each.
fn smoke_script(
  host : @macos.Host,
  window : @platform.WindowId,
  view : @view.EditorView,
) -> Smoke {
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
  // A click a little right of and below a position's cursor (where it is
  // when the click is posted).
  let click = (line : Int32, ch : Int32, count : Int32) => {
    Click(
      () => {
        let p = view.point_of(@selection.Pos::new(line, ch))
        (p.x() + 2.0, p.y() + line_height / 2.0)
      },
      count,
    )
  }
  // A click on a line's fold marker: the middle of the column left of the
  // text (the text starts 6 past the gutter; the column is a cell and 8).
  let fold_click = (line : Int32) => {
    Click(
      () => {
        let p = view.point_of(@selection.Pos::new(line, 0))
        (p.x() - 6.0 - (view.char_width + 8.0) / 2.0, p.y() + line_height / 2.0)
      },
      1,
    )
  }
  let ctrl = @primitives.Modifiers::new(
    shift=false,
    control=true,
    alt=false,
    meta=false,
  )
  let dir = @env.get_env_var("GPUI_SMOKE_DIR").unwrap_or("./")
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
    // Into "fmt" of `import "fmt"`.
    click(6, 9, 1),
    Capture("06-clicked"),
    // An input method composes "你好" there, then commits it.
    Compose(Start),
    Compose(Update(text="ni", cursor_utf16=2)),
    Capture("07-composing"),
    Compose(Update(text="你好", cursor_utf16=2)),
    Compose(Commit(text="你好")),
    Capture("08-composed"),
    // The word "main" of `func main() {`.
    click(8, 6, 2),
    Capture("09-word"),
    // The line of `for i := 0; ...`.
    click(9, 6, 3),
    Capture("10-line"),
    Press(PageDown, none),
    Press(PageDown, none),
    Capture("11-paged"),
    // The long last line's end: the view scrolls right.
    Press(ArrowDown, cmd),
    Press(End, none),
    Capture("12-scrolled-right"),
    // Back to the top, to `func main() {`, folded with Ctrl-Q.
    Press(ArrowUp, cmd),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(ArrowDown, none),
    Press(Character("q"), ctrl),
    Capture("13-folded"),
    // `func fib` folded from its marker in the gutter.
    fold_click(16),
    Capture("14-gutter-folded"),
  ]
  { host, window, dir, steps, at: 0, wait: 10, }
}
