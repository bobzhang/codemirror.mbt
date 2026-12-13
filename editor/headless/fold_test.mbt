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

///|
fn shown_lines(ed : @headless.Editor) -> String {
  let doc = ed.doc()
  let out = []
  for i = doc.first_line(); i <= doc.last_line(); i = i + 1 {
    guard doc.get_line_handle(i) is Some(h) && !@model.line_is_hidden(doc, h) else {
      continue
    }
    let row = ed
      .visual_layout(i)
      .map(p => {
        match p {
          Run(line~, from~, to~, ..) =>
            doc
            .get_line(line)
            .unwrap_or("")
            .unsafe_view(start=from, end=to)
            .to_owned()
          Widget(text~, ..) => text
        }
      })
      .join("")
    out.push(row)
  }
  out.join("/")
}

///|
test "toggling a fold with the mode's finder" {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\treturn 1\n}\n/* a\nb */\nx",
    mode=@mode.ModeSpec::new("text/x-go"),
  )
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  ed.exec_command("toggleFold")
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {↔}//* a/b *//x
    ),
  )
  inspect(ed.is_folded(@selection.Pos::new(0, 10)), content="true")
  ed.exec_command("toggleFold")
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {/	return 1/}//* a/b *//x
    ),
  )
  // A block comment (Go has them): the comment finder.
  ed.doc().set_selection(@selection.Pos::new(3, 1))
  ed.exec_command("fold")
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {/	return 1/}//*↔*//x
    ),
  )
  // The cursor entering a fold unfolds it.
  ed.doc().set_selection(@selection.Pos::new(3, 2))
  ignore(ed.press_key("Right"))
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {/	return 1/}//* a/b *//x
    ),
  )
}

///|
test "folding and unfolding everything" {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\tif x {\n\t\ty()\n\t}\n}\nfunc g() {\n\tz()\n}",
    mode=@mode.ModeSpec::new("text/x-go"),
  )
  ed.exec_command("foldAll")
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {↔}/func g() {↔}
    ),
  )
  ed.exec_command("unfoldAll")
  inspect(
    shown_lines(ed),
    content=(
      #|func f() {/	if x {/		y()/	}/}/func g() {/	z()/}
    ),
  )
}

///|
test "indentation folds" {
  let ed = @headless.Editor::new("def f():\n    a = 1\n    return a\nprint(1)")
  ed.fold_code(@selection.Pos::new(0, 0), finder=@folding.indent_finder)
  inspect(
    shown_lines(ed),
    content=(
      #|def f():↔/print(1)
    ),
  )
}

///|
test "a collapsed range of no length is placed once" {
  let ed = @headless.Editor::new("ab", metrics={
    char_width: 10.0,
    line_height: 20.0,
    page_height: 100.0,
  })
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 1),
      @selection.Pos::new(0, 1),
      options=@model.MarkOptions::new(replaced_text="*", clear_when_empty=false),
    ),
  )
  inspect(
    placed(ed, 0),
    content=(
      #|run 0:0-1 @0, widget * @1 x1, run 0:1-2 @2
    ),
  )
  inspect(ed.content_width(), content="40")
}

///|
test "a whole line replaced by an inclusive mark is still shown" {
  let ed = @headless.Editor::new("abc\ndef")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(0, 3),
      options=@model.MarkOptions::new(
        replaced_text="\u{2194}",
        inclusive_left=true,
        inclusive_right=true,
      ),
    ),
  )
  inspect(ed.doc().height(), content="32")
  inspect(
    placed(ed, 0),
    content=(
      #|run 0:0-0 @0, widget ↔ @0 x1, run 0:3-3 @1
    ),
  )
}

///|
test "character boxes on a line with a fold, and past a line's end" {
  let ed = @headless.Editor::new(
    "a(\tb)c",
    config=@mode.ModeConfig::new(tab_size=4),
    metrics={ char_width: 10.0, line_height: 20.0, page_height: 100.0, },
  )
  ignore(fold(ed, (0, 2), (0, 4), text="..."))
  let char_box = (ch : Int32) => {
    let b = @commands.CommandHost::char_box(ed, @selection.Pos::new(0, ch))
    "\{b.left}-\{b.right}"
  }
  // At the fold's start: its replacement; inside: nothing; after: "c".
  debug_inspect(
    [char_box(2), char_box(3), char_box(5)],
    content=(
      #|["20-50", "20-20", "60-70"]
    ),
  )
  // Past the line's end: its end.
  let b = @commands.CommandHost::cursor_box(ed, @selection.Pos::new(0, 40))
  inspect(
    b.left,
    content=(
      #|70
    ),
  )
}
