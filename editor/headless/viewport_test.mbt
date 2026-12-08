// The headless editor's viewport: scrolling kept within the document, page
// motion scrolling with the cursor, and operations that show the cursor.

///|
fn lines(n : Int32) -> String {
  Array::makei(n, i => "line \{i}").join("\n")
}

///|
fn viewport_editor() -> @headless.Editor {
  // 50 lines of 20 pixels in a 300-pixel viewport: scrolls from 0 to 700.
  @headless.Editor::new(lines(50), metrics={
    char_width: 8.0,
    line_height: 20.0,
    page_height: 300.0,
  })
}

///|
test "scrolling stays within the document" {
  let ed = viewport_editor()
  inspect(ed.viewport_height(), content="300")
  ed.scroll_to(5000.0)
  inspect(ed.scroll_top(), content="700")
  ed.scroll_to(-3.0)
  inspect(ed.scroll_top(), content="0")
  ed.scroll_to(650.0)
  // A taller viewport scrolls less far.
  ed.set_viewport(width=1000.0, height=500.0)
  inspect(ed.scroll_top(), content="500")
  // Removing lines brings the scroll back within the document.
  ed
  .doc()
  .replace_range("", @selection.Pos::new(10, 0), to=@selection.Pos::new(49, 7))
  inspect(ed.scroll_top(), content="0")
}

///|
test "selecting shows the cursor, unless asked not to scroll" {
  let ed = viewport_editor()
  ed.doc().set_selection(@selection.Pos::new(40, 0))
  // Line 40 spans 800 to 820: its bottom at the viewport's.
  inspect(ed.scroll_top(), content="520")
  ed.doc().set_selection(@selection.Pos::new(0, 0), scroll=false)
  inspect(ed.scroll_top(), content="520")
  ed.doc().set_selection(@selection.Pos::new(2, 0))
  inspect(ed.scroll_top(), content="40")
  // Typing shows the cursor too.
  ed.scroll_to(600.0)
  ignore(ed.type_char("x"))
  inspect(ed.scroll_top(), content="40")
}

///|
test "page motion scrolls by the distance the cursor moved" {
  let ed = viewport_editor()
  ignore(ed.press_key("PageDown"))
  // From line 0's bottom (20) down a page less half a line (290): line 15,
  // 300 pixels down, and the viewport follows by as much.
  inspect(ed.doc().get_cursor().line, content="15")
  inspect(ed.scroll_top(), content="300")
  ignore(ed.press_key("PageUp"))
  inspect(ed.doc().get_cursor().line, content="0")
  inspect(ed.scroll_top(), content="0")
}

///|
test "undo shows the changed lines, a new value scrolls to the top" {
  let ed = viewport_editor()
  ed.doc().set_selection(@selection.Pos::new(45, 0))
  ignore(ed.type_char("x"))
  inspect(ed.scroll_top(), content="620")
  ed.doc().set_selection(@selection.Pos::new(0, 0))
  inspect(ed.scroll_top(), content="0")
  // The undone change (line 45, 900 to 920) is shown at the bottom.
  ignore(ed.press_key("Ctrl-Z"))
  inspect(ed.scroll_top(), content="620")
  ed.doc().set_value("short\ntext")
  inspect(ed.scroll_top(), content="0")
}

///|
test "the document keeps the scroll offset" {
  let ed = viewport_editor()
  ed.scroll_to(130.0)
  inspect(ed.doc().scroll_top(), content="130")
  inspect(ed.doc().copy(copy_history=true).scroll_top(), content="130")
}

///|
test "showing a line taller than the viewport is stable" {
  let ed = viewport_editor()
  ed.set_viewport(width=1000.0, height=10.0)
  ed.doc().set_selection(@selection.Pos::new(5, 0))
  inspect(ed.scroll_top(), content="100")
  ed.doc().set_selection(@selection.Pos::new(5, 1))
  inspect(ed.scroll_top(), content="100")
  // Near the top: snapped to it.
  ed.set_viewport(width=1000.0, height=300.0)
  ed.scroll_to(200.0)
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  inspect(ed.scroll_top(), content="0")
}

///|
test "columns over the layout's cells" {
  let ed = @headless.Editor::new(
    "a\tb\n😀x\ne\u{301}y",
    config=@mode.ModeConfig::new(tab_size=4),
  )
  let col = (line : Int32, ch : Int32) => {
    ed.column_at(@selection.Pos::new(line, ch))
  }
  debug_inspect(
    [col(0, 1), col(0, 2), col(0, 3), col(0, 5)],
    content="[1, 4, 5, 7]",
  )
  debug_inspect(
    [col(1, 2), col(1, 3), col(2, 2), col(2, 3)],
    content=(
      #|[2, 3, 1, 2]
    ),
  )
  // The emoji takes two cells. Within the tab or a wide character: after
  // it. Never inside the pair or before the accent.
  let ch = (line : Int32, c : Int32) => ed.ch_at_column(line, c)
  debug_inspect(
    [ch(0, 1), ch(0, 2), ch(0, 4), ch(0, 9)],
    content="[1, 2, 2, 3]",
  )
  debug_inspect(
    [ch(1, 0), ch(1, 1), ch(1, 2), ch(2, 1)],
    content=(
      #|[0, 2, 2, 2]
    ),
  )
}

///|
test "wide characters take two cells" {
  let ed = @headless.Editor::new("a你好b\nｘ한y", metrics={
    char_width: 10.0,
    line_height: 20.0,
    page_height: 100.0,
  })
  let col = (line : Int32, ch : Int32) => {
    ed.column_at(@selection.Pos::new(line, ch))
  }
  debug_inspect(
    [col(0, 1), col(0, 2), col(0, 3), col(0, 4)],
    content=(
      #|[1, 3, 5, 6]
    ),
  )
  debug_inspect(
    [col(1, 1), col(1, 2), col(1, 3)],
    content=(
      #|[2, 4, 5]
    ),
  )
  // Hits inside a wide character go to its nearer side.
  let hit = (x : Double) => @commands.CommandHost::hit_test(ed, x, 5.0).ch
  debug_inspect(
    [hit(14.0), hit(16.0), hit(24.0), hit(26.0), hit(52.0)],
    content=(
      #|[1, 1, 2, 2, 3]
    ),
  )
  // Cursor motion steps over the whole character.
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  ignore(ed.press_key("Down"))
  debug_inspect(
    ed.doc().get_cursor().ch,
    content=(
      #|3
    ),
  )
}

///|
test "scroll requests in one operation apply in order" {
  let ed = viewport_editor()
  // Showing line 40, then a new value: the top wins.
  ed.operation(() => {
    ed.doc().set_selection(@selection.Pos::new(40, 0))
    ed.doc().set_value(lines(50))
  })
  inspect(ed.scroll_top(), content="0")
  // A new value, then a page down: the page's scroll follows the top.
  ed.scroll_to(200.0)
  ed.operation(() => {
    ed.doc().set_value(lines(50))
    ignore(ed.press_key("PageDown"))
  })
  inspect(ed.doc().get_cursor().line, content="15")
  inspect(ed.scroll_top(), content="300")
}

///|
test "a cursor after a fold shows the line the fold is on" {
  let ed = viewport_editor()
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(20, 5),
      @selection.Pos::new(25, 3),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  // Line 20 (holding the fold) spans 400 to 420.
  ed.doc().set_selection(@selection.Pos::new(25, 3))
  inspect(ed.scroll_top(), content="120")
}

///|
test "scroll calls in an operation queue with its other requests" {
  let ed = viewport_editor()
  ed.operation(() => {
    ed.doc().set_selection(@selection.Pos::new(40, 0))
    ed.scroll_to(0.0)
  })
  inspect(ed.scroll_top(), content="0")
  ed.operation(() => {
    ed.doc().set_value(lines(50))
    ed.scroll_into_view(@selection.Pos::new(40, 0), @selection.Pos::new(40, 0))
  })
  inspect(ed.scroll_top(), content="520")
}

///|
test "horizontal scrolling: widest line, showing positions, the top left" {
  // Cells of 8 and a 100-wide text area.
  let ed = @headless.Editor::new("short\n" + "x".repeat(50) + "\nend", metrics={
    char_width: 8.0,
    line_height: 20.0,
    page_height: 60.0,
  })
  ed.set_viewport(width=100.0, height=60.0)
  // The widest line, with a cell for the cursor: 51 * 8.
  inspect(ed.content_width(), content="408")
  ed.set_scroll_left(1000.0)
  inspect(ed.scroll_left(), content="308")
  // Showing a position left of the view: to 10 before it (0 when within 10
  // of the start).
  ed.doc().set_selection(@selection.Pos::new(1, 20))
  inspect(ed.scroll_left(), content="150")
  ed.doc().set_selection(@selection.Pos::new(1, 1))
  inspect(ed.scroll_left(), content="0")
  // Right of the view: to show it with 10 to spare.
  ed.doc().set_selection(@selection.Pos::new(1, 30))
  inspect(
    ed.scroll_left(),
    content=(
      #|150
    ),
  )
  // In an operation, a horizontal scroll queues with the rest.
  ed.operation(() => {
    ed.doc().set_selection(@selection.Pos::new(1, 50))
    ed.set_scroll_left(0.0)
  })
  inspect(ed.scroll_left(), content="0")
  // A new value: the top left.
  ed.set_scroll_left(200.0)
  ed.doc().set_value("x".repeat(80))
  inspect(ed.scroll_left(), content="0")
}

///|
test "the widest line follows edits, folds and the tab size" {
  let ed = @headless.Editor::new(
    "short\n" + "x".repeat(20) + "\n" + "y".repeat(10) + "\n\t\ta",
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 1.0, line_height: 20.0, page_height: 60.0, },
  )
  // Widths count the cursor's cell.
  inspect(ed.content_width(), content="21")
  // A line made wider wins.
  ed.doc().replace_range("z".repeat(30), @selection.Pos::new(0, 5))
  inspect(ed.content_width(), content="36")
  // The widest line shortened: found again.
  ed
  .doc()
  .replace_range("", @selection.Pos::new(0, 0), to=@selection.Pos::new(0, 35))
  inspect(ed.content_width(), content="21")
  // Folded away, the widest line no longer counts; unfolded, it does.
  let fold = ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(2, 0),
      options=@model.MarkOptions::new(collapsed=true),
    )
  inspect(
    ed.content_width(),
    content=(
      #|11
    ),
  )
  fold.clear()
  inspect(ed.content_width(), content="21")
  // Another tab size measures again: "\t\ta" at 16 is 33 cells.
  ed
  .session()
  .set_mode(
    @mode.ModeSpec::new("null"),
    config=@mode.ModeConfig::new(tab_size=16),
  )
  inspect(ed.content_width(), content="34")
}

///|
test "the widest line through folds that join and part lines" {
  let ed = @headless.Editor::new(
    "x".repeat(20) + "\n" + "a".repeat(15) + "\n" + "b".repeat(15),
    metrics={ char_width: 1.0, line_height: 20.0, page_height: 60.0, },
  )
  inspect(ed.content_width(), content="21")
  // Lines 1 and 2 folded into one: 14 + 14 shown.
  let fold = ed
    .doc()
    .mark_text(
      @selection.Pos::new(1, 14),
      @selection.Pos::new(2, 1),
      options=@model.MarkOptions::new(collapsed=true),
    )
  inspect(
    ed.content_width(),
    content=(
      #|29
    ),
  )
  // Unfolded: back.
  fold.clear()
  inspect(ed.content_width(), content="21")
}

///|
test "a folded line is measured in cells, and again for another tab size" {
  let ed = @headless.Editor::new(
    "\t\ta\nb\n" + "x".repeat(20),
    config=@mode.ModeConfig::new(tab_size=16),
    metrics={ char_width: 1.0, line_height: 20.0, page_height: 60.0, },
  )
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 3),
      @selection.Pos::new(1, 0),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  // "\t\ta" then "b": 32 + 2 cells, and one for the cursor.
  inspect(
    ed.content_width(),
    content=(
      #|35
    ),
  )
  // Tab size 4, an edit, and back to 16 without a measure between.
  ed
  .session()
  .set_mode(
    @mode.ModeSpec::new("null"),
    config=@mode.ModeConfig::new(tab_size=4),
  )
  ed.doc().replace_range("\t", @selection.Pos::new(2, 0))
  ed
  .session()
  .set_mode(
    @mode.ModeSpec::new("null"),
    config=@mode.ModeConfig::new(tab_size=16),
  )
  inspect(
    ed.content_width(),
    content=(
      #|37
    ),
  )
}

///|
test "a before-scroll hook that runs an operation" {
  let ed = viewport_editor()
  let mut runs = 0
  ed.on_before_scroll(() => {
    runs += 1
    // An operation of its own: not run again from inside, and the scroll
    // asked before it still applies.
    ed.operation(() => ())
  })
  ed.doc().set_selection(@selection.Pos::new(40, 0))
  inspect(ed.scroll_top(), content="520")
  inspect(
    runs,
    content=(
      #|1
    ),
  )
}
