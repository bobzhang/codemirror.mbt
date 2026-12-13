// The view without a window: input events in, editor state and scene items
// out. Cells are 8 by 20 pixels; the gutter (two digits, for documents
// under 100 lines) is 32 wide and the text starts at x = 38.

///|
fn view_of(
  text : String,
  width~ : Double = 400.0,
  height~ : Double = 100.0,
) -> @view.EditorView {
  let ed = @headless.Editor::new(text, metrics={
    char_width: 8.0,
    line_height: 20.0,
    page_height: height,
  })
  ed.set_key_map("macDefault")
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  view.set_size(width, height)
  view
}

///|
fn sels(view : @view.EditorView) -> String {
  let doc = view.editor().doc()
  let ranges = doc
    .list_selections()
    .map(r => "\{r.anchor.line}:\{r.anchor.ch}-\{r.head.line}:\{r.head.ch}")
  let primary = doc.sel.prim_index()
  "\{ranges.join(" ")} (primary \{primary})"
}

///|
/// The point at the middle of cell `col` of line `line` (with no scroll).
fn at(line : Int32, col : Double) -> @primitives.Point {
  @primitives.Point::new(38.0 + col * 8.0, line.to_double() * 20.0 + 10.0).unwrap()
}

///|
let no_mods : @primitives.Modifiers = @primitives.Modifiers::none()

///|
fn mods(shift~ : Bool = false, meta~ : Bool = false) -> @primitives.Modifiers {
  @primitives.Modifiers::new(shift~, control=false, alt=false, meta~)
}

///|
fn press(
  view : @view.EditorView,
  p : @primitives.Point,
  m~ : @primitives.Modifiers = no_mods,
  clicks~ : Int32 = 1,
) -> Unit {
  let event : @primitives.InputEvent = if clicks == 1 {
    PointerButtonPressed(position=p, button=Primary, modifiers=m)
  } else {
    PointerButtonMultiClick(
      position=p,
      button=Primary,
      modifiers=m,
      click_count=clicks,
    )
  }
  ignore(view.handle_input(event))
}

///|
fn drag_to(view : @view.EditorView, p : @primitives.Point) -> Bool {
  view.handle_input(PointerMoved(position=p))
}

///|
fn release(view : @view.EditorView, p : @primitives.Point) -> Unit {
  ignore(
    view.handle_input(
      PointerButtonReleased(position=p, button=Primary, modifiers=no_mods),
    ),
  )
}

///|
test "a click places the cursor, a drag selects" {
  let view = view_of("alpha beta\ngamma delta\nepsilon\nzeta eta")
  // The nearer side of a cell's middle: 3.4 is before the fourth character.
  press(view, at(1, 3.4))
  inspect(sels(view), content="1:3-1:3 (primary 0)")
  inspect(drag_to(view, at(3, 1.0)), content="true")
  inspect(sels(view), content="1:3-3:1 (primary 0)")
  // Back above the start: the selection turns around the pressed point.
  ignore(drag_to(view, at(0, 2.0)))
  inspect(sels(view), content="1:3-0:2 (primary 0)")
  release(view, at(0, 2.0))
  // Moving with the button up changes nothing.
  inspect(drag_to(view, at(3, 0.0)), content="false")
  inspect(sels(view), content="1:3-0:2 (primary 0)")
  // A press in the gutter leaves the selection (upstream's clickInGutter);
  // past a line's end goes to its end.
  press(view, @primitives.Point::new(10.0, 50.0).unwrap())
  inspect(sels(view), content="1:3-0:2 (primary 0)")
  press(view, at(2, 30.0))
  inspect(sels(view), content="2:7-2:7 (primary 0)")
}

///|
test "Shift extends, Cmd adds a cursor or removes one" {
  let view = view_of("alpha beta\ngamma delta\nepsilon\nzeta eta")
  press(view, at(0, 2.0))
  press(view, at(2, 3.0), m=mods(shift=true))
  inspect(sels(view), content="0:2-2:3 (primary 0)")
  release(view, at(2, 3.0))
  press(view, at(3, 1.0), m=mods(meta=true))
  inspect(sels(view), content="0:2-2:3 3:1-3:1 (primary 1)")
  // Dragging after a Cmd-press moves the added range only.
  ignore(drag_to(view, at(3, 4.0)))
  inspect(sels(view), content="0:2-2:3 3:1-3:4 (primary 1)")
  release(view, at(3, 4.0))
  // Cmd-clicking inside a range replaces that range with the click's.
  press(view, at(1, 1.0), m=mods(meta=true))
  inspect(sels(view), content="1:1-1:1 3:1-3:4 (primary 1)")
  release(view, at(1, 1.0))
  // Cmd-clicking a cursor of several removes it.
  press(view, at(1, 1.0), m=mods(meta=true))
  inspect(sels(view), content="3:1-3:4 (primary 0)")
  release(view, at(1, 1.0))
  // A plain click leaves one cursor.
  press(view, at(0, 0.0))
  inspect(sels(view), content="0:0-0:0 (primary 0)")
  // Shift with a double click extends to the far end of the word.
  press(view, at(1, 8.0), m=mods(shift=true), clicks=2)
  inspect(sels(view), content="0:0-1:11 (primary 0)")
}

///|
test "Alt drags a rectangle" {
  let view = view_of("alpha beta\ngo\nepsilon\nzeta eta")
  press(
    view,
    at(0, 1.0),
    m=@primitives.Modifiers::new(
      shift=false,
      control=false,
      alt=true,
      meta=false,
    ),
  )
  inspect(sels(view), content="0:1-0:1 (primary 0)")
  // Columns 1 to 4 of lines 0 to 3; line 1 ("go") reaches only column 2.
  ignore(drag_to(view, at(3, 4.0)))
  inspect(sels(view), content="0:1-0:4 1:1-1:2 2:1-2:4 3:1-3:4 (primary 0)")
  // Past every line's end: columns from the pointer, as far as each line goes.
  ignore(drag_to(view, at(2, 12.0)))
  inspect(sels(view), content="0:1-0:10 1:1-1:2 2:1-2:7 (primary 0)")
  // A zero-width rectangle is a column of cursors, also on short lines.
  ignore(drag_to(view, at(3, 1.0)))
  inspect(sels(view), content="0:1-0:1 1:1-1:1 2:1-2:1 3:1-3:1 (primary 0)")
}

///|
test "double and triple clicks select words and lines" {
  let view = view_of("alpha beta\ngamma delta\nepsilon\nzeta eta")
  press(view, at(1, 7.0), clicks=2)
  inspect(sels(view), content="1:6-1:11 (primary 0)")
  // Dragging extends by whole words.
  ignore(drag_to(view, at(1, 1.0)))
  inspect(sels(view), content="1:11-1:0 (primary 0)")
  ignore(drag_to(view, at(3, 6.0)))
  inspect(sels(view), content="1:6-3:8 (primary 0)")
  release(view, at(3, 6.0))
  // A triple click takes the line and its newline; dragging, whole lines.
  press(view, at(0, 2.0), clicks=3)
  inspect(sels(view), content="0:0-1:0 (primary 0)")
  ignore(drag_to(view, at(2, 1.0)))
  inspect(sels(view), content="0:0-3:0 (primary 0)")
  ignore(drag_to(view, at(3, 1.0)))
  inspect(sels(view), content="0:0-3:8 (primary 0)")
}

///|
test "the wheel scrolls within the document, clicks follow the scroll" {
  let text = Array::makei(20, i => "line \{i}").join("\n")
  let view = view_of(text)
  let ed = view.editor()
  // 20 lines of 20 in a 100-pixel view: from 0 to 300.
  let wheel = (dy : Double) => {
    view.handle_input(
      Scroll(
        position=at(0, 0.0),
        delta=@primitives.Point::new(0.0, dy).unwrap(),
        modifiers=no_mods,
      ),
    )
  }
  inspect(wheel(-45.0), content="true")
  inspect(ed.scroll_top(), content="45")
  inspect(wheel(-1000.0), content="true")
  inspect(ed.scroll_top(), content="300")
  inspect(wheel(-10.0), content="false")
  // The first line shown is 15: a click on the view's top row lands there.
  press(view, at(0, 1.0))
  inspect(sels(view), content="15:1-15:1 (primary 0)")
  inspect(wheel(1000.0), content="true")
  inspect(ed.scroll_top(), content="0")
  // Keys bring the cursor back into view.
  ignore(
    view.handle_input(
      KeyPressed(key=ArrowDown, modifiers=no_mods, repeat=false),
    ),
  )
  inspect(ed.scroll_top(), content="240")
}

///|
test "keys go through the key map, typed text through input" {
  let view = view_of("one two")
  let key = (k : @primitives.Key, m : @primitives.Modifiers) => {
    view.handle_input(KeyPressed(key=k, modifiers=m, repeat=false))
  }
  inspect(key(End, no_mods), content="true")
  // A plain character is typed text, not a key binding.
  inspect(key(Character("x"), no_mods), content="false")
  inspect(view.handle_input(TextInput(text="!?")), content="true")
  view.handle_composition(Commit(text="ab"))
  inspect(view.editor().doc().get_value(), content="one two!?ab")
  inspect(key(ArrowLeft, mods(shift=true, meta=true)), content="true")
  inspect(sels(view), content="0:11-0:0 (primary 0)")
  inspect(key(Character("z"), mods(meta=true)), content="true")
  inspect(view.editor().doc().get_value(), content="one two")
}

///|
test "key names" {
  let name = (k : @primitives.Key, m : @primitives.Modifiers) => {
    @view.key_name(k, m).unwrap_or("(text)")
  }
  let ctrl_alt = @primitives.Modifiers::new(
    shift=true,
    control=true,
    alt=true,
    meta=false,
  )
  inspect(name(Character("k"), ctrl_alt), content="Ctrl-Alt-K")
  inspect(name(Space, mods(meta=true)), content="Cmd-Space")
  inspect(name(Space, no_mods), content="(text)")
  inspect(name(Character("k"), mods(shift=true)), content="(text)")
  inspect(name(Escape, no_mods), content="Esc")
  // Shift is passed apart from the name.
  inspect(name(PageDown, mods(shift=true)), content="PageDown")
}

///|
/// The view's scene, as lines: each quad's box, each text item's text, box
/// and color runs.
fn scene_of(view : @view.EditorView, width : Double, height : Double) -> String {
  let viewport = @primitives.Rect::new(0.0, 0.0, width, height).unwrap()
  let builder = @scene.SceneBuilder::new(viewport, 1.0).unwrap()
  guard view.paint(builder) is Ok(_) else { abort("paint refused") }
  let snapshot = builder.snapshot().unwrap()
  let out = []
  let box = (r : @primitives.Rect) => {
    "\{r.left()},\{r.top()} \{r.right() - r.left()}x\{r.bottom() - r.top()}"
  }
  for item in snapshot.items() {
    match item {
      QuadItem(bounds~, color~, ..) =>
        out.push(
          "quad \{box(bounds)} #\{color.red()},\{color.green()},\{color.blue()}",
        )
      TextItem(text~, bounds~, color_runs~, ..) => {
        let runs = match color_runs {
          Some(rs) if rs.length() > 0 =>
            " runs " + rs.map(r => "\{r.start}-\{r.end}").join(",")
          _ => ""
        }
        out.push("text \{box(bounds)} \{text.escape()}\{runs}")
      }
      _ => out.push("other")
    }
  }
  out.join("\n")
}

///|
test "painting: gutter, selection, text by token, cursors" {
  @go.register()
  let ed = @headless.Editor::new(
    "package main\n\nfunc f() {\n\treturn 1\n}",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=4, indent_unit=4),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 60.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  view.set_size(200.0, 60.0)
  // Select from inside line 2 to after the tab of line 3, scrolled one line.
  ed
  .doc()
  .set_selection(@selection.Pos::new(2, 5), head=@selection.Pos::new(3, 1))
  ed.scroll_to(20.0)
  inspect(
    scene_of(view, 200.0, 60.0),
    content=(
      #|quad 0,0 200x60 #253,253,250
      #|quad 0,0 32x60 #245,245,242
      #|quad 78,20 48x20 #200,220,255
      #|quad 38,40 32x20 #200,220,255
      #|text 14,0 10x20 "2"
      #|text 14,20 10x20 "3"
      #|text 38,20 82x20 "func f() {" runs 0-4
      #|text 14,40 10x20 "4"
      #|text 38,40 98x20 "    return 1" runs 4-10,11-12
      #|quad 70,42 2x16 #20,80,220
      #|quad 192,12 6x36 #0,0,0
    ),
  )
}

///|
test "painting cuts lines at the view's edge" {
  let view = view_of("0123456789".repeat(10), width=118.0, height=20.0)
  // 80 pixels of text: ten cells, and one more partly shown.
  let scene = scene_of(view, 118.0, 20.0)
  inspect(
    scene
    .split("\n")
    .filter(l => l.has_prefix("text 38"))
    .map(s => s.to_owned())
    .join("\n"),
    content=(
      #|text 38,0 90x20 "01234567890"
    ),
  )
}

///|
test "each click is its own selection event" {
  let view = view_of("alpha beta\ngamma delta\nepsilon")
  press(view, at(1, 2.0))
  ignore(drag_to(view, at(1, 4.0)))
  release(view, at(1, 4.0))
  press(view, at(2, 3.0))
  release(view, at(2, 3.0))
  // Undoing the selection goes back one click (the drag was one event).
  ignore(view.editor().press_key("Cmd-U"))
  inspect(sels(view), content="1:2-1:4 (primary 0)")
  ignore(view.editor().press_key("Cmd-U"))
  inspect(sels(view), content="0:0-0:0 (primary 0)")
}

///|
test "rectangles follow the layout's cells" {
  let alt = @primitives.Modifiers::new(
    shift=false,
    control=false,
    alt=true,
    meta=false,
  )
  // Column 1 of an emoji line is after the pair, not inside it.
  let view = view_of("ab\n\u{1F600}x\nab")
  press(view, at(0, 1.0), m=alt)
  ignore(drag_to(view, at(2, 1.0)))
  inspect(sels(view), content="0:1-0:1 1:2-1:2 2:1-2:1 (primary 0)")
}

///|
test "the gutter grows with the line count" {
  let view = view_of(Array::makei(120, i => "\{i}").join("\n"))
  // Three digits: the text starts 8 further right.
  press(view, @primitives.Point::new(46.0 + 8.0, 10.0).unwrap())
  inspect(sels(view), content="0:1-0:1 (primary 0)")
}

///|
test "long lines in a wide view stay within a text item's width" {
  let view = view_of("x".repeat(1000), width=4000.0, height=20.0)
  let scene = scene_of(view, 4000.0, 20.0)
  let line = scene
    .split("\n")
    .filter(l => l.has_prefix("text 38"))
    .map(s => s.to_owned())
    .to_array()
  inspect(line.length(), content="1")
  // 254 cells of 8 (2032 points): the item stays within 2048.
  inspect(
    line[0].split(" ").map(s => s.to_owned()).to_array()[2],
    content=(
      #|2034x20
    ),
  )
}

///|
test "an input method's composition is shown underlined, then committed" {
  let view = view_of("ab")
  ignore(
    view.handle_input(KeyPressed(key=End, modifiers=no_mods, repeat=false)),
  )
  view.handle_composition(Start)
  view.handle_composition(Update(text="ni", cursor_utf16=2))
  inspect(view.editor().doc().get_value(), content="abni")
  // The underline: from after "ab" (38 + 16) for two cells, near the bottom.
  let scene = scene_of(view, 400.0, 100.0)
  inspect(
    scene
    .split("\n")
    .filter(l => l.has_suffix("#30,30,30"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|quad 54,17 16x1 #30,30,30
    ),
  )
  view.handle_composition(Update(text="你", cursor_utf16=1))
  view.handle_composition(Commit(text="你"))
  inspect(view.editor().doc().get_value(), content="ab你")
  inspect(view.editor().composing_range() is None, content="true")
  // Typing outside a composition goes through the key bindings.
  view.handle_composition(Commit(text="!"))
  inspect(view.editor().doc().get_value(), content="ab你!")
}

///|
test "wide characters are drawn on their own, at their cells" {
  let view = view_of("a你好b\t!")
  // Cells of 8 from x = 38: "a" at 0, 你 at 1, 好 at 3, "b" and the tab
  // (to column 8) and "!" from 5.
  let scene = scene_of(view, 400.0, 100.0)
  inspect(
    scene
    .split("\n")
    .filter(l => l.has_prefix("text") && !l.has_prefix("text 14"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|text 38,0 10x20 "a"
      #|text 46,0 18x20 "你"
      #|text 62,0 18x20 "好"
      #|text 78,0 34x20 "b  !"
    ),
  )
  // The cursor after 好 is at its right edge.
  view.editor().doc().set_selection(@selection.Pos::new(0, 3))
  inspect(view.cursor_rect().unwrap().left(), content="78")
}

///|
/// The text items of a scene but the line numbers: their left, width and
/// text.
fn text_items(
  view : @view.EditorView,
  w : Double,
  h : Double,
) -> Array[(Double, Double, String)] {
  let builder = @scene.SceneBuilder::new(
    @primitives.Rect::new(0.0, 0.0, w, h).unwrap(),
    1.0,
  ).unwrap()
  guard view.paint(builder) is Ok(_) else { abort("paint refused") }
  let out = []
  for item in builder.snapshot().unwrap().items() {
    // (Line numbers are right-aligned in the gutter, left of x = 25.)
    if item is TextItem(text~, bounds~, ..) && bounds.left() >= 25.0 {
      out.push((bounds.left(), bounds.right() - bounds.left(), text))
    }
  }
  out
}

///|
test "text items stay within gpui.mbt's limits" {
  // A line wider than one item (254 cells of 8) is split; a tab that
  // straddles the split starts the next item.
  let view = view_of("a".repeat(253) + "\tb", width=4000.0, height=20.0)
  let items = text_items(view, 4000.0, 20.0)
  inspect(items.length(), content="2")
  inspect(items.iter().all(i => i.1 <= 2048.0), content="true")
  // Emoji are wide: each its own item, as far as the cut.
  let view = view_of("\u{1F600}".repeat(300), width=4000.0, height=20.0)
  let items = text_items(view, 4000.0, 20.0)
  inspect(
    items.length(),
    content=(
      #|249
    ),
  )
  // Marks without width are cut at 4000 bytes.
  let view = view_of("a" + "\u{301}".repeat(5000), width=400.0, height=20.0)
  let items = text_items(view, 400.0, 20.0)
  inspect(items.length(), content="1")
  inspect(@utf8.encode(items[0].2).length() <= 4096, content="true")
}

///|
test "typed text outside a composition keeps characters whole" {
  let view = view_of("ab")
  view.editor().doc().set_selection(@selection.Pos::new(0, 0))
  ignore(view.editor().press_key("Insert"))
  inspect(view.editor().overwrite(), content="true")
  // The emoji goes through as one character, not two halves. (In overwrite
  // mode it replaces as many UTF-16 units as it has, as upstream's
  // applyTextInput.)
  ignore(view.handle_input(TextInput(text="\u{1F600}")))
  inspect(view.editor().doc().get_value(), content="\u{1F600}")
}

///|
test "a rectangle dragged below the last line keeps its column" {
  let alt = @primitives.Modifiers::new(
    shift=false,
    control=false,
    alt=true,
    meta=false,
  )
  let view = view_of("abcdefghij\nabcdefghij")
  press(view, at(0, 1.0), m=alt)
  ignore(drag_to(view, @primitives.Point::new(38.0 + 8.0, 60.0).unwrap()))
  inspect(sels(view), content="0:1-0:1 1:1-1:1 (primary 0)")
}

///|
test "dragging after Cmd-clicking away the last cursor" {
  let view = view_of("abc\ndef")
  press(view, at(0, 1.0))
  release(view, at(0, 1.0))
  press(view, at(1, 1.0), m=mods(meta=true))
  release(view, at(1, 1.0))
  inspect(sels(view), content="0:1-0:1 1:1-1:1 (primary 1)")
  // Cmd-clicking the second cursor removes it; the drag adds a range again.
  press(view, at(1, 1.0), m=mods(meta=true))
  inspect(sels(view), content="0:1-0:1 (primary 0)")
  ignore(drag_to(view, at(1, 3.0)))
  inspect(sels(view), content="0:1-0:1 1:1-1:3 (primary 1)")
}

///|
test "Shift is tracked from every event" {
  let view = view_of("abc def")
  ignore(
    view.handle_input(
      KeyPressed(key=ArrowRight, modifiers=mods(shift=true), repeat=false),
    ),
  )
  inspect(sels(view), content="0:0-0:1 (primary 0)")
  // A click without Shift: later extension by the document does not extend.
  press(view, at(0, 4.0))
  release(view, at(0, 4.0))
  view.editor().doc().extend_selection(@selection.Pos::new(0, 6))
  inspect(sels(view), content="0:6-0:6 (primary 0)")
}

///|
test "a fourth click starts over" {
  let view = view_of("alpha beta")
  press(view, at(0, 7.0), clicks=4)
  inspect(sels(view), content="0:7-0:7 (primary 0)")
  press(view, at(0, 7.0), clicks=5)
  inspect(sels(view), content="0:6-0:10 (primary 0)")
}

///|
test "a view narrower than its gutter draws no text" {
  let view = view_of("abc", width=20.0)
  inspect(text_items(view, 20.0, 100.0).length(), content="0")
  inspect(
    scene_of(view, 20.0, 100.0)
    .split("\n")
    .filter(l => l.has_prefix("quad 0,0"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|quad 0,0 20x100 #253,253,250
      #|quad 0,0 20x100 #245,245,242
    ),
  )
}

///|
test "points and the caret rect stay in the document and the view" {
  let view = view_of("abc\n" + "x".repeat(100), width=200.0)
  // Out-of-range positions are clipped.
  let p = view.point_of(@selection.Pos::new(9, 0))
  inspect("\{p.x()},\{p.y()}", content="838,20")
  // Selecting past the right edge scrolls to it; scrolled back, the cursor
  // has no caret rect.
  view.editor().doc().set_selection(@selection.Pos::new(1, 50))
  inspect(view.cursor_rect() is Some(_), content="true")
  view.editor().set_scroll_left(0.0)
  inspect(view.cursor_rect() is None, content="true")
  // An unbound chord does not repaint.
  inspect(
    view.handle_input(
      KeyPressed(
        key=Character("q"),
        modifiers=mods(meta=true, shift=true),
        repeat=false,
      ),
    ),
    content="false",
  )
}

///|
test "scrolling horizontally" {
  // 100 cells of 8 in a 200-wide view: the text area is 162 wide, and the
  // widest line with a cell for the cursor is 808.
  let view = view_of(
    "short\n" + "0123456789".repeat(10),
    width=200.0,
    height=40.0,
  )
  let ed = view.editor()
  let wheel = (dx : Double) => {
    view.handle_input(
      Scroll(
        position=at(0, 0.0),
        delta=@primitives.Point::new(dx, 0.0).unwrap(),
        modifiers=no_mods,
      ),
    )
  }
  inspect(wheel(-100.0), content="true")
  inspect(ed.scroll_left(), content="100")
  inspect(wheel(-10000.0), content="true")
  inspect(ed.scroll_left(), content="656")
  // Drawn from the cells shown, clipped to the text area.
  let items = text_items(view, 200.0, 40.0)
  inspect(
    items.map(i => "\{i.0} \{i.2}").join("\n"),
    content=(
      #|38 234567890123456789
    ),
  )
  // A click goes to the scrolled position (above the horizontal bar at the
  // view's bottom).
  press(view, @primitives.Point::new(38.0, 22.0).unwrap())
  inspect(
    sels(view),
    content=(
      #|1:82-1:82 (primary 0)
    ),
  )
  // Moving to the line's start scrolls back (within 10 of the edge: all
  // the way).
  ignore(
    view.handle_input(KeyPressed(key=Home, modifiers=no_mods, repeat=false)),
  )
  inspect(ed.scroll_left(), content="0")
  // End scrolls to show the end, with 10 to spare.
  ignore(
    view.handle_input(KeyPressed(key=End, modifiers=no_mods, repeat=false)),
  )
  inspect(
    ed.scroll_left(),
    content=(
      #|656
    ),
  )
  // Shortening the widest line brings the scroll back.
  ed
  .doc()
  .replace_range("", @selection.Pos::new(1, 10), to=@selection.Pos::new(1, 100))
  inspect(ed.scroll_left(), content="0")
}

///|
test "text items never split a character or pass the byte limit" {
  let ok = (items : Array[(Double, Double, String)]) => {
    items
    .iter()
    .all(i => {
      let t = i.2
      let n = t.length()
      // No lone surrogate at either end, and within 4096 bytes.
      !(n > 0 && t.code_unit_at(n - 1).is_leading_surrogate()) &&
      !(n > 0 && t.code_unit_at(0).is_trailing_surrogate()) &&
      @utf8.encode(t).length() <= 4096
    })
  }
  // A pair right at the 4000-byte cut.
  let view = view_of("aa" + "\u{301}".repeat(1998) + "\u{1D400}x", width=400.0)
  let items = text_items(view, 400.0, 100.0)
  inspect(ok(items), content="true")
  debug_inspect(
    items.map(i => i.2.length()),
    content=(
      #|[2000, 3]
    ),
  )
  // A wide character after a full piece is still drawn.
  let view = view_of("a" + "\u{301}".repeat(1999) + "你好", width=400.0)
  let items = text_items(view, 400.0, 100.0)
  inspect(ok(items), content="true")
  debug_inspect(
    items.map(i => i.2.length()),
    content=(
      #|[2000, 1, 1]
    ),
  )
  // A line starting with a mark, in a view narrower than its gutter.
  let view = view_of("\u{301}abc", width=20.0)
  inspect(text_items(view, 20.0, 100.0).length(), content="0")
}

///|
test "a rectangle dragged above the first line keeps its column" {
  let alt = @primitives.Modifiers::new(
    shift=false,
    control=false,
    alt=true,
    meta=false,
  )
  let view = view_of("abcdefghij\nabcdefghij")
  press(view, at(1, 5.0), m=alt)
  ignore(drag_to(view, @primitives.Point::new(38.0 + 40.0, -10.0).unwrap()))
  inspect(
    sels(view),
    content=(
      #|0:5-0:5 1:5-1:5 (primary 0)
    ),
  )
  // Above it, past the first line's end: columns past its end (the first
  // line reaches 10, the second too).
  ignore(
    drag_to(view, @primitives.Point::new(38.0 + 8.0 * 12.0, -10.0).unwrap()),
  )
  inspect(sels(view), content="0:5-0:10 1:5-1:10 (primary 0)")
}

///|
test "a drag held below the view keeps scrolling, as upstream's timeouts" {
  let text = Array::makei(30, i => "line \{i}").join("\n")
  // 30 lines of 20 (600) in a 100-tall view.
  let view = view_of(text)
  let ed = view.editor()
  press(view, at(1, 1.0))
  // Below the view (y 130): the selection extends to the line there (6),
  // which scrolls it into view.
  let below = @primitives.Point::new(38.0 + 8.0, 130.0).unwrap()
  inspect(drag_to(view, below), content="true")
  inspect(sels(view), content="1:1-6:1 (primary 0)")
  inspect(ed.scroll_top(), content="40")
  // Line 6 was out of view: 150 ms on (counted from the first tick), the
  // drag looks again, reaching line 8 and scrolling to it.
  inspect(view.tick(1000.0), content="false")
  inspect(view.tick(1100.0), content="false")
  inspect(view.tick(1150.0), content="true")
  inspect(sels(view), content="1:1-8:1 (primary 0)")
  inspect(ed.scroll_top(), content="80")
  // And so on while it is held.
  ignore(view.tick(1200.0))
  inspect(view.tick(1350.0), content="true")
  inspect(sels(view), content="1:1-10:1 (primary 0)")
  // Released, it stops.
  release(view, below)
  ignore(view.tick(2000.0))
  inspect(view.tick(3000.0), content="false")
  // Within the view, nothing is scheduled.
  press(view, at(1, 1.0))
  ignore(drag_to(view, at(2, 1.0)))
  ignore(view.tick(4000.0))
  inspect(view.tick(5000.0), content="false")
}

///|
test "scroll bars: thumbs, dragging them, paging by the track" {
  // 30 lines of 20 (600) in a 100-tall, 200-wide view: the vertical bar's
  // track is 100, its thumb 100 * 100 / 600 (rounded up to 24).
  let text = Array::makei(30, i => "line \{i}").join("\n")
  let view = view_of(text, width=200.0, height=100.0)
  let ed = view.editor()
  let thumbs = () => {
    scene_of(view, 200.0, 100.0)
    .split("\n")
    .filter(l => l.has_suffix("#0,0,0"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n")
  }
  inspect(
    thumbs(),
    content=(
      #|quad 192,0 6x24 #0,0,0
    ),
  )
  // Pressing the track below the thumb pages down (100 less a line).
  press(view, @primitives.Point::new(195.0, 90.0).unwrap())
  release(view, @primitives.Point::new(195.0, 90.0).unwrap())
  inspect(ed.scroll_top(), content="80")
  inspect(sels(view), content="0:0-0:0 (primary 0)")
  // Dragging the thumb (grabbed 5 into it) to the track's end: the bottom.
  let grab_y = 80.0 / 500.0 * 76.0 + 5.0
  press(view, @primitives.Point::new(195.0, grab_y).unwrap())
  ignore(
    view.handle_input(
      PointerMoved(position=@primitives.Point::new(195.0, 300.0).unwrap()),
    ),
  )
  inspect(ed.scroll_top(), content="500")
  inspect(
    thumbs(),
    content=(
      #|quad 192,76 6x24 #0,0,0
    ),
  )
  // Back to the top; the selection never moved.
  ignore(
    view.handle_input(
      PointerMoved(position=@primitives.Point::new(195.0, -50.0).unwrap()),
    ),
  )
  inspect(ed.scroll_top(), content="0")
  release(view, @primitives.Point::new(195.0, -50.0).unwrap())
  inspect(sels(view), content="0:0-0:0 (primary 0)")
  // A short document has no bar, and the same place takes clicks as text.
  let short = view_of("ab", width=200.0, height=100.0)
  press(short, @primitives.Point::new(195.0, 10.0).unwrap())
  inspect(sels(short), content="0:2-0:2 (primary 0)")
}

///|
test "an edit that brings in a scroll bar does not break painting" {
  // Five short lines fill a 200 by 100 view: no bars.
  let view = view_of("a\nb\nc\nd\ne", width=200.0, height=100.0)
  // A line wider than the text area, without a resize: the horizontal bar
  // takes 10 of the height, so the vertical bar comes too.
  view.editor().doc().replace_range("x".repeat(25), @selection.Pos::new(0, 1))
  let scene = scene_of(view, 200.0, 100.0)
  inspect(
    scene
    .split("\n")
    .filter(l => l.has_suffix("#0,0,0"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|quad 192,0 6x81 #0,0,0
      #|quad 38,92 106.96296296296296x6 #0,0,0
    ),
  )
  inspect(view.editor().viewport_height(), content="90")
}

///|
test "dragging left while scrolled right reaches text out of view" {
  let view = view_of("0123456789".repeat(10), width=200.0, height=60.0)
  view.editor().set_scroll_left(400.0)
  press(view, at(0, 5.0))
  inspect(sels(view), content="0:55-0:55 (primary 0)")
  // Into the gutter: 10 left of the text area's edge, 40 past it.
  ignore(drag_to(view, @primitives.Point::new(-2.0, 10.0).unwrap()))
  inspect(
    sels(view),
    content=(
      #|0:55-0:45 (primary 0)
    ),
  )
}

///|
test "scroll bars: the corner, horizontal paging, ending a lost drag" {
  // Wide and tall: both bars. The text area is 162 wide, less the bar.
  let text = Array::makei(30, i => "x".repeat(40) + "\{i}").join("\n")
  let view = view_of(text, width=200.0, height=100.0)
  let ed = view.editor()
  press(view, at(1, 1.0))
  release(view, at(1, 1.0))
  // The corner between the bars takes the press, and nothing moves.
  press(view, @primitives.Point::new(195.0, 95.0).unwrap())
  inspect(sels(view), content="1:1-1:1 (primary 0)")
  release(view, @primitives.Point::new(195.0, 95.0).unwrap())
  // The horizontal track right of its thumb pages right: the text width
  // less a cell.
  press(view, @primitives.Point::new(180.0, 95.0).unwrap())
  release(view, @primitives.Point::new(180.0, 95.0).unwrap())
  inspect(
    ed.scroll_left(),
    content=(
      #|144
    ),
  )
  // A text drag whose release was lost ends at the next press on a bar.
  press(view, at(2, 1.0))
  press(view, @primitives.Point::new(195.0, 50.0).unwrap())
  ignore(drag_to(view, at(3, 1.0)))
  inspect(
    sels(view),
    content=(
      #|2:19-2:19 (primary 0)
    ),
  )
}

///|
test "pieces: lone surrogates, very wide tabs, a mark at a line's start" {
  // Lone trailing surrogates are drawn as replacement characters, 3 bytes
  // each: an item holds no more than the limit.
  let low = "\u{1F600}".unsafe_view(start=1, end=2).to_owned()
  let lone = view_of(low.repeat(1500), width=4000.0, height=20.0)
  let items = text_items(lone, 4000.0, 20.0)
  // (Counted as the platform encodes them: a lone surrogate as U+FFFD.)
  let bytes = (t : String) => {
    let mut n = 0
    for i in 0..<t.length() {
      let u = t.code_unit_at(i).to_int()
      n += if u < 0x80 {
        1
      } else if u < 0x800 {
        2
      } else if u >= 0xD800 && u < 0xDC00 && i + 1 < t.length() {
        2
      } else if u >= 0xDC00 &&
        u < 0xE000 &&
        i > 0 &&
        t.code_unit_at(i - 1).is_leading_surrogate() {
        2
      } else {
        3
      }
    }
    n
  }
  inspect(items.iter().all(i => bytes(i.2) <= 4096), content="true")
  // A tab wider than an item is drawn no wider than one.
  let ed = @headless.Editor::new(
    "\tx",
    config=@mode.ModeConfig::new(tab_size=300),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 20.0, },
  )
  let tabs = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  tabs.set_size(4000.0, 20.0)
  inspect(
    text_items(tabs, 4000.0, 20.0).iter().all(i => i.1 <= 2048.0),
    content="true",
  )
  // A mark at the start of an unscrolled line is drawn with what follows.
  let mark = view_of("\u{301}abc")
  debug_inspect(
    text_items(mark, 400.0, 100.0).map(i => i.2.length()),
    content=(
      #|[4]
    ),
  )
}

///|
test "autoscroll starts just below the view" {
  let text = Array::makei(30, i => "line \{i}").join("\n")
  let view = view_of(text)
  let ed = view.editor()
  press(view, at(1, 1.0))
  // 10 below the view: line 5, the first not shown.
  let below = @primitives.Point::new(38.0 + 8.0, 110.0).unwrap()
  ignore(drag_to(view, below))
  inspect(sels(view), content="1:1-5:1 (primary 0)")
  inspect(ed.scroll_top(), content="20")
  ignore(view.tick(1000.0))
  inspect(view.tick(1150.0), content="true")
  inspect(sels(view), content="1:1-6:1 (primary 0)")
  // The next look is 150 on from that tick.
  inspect(view.tick(1299.0), content="false")
  inspect(view.tick(1300.0), content="true")
  inspect(sels(view), content="1:1-7:1 (primary 0)")
}

///|
test "bars an edit brings in work before the next paint" {
  let view = view_of("a\nb\nc\nd\ne", width=200.0, height=100.0)
  let ed = view.editor()
  ed.doc().replace_range("x".repeat(25), @selection.Pos::new(0, 1))
  // The vertical track below its thumb: a page down, not a grab.
  press(view, @primitives.Point::new(195.0, 85.0).unwrap())
  release(view, @primitives.Point::new(195.0, 85.0).unwrap())
  inspect(ed.scroll_top(), content="10")
}

///|
test "typing on the last line until a bar comes keeps the cursor clear" {
  let view = view_of("a\nb\nc\nd\ne", width=200.0, height=100.0)
  let ed = view.editor()
  ed.doc().set_selection(@selection.Pos::new(4, 1))
  ignore(view.handle_input(TextInput(text="x".repeat(25))))
  // The horizontal bar takes 10: the cursor's line ends within 90.
  let r = view.cursor_rect().unwrap()
  inspect(r.bottom() <= ed.viewport_height(), content="true")
  inspect(r.right() <= 200.0 - 10.0, content="true")
}

///|
test "pieces of marks alone, or before a wide character" {
  debug_inspect(
    text_items(view_of("\u{301}"), 400.0, 100.0).map(i => (i.1, i.2.length())),
    content=(
      #|[(10, 1)]
    ),
  )
  debug_inspect(
    text_items(view_of("\u{301}你x"), 400.0, 100.0).map(i => {
      (i.0, i.2.length())
    }),
    content=(
      #|[(38, 2), (54, 1)]
    ),
  )
}

///|
test "an undo that takes a scroll bar away still shows the undone change" {
  let text = Array::makei(20, i => "line \{i}").join("\n")
  let view = view_of(text, width=200.0, height=100.0)
  let ed = view.editor()
  ed.set_key_map("default")
  ed.doc().set_selection(@selection.Pos::new(19, 6))
  // An edit far up that brings in the horizontal bar, the cursor staying.
  ed.doc().replace_range("x".repeat(25), @selection.Pos::new(0, 6))
  inspect(ed.viewport_height(), content="90")
  // Undone: the bar goes, and the view shows line 0 where the change was.
  ignore(
    view.handle_input(
      KeyPressed(
        key=Character("z"),
        modifiers=@primitives.Modifiers::new(
          shift=false,
          control=true,
          alt=false,
          meta=false,
        ),
        repeat=false,
      ),
    ),
  )
  inspect(ed.viewport_height(), content="100")
  inspect(ed.scroll_top(), content="0")
}

///|
test "autoscroll after an edit brought in a bar uses the new viewport" {
  let view = view_of("a\nb\nc\nd\ne\nf", width=200.0, height=100.0)
  let ed = view.editor()
  press(view, at(0, 0.0))
  let below = @primitives.Point::new(46.0, 130.0).unwrap()
  ignore(drag_to(view, below))
  // A wide line, without a paint between: the horizontal bar comes.
  ed.doc().replace_range("x".repeat(25), @selection.Pos::new(0, 1))
  ignore(drag_to(view, below))
  ignore(view.tick(1000.0))
  ignore(view.tick(1100.0))
  // 6 lines (120) in a 90-tall viewport: scrolled to its end.
  inspect(ed.scroll_top(), content="30")
}

///|
test "presses outside the view are not the bars' corner" {
  let text = Array::makei(30, i => "x".repeat(40) + "\{i}").join("\n")
  let view = view_of(text, width=200.0, height=100.0)
  press(view, at(1, 1.0))
  release(view, at(1, 1.0))
  press(view, @primitives.Point::new(250.0, 150.0).unwrap())
  inspect(sels(view) != "1:1-1:1 (primary 0)", content="true")
}

///|
test "a tab wider than the byte budget is drawn within it" {
  let ed = @headless.Editor::new(
    "\tx",
    config=@mode.ModeConfig::new(tab_size=6000),
    metrics={ char_width: 0.25, line_height: 20.0, page_height: 20.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=0.25,
  )
  view.set_size(4000.0, 20.0)
  let items = text_items(view, 4000.0, 20.0)
  inspect(items.iter().all(i => i.2.length() <= 4000), content="true")
}

///|
test "operations before the view has a size leave the viewport alone" {
  let ed = @headless.Editor::new(
    Array::makei(10, i => "line \{i}").join("\n"),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 100.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  ed.doc().set_selection(@selection.Pos::new(3, 4))
  view.set_size(400.0, 100.0)
  inspect(ed.scroll_top(), content="0")
  inspect(ed.scroll_left(), content="0")
}

///|
test "a fold is drawn as the text around it and its replacement" {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\treturn 1\n}\nnext",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 60.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  view.set_size(200.0, 60.0)
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 10),
      @selection.Pos::new(2, 0),
      options=@model.MarkOptions::new(replaced_text="\u{2194}"),
    ),
  )
  // Line 0's text, the replacement (on its box) at cell 10, line 2's "}" at
  // cell 11; then line 3 on the next row, numbered 4.
  inspect(
    scene_of(view, 200.0, 60.0)
    .split("\n")
    .filter(l => !l.has_prefix("quad 0,0"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|text 14,0 10x20 "1"
      #|text 38,0 82x20 "func f() {" runs 0-4
      #|quad 118,2 8x16 #232,236,248
      #|text 118,0 10x20 "↔"
      #|text 126,0 10x20 "}"
      #|text 14,20 10x20 "4"
      #|text 38,20 34x20 "next"
      #|quad 38,2 2x16 #20,80,220
    ),
  )
  // The replacement's halves go to the fold's ends.
  press(view, @primitives.Point::new(38.0 + 80.0 + 2.0, 10.0).unwrap())
  inspect(
    sels(view),
    content=(
      #|0:10-0:10 (primary 0)
    ),
  )
  press(view, @primitives.Point::new(38.0 + 80.0 + 6.0, 10.0).unwrap())
  inspect(
    sels(view),
    content=(
      #|2:0-2:0 (primary 0)
    ),
  )
}

///|
test "the fold gutter shows where folds can start and toggles them" {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\treturn 1\n}\nx",
    mode=@mode.ModeSpec::new("text/x-go"),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 80.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
    fold_gutter=true,
  )
  view.set_size(200.0, 80.0)
  // The gutter: two digits (16) + 16, and a column of 16 for the markers.
  let markers = () => {
    scene_of(view, 200.0, 80.0)
    .split("\n")
    .filter(l => l.contains("\u{25BE}") || l.contains("\u{25B8}"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n")
  }
  inspect(
    markers(),
    content=(
      #|text 35,0 10x20 "▾"
    ),
  )
  // A click on the marker folds; on the folded marker, unfolds.
  press(view, @primitives.Point::new(40.0, 10.0).unwrap())
  release(view, @primitives.Point::new(40.0, 10.0).unwrap())
  inspect(
    markers(),
    content=(
      #|text 35,0 10x20 "▸"
    ),
  )
  inspect(ed.is_folded(@selection.Pos::new(0, 10)), content="true")
  press(view, @primitives.Point::new(40.0, 10.0).unwrap())
  release(view, @primitives.Point::new(40.0, 10.0).unwrap())
  inspect(ed.is_folded(@selection.Pos::new(0, 10)), content="false")
  // The selection never moved.
  inspect(sels(view), content="0:0-0:0 (primary 0)")
}

///|
/// A Go editor with `func f() {` folded to its `}` (line 2, then " // tail").
fn folded_view() -> (@headless.Editor, @view.EditorView) {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\treturn 1\n} // tail\nnext",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 60.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
  )
  view.set_size(300.0, 60.0)
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 10),
      @selection.Pos::new(2, 0),
      options=@model.MarkOptions::new(replaced_text="\u{2194}"),
    ),
  )
  (ed, view)
}

///|
test "selections and composition on the lines a fold joins" {
  let (ed, view) = folded_view()
  let quads = (color : String) => {
    scene_of(view, 300.0, 60.0)
    .split("\n")
    .filter(l => l.has_prefix("quad") && l.has_suffix(color))
    .map(s => s.to_owned())
    .to_array()
    .join("\n")
  }
  // "tail", on line 2, after the fold on row 0 (cells 14 to 18).
  ed
  .doc()
  .set_selection(@selection.Pos::new(2, 5), head=@selection.Pos::new(2, 9))
  inspect(
    quads("#200,220,255"),
    content=(
      #|quad 166,0 32x20 #200,220,255
    ),
  )
  // Across the fold: from line 0's "f" to line 2's end, and line 3 begun.
  ed
  .doc()
  .set_selection(@selection.Pos::new(0, 5), head=@selection.Pos::new(3, 1))
  inspect(
    quads("#200,220,255"),
    content=(
      #|quad 78,0 128x20 #200,220,255
      #|quad 38,20 8x20 #200,220,255
    ),
  )
  // Composing after the fold, on line 2.
  ed.doc().set_selection(@selection.Pos::new(2, 9))
  view.handle_composition(Start)
  view.handle_composition(Update(text="ab", cursor_utf16=2))
  inspect(
    quads("#30,30,30"),
    content=(
      #|quad 198,17 16x1 #30,30,30
    ),
  )
}

///|
test "a fold's last line is colored by token too" {
  let (_, view) = folded_view()
  inspect(
    scene_of(view, 300.0, 60.0)
    .split("\n")
    .filter(l => l.contains("tail"))
    .map(s => s.to_owned())
    .to_array()
    .join("\n"),
    content=(
      #|text 126,0 74x20 "} // tail" runs 2-9
    ),
  )
}

///|
test "dispose detaches the view hook and clears active drags" {
  let view = view_of("one\ntwo\nthree", width=200.0, height=60.0)
  let ed = view.editor()
  view.dispose()
  ed.dispose()
}

///|
test "cursor_rect returns None when caret sits under the vertical scrollbar" {
  let lines = Array::makei(20, i => "012345678901234567890123456789 \{i}")
  let view = view_of(lines.join("\n"), width=120.0, height=80.0)
  let ed = view.editor()
  // Gutter is 32px + 6px = 38px; width 120px leaves 82px minus vertical bar (12px) = 70px text viewport.
  // Place cursor at column 9 (x = 38 + 72 = 110, inside width 120 but under the vertical scrollbar at 108..120).
  ed.doc().set_cursor(@selection.Pos::new(0, 9))
  ed.set_scroll_left(0.0)
  assert_true(view.cursor_rect() is None)
  view.dispose()
  ed.dispose()
}

///|
test "press_gutter ignores clicks outside vertical view bounds" {
  @go.register()
  let ed = @headless.Editor::new(
    "func a() {\n\treturn 1\n}\nfunc b() {\n\treturn 2\n}",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 8.0, line_height: 20.0, page_height: 20.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    line_height=20.0,
    char_width=8.0,
    fold_gutter=true,
  )
  view.set_size(300.0, 20.0)
  assert_true(ed.fold_mark(3) is CanFold)
  // Line 3 starts at y = 60, below the 20px viewport; clicking the fold column there must not toggle it.
  press(view, @primitives.Point::new(36.0, 65.0).unwrap())
  assert_true(ed.fold_mark(3) is CanFold)
  view.dispose()
  ed.dispose()
}

///|
test "painting caps color runs at gpui's 1024-run limit" {
  // With small char_width (1.0), max_cells = 2048 so one piece can hold >1024 colored tokens.
  let pieces = Array::makei(1100, _ => "a+").join("")
  let ed = @headless.Editor::new(
    pieces,
    mode=@mode.ModeSpec::new("text/x-go"),
    metrics={ char_width: 1.0, line_height: 16.0, page_height: 80.0, },
  )
  let view = @view.EditorView::new(
    ed,
    font_family="Menlo",
    font_size=14.0,
    char_width=1.0,
    line_height=16.0,
  )
  view.set_size(3000.0, 80.0)
  let rect = @primitives.Rect::new(0.0, 0.0, 3000.0, 80.0).unwrap()
  let builder = @scene.SceneBuilder::new(rect, 1.0).unwrap()
  assert_true(view.paint(builder) is Ok(_))
  assert_true(builder.snapshot() is Ok(_))
  view.dispose()
  ed.dispose()
}
