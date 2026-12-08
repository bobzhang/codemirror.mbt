// Folds in the headless layout: a visual line shows the text before a
// collapsed range, its replacement text, and the text after it.

///|
fn fold_editor() -> @headless.Editor {
  @headless.Editor::new(
    "func f() {\n\treturn 1\n}\nafter",
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 10.0, line_height: 20.0, page_height: 100.0, },
  )
}

///|
fn fold(
  ed : @headless.Editor,
  from : (Int32, Int32),
  to : (Int32, Int32),
  text~ : String = "\u{2194}",
) -> @model.TextMarker {
  ed
  .doc()
  .mark_text(
    @selection.Pos::new(from.0, from.1),
    @selection.Pos::new(to.0, to.1),
    options=@model.MarkOptions::new(replaced_text=text),
  )
}

///|
fn placed(ed : @headless.Editor, line : Int32) -> String {
  ed
  .visual_layout(line)
  .map(p => {
    match p {
      Run(line~, from~, to~, col~) => "run \{line}:\{from}-\{to} @\{col}"
      Widget(text~, col~, cells~, ..) => "widget \{text} @\{col} x\{cells}"
    }
  })
  .join(", ")
}

///|
test "a fold shows the text before it, its replacement, and the text after" {
  let ed = fold_editor()
  let f = fold(ed, (0, 10), (2, 0))
  inspect(
    placed(ed, 0),
    content=(
      #|run 0:0-10 @0, widget ↔ @10 x1, run 2:0-1 @11
    ),
  )
  // Every line of the fold is on the same visual line.
  inspect(placed(ed, 2), content=placed(ed, 0))
  inspect(ed.doc().height(), content="40")
  let box = (l : Int32, c : Int32) => {
    let b = @commands.CommandHost::cursor_box(ed, @selection.Pos::new(l, c))
    "\{b.left},\{b.top}"
  }
  // After the fold: past the replacement's cell. The line after: below.
  debug_inspect(
    [box(0, 10), box(2, 0), box(2, 1), box(3, 2)],
    content=(
      #|["100,0", "110,0", "120,0", "20,20"]
    ),
  )
  // The replacement's halves: the range's start and end; past the end.
  let hit = (x : Double) => {
    let p = @commands.CommandHost::hit_test(ed, x, 5.0)
    "\{p.line}:\{p.ch}"
  }
  debug_inspect(
    [hit(102.0), hit(108.0), hit(115.0), hit(500.0)],
    content=(
      #|["0:10", "2:0", "2:1", "2:1"]
    ),
  )
  // The widest line counts the replacement: 12 cells, one for the cursor.
  inspect(ed.content_width(), content="130")
  f.clear()
  inspect(
    placed(ed, 0),
    content=(
      #|run 0:0-10 @0
    ),
  )
}

///|
test "motion steps over a fold" {
  let ed = fold_editor()
  ignore(fold(ed, (0, 10), (2, 0)))
  ed.doc().set_selection(@selection.Pos::new(0, 10))
  ignore(ed.press_key("Right"))
  inspect(ed.doc().get_cursor().line, content="2")
  inspect(ed.doc().get_cursor().ch, content="0")
  ignore(ed.press_key("Left"))
  inspect(ed.doc().get_cursor().line, content="0")
  inspect(ed.doc().get_cursor().ch, content="10")
  // Down from the folded line goes to the line after the fold.
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  ignore(ed.press_key("Down"))
  inspect(ed.doc().get_cursor().line, content="3")
  inspect(ed.doc().get_cursor().ch, content="3")
  // End goes to the end of the visual line.
  ed.doc().set_selection(@selection.Pos::new(0, 0))
  ignore(ed.press_key("End"))
  inspect(ed.doc().get_cursor().line, content="2")
  inspect(ed.doc().get_cursor().ch, content="1")
}

///|
test "two folds on a line, and a fold without replacement text" {
  let ed = @headless.Editor::new("a(bc)d(ef)g", metrics={
    char_width: 10.0,
    line_height: 20.0,
    page_height: 100.0,
  })
  ignore(fold(ed, (0, 2), (0, 4), text="..."))
  ignore(fold(ed, (0, 7), (0, 9), text=""))
  inspect(
    placed(ed, 0),
    content=(
      #|run 0:0-2 @0, widget ... @2 x3, run 0:4-7 @5, widget  @8 x0, run 0:9-11 @8
    ),
  )
}
