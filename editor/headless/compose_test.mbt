// Input-method composition, as upstream's TextareaInput.

///|
fn shown(ed : @headless.Editor) -> String {
  let doc = ed.doc()
  let cur = doc.get_cursor()
  let range = match ed.composing_range() {
    Some((from, to)) => " composing \{from.line}:\{from.ch}-\{to.line}:\{to.ch}"
    None => ""
  }
  "\{doc.get_value(line_sep="/")} @\{cur.line}:\{cur.ch}\{range}"
}

///|
test "composing inserts, replaces and commits the composed text" {
  let ed = @headless.Editor::new("ab cd")
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  ed.compose_start()
  ed.compose_update("n")
  inspect(shown(ed), content="ab ncd @0:4 composing 0:3-0:4")
  ed.compose_update("ni")
  ed.compose_update("你")
  inspect(shown(ed), content="ab 你cd @0:4 composing 0:3-0:4")
  ed.compose_update("你好")
  inspect(shown(ed), content="ab 你好cd @0:5 composing 0:3-0:5")
  ed.compose_commit("你好")
  inspect(shown(ed), content="ab 你好cd @0:5")
  // One undo removes the whole composition.
  ignore(ed.press_key("Ctrl-Z"))
  inspect(shown(ed), content="ab cd @0:3")
}

///|
test "a composition replaces the selection; cancelling removes it" {
  let ed = @headless.Editor::new("one two")
  ed
  .doc()
  .set_selection(@selection.Pos::new(0, 4), head=@selection.Pos::new(0, 7))
  ed.compose_start()
  ed.compose_update("k")
  inspect(shown(ed), content="one k @0:5 composing 0:4-0:5")
  ed.compose_update("ka")
  ed.compose_cancel()
  inspect(shown(ed), content="one  @0:4")
  // A commit with no composition started inserts the text.
  ed.compose_commit("x")
  inspect(shown(ed), content="one x @0:5")
}

///|
test "composing at several cursors, and in a read-only editor" {
  let ed = @headless.Editor::new("a\nb")
  ed
  .doc()
  .set_selections([
    @selection.Range::new(@selection.Pos::new(0, 1), @selection.Pos::new(0, 1)),
    @selection.Range::new(@selection.Pos::new(1, 1), @selection.Pos::new(1, 1)),
  ])
  ed.compose_update("x")
  ed.compose_update("xy")
  ed.compose_commit("z")
  inspect(shown(ed), content="az/bz @0:2")
  ed.options().read_only = true
  ed.compose_update("q")
  ed.compose_commit("q")
  inspect(shown(ed), content="az/bz @0:2")
}
