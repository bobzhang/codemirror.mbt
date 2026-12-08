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

///|
test "a commit ends the composition even when nothing was marked" {
  let ed = @headless.Editor::new("ab")
  ed.compose_start()
  ed.compose_commit("x")
  inspect(shown(ed), content="xab @0:1")
  inspect(ed.is_composing(), content="false")
  // A composition emptied before it commits.
  ed.compose_update("n")
  ed.compose_update("")
  inspect(ed.is_composing(), content="true")
  ed.compose_commit("y")
  inspect(shown(ed), content="xyab @0:2")
  inspect(ed.is_composing(), content="false")
}

///|
test "an electric character composed re-indents once" {
  @go.register()
  let ed = @headless.Editor::new(
    "func f() {\n\t\t",
    mode=@mode.ModeSpec::new("text/x-go"),
  )
  ed.doc().set_selection(@selection.Pos::new(1, 2))
  ed.compose_start()
  ed.compose_update("}")
  ed.compose_commit("}")
  inspect(
    shown(ed),
    content=(
      #|func f() {/} @1:1
    ),
  )
}

///|
test "moving away mid-composition keeps the composed text" {
  let ed = @headless.Editor::new("abcdef")
  ed.doc().set_selection(@selection.Pos::new(0, 6))
  ed.compose_start()
  ed.compose_update("ni")
  // A click elsewhere: the composed text stays where it is.
  ed.doc().set_selection(@selection.Pos::new(0, 3))
  inspect(shown(ed), content="abcdefni @0:3")
  // What is composed next goes in at the cursor; nothing else is deleted.
  ed.compose_update("x")
  inspect(shown(ed), content="abcxdefni @0:4 composing 0:3-0:4")
  ed.compose_cancel()
  inspect(shown(ed), content="abcdefni @0:3")
}

///|
test "composing is refused in a read-only editor, marked at the primary cursor" {
  let ed = @headless.Editor::new("hello")
  ed
  .doc()
  .set_selection(@selection.Pos::new(0, 0), head=@selection.Pos::new(0, 5))
  ed.options().read_only = true
  ed.compose_start()
  inspect(ed.is_composing(), content="false")
  inspect(ed.composing_range() is None, content="true")
  ed.options().read_only = false
  // Two cursors on one line, the second primary: its text is marked.
  ed
  .doc()
  .set_selections(
    [
      @selection.Range::new(
        @selection.Pos::new(0, 1),
        @selection.Pos::new(0, 1),
      ),
      @selection.Range::new(
        @selection.Pos::new(0, 3),
        @selection.Pos::new(0, 3),
      ),
    ],
    primary=1,
  )
  ed.compose_update("ni")
  inspect(
    shown(ed),
    content=(
      #|hnielnilo @0:7 composing 0:5-0:7
    ),
  )
}

///|
test "a composition over several lines is replaced and cancelled whole" {
  let ed = @headless.Editor::new("xy")
  ed.doc().set_selection(@selection.Pos::new(0, 1))
  ed.compose_update("a\nb")
  inspect(shown(ed), content="xa/by @1:1 composing 0:1-1:1")
  ed.compose_update("a\nbc")
  inspect(
    shown(ed),
    content=(
      #|xa/bcy @1:2 composing 0:1-1:2
    ),
  )
  ed.compose_commit("a\nbc")
  inspect(
    shown(ed),
    content=(
      #|xa/bcy @1:2
    ),
  )
  // Composed again, then cancelled: all of it goes.
  ed.compose_update("p\nq")
  ed.compose_cancel()
  inspect(
    shown(ed),
    content=(
      #|xa/bcy @1:2
    ),
  )
}

///|
test "a composition inside an outer operation keeps its baseline" {
  let ed = @headless.Editor::new("ab")
  ed.doc().set_selection(@selection.Pos::new(0, 2))
  ed.operation(() => ed.compose_update("ni"))
  ed.compose_commit("你好")
  inspect(shown(ed), content="ab你好 @0:4")
}

///|
test "a blocked composition update deletes nothing later" {
  let ed = @headless.Editor::new("hello")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(0, 5),
      options=@model.MarkOptions::new(read_only=true, inclusive_right=true),
    ),
  )
  ed.doc().set_selection(@selection.Pos::new(0, 5))
  ed.compose_update("1")
  inspect(shown(ed), content="hello @0:5")
  ed.compose_update("a")
  ed.compose_cancel()
  inspect(shown(ed), content="hello @0:5")
}

///|
test "a multi-line composition at several cursors undoes in one step" {
  let ed = @headless.Editor::new("a\nb")
  ed
  .doc()
  .set_selections([
    @selection.Range::new(@selection.Pos::new(0, 1), @selection.Pos::new(0, 1)),
    @selection.Range::new(@selection.Pos::new(1, 1), @selection.Pos::new(1, 1)),
  ])
  ed.compose_update("p\nq")
  ed.compose_update("p\nqr")
  inspect(
    shown(ed),
    content=(
      #|ap/qr/bp/qr @1:2 composing 0:1-1:2
    ),
  )
  // A commit of the same text changes nothing more.
  ed.compose_commit("p\nqr")
  inspect(
    shown(ed),
    content=(
      #|ap/qr/bp/qr @1:2
    ),
  )
  ignore(ed.press_key("Ctrl-Z"))
  inspect(shown(ed), content="a/b @0:1")
  // Line breaks as an input method may send them.
  ed.compose_update("x\r\ny")
  ed.compose_cancel()
  inspect(shown(ed), content="a/b @0:1")
}

///|
test "an outer operation's edits before a composition update" {
  let ed = @headless.Editor::new("ab")
  ed.operation(() => {
    ed.doc().set_selection(@selection.Pos::new(0, 2))
    ed.compose_update("ni")
  })
  ed.compose_commit("你好")
  inspect(shown(ed), content="ab你好 @0:4")
  // Composing, then moving and composing in one operation: the move ends
  // the old baseline first, so nothing before the new cursor is deleted.
  ed.doc().set_value("abcdef")
  ed.doc().set_selection(@selection.Pos::new(0, 6))
  ed.compose_update("ni")
  ed.operation(() => {
    ed.doc().set_selection(@selection.Pos::new(0, 3))
    ed.compose_update("x")
  })
  inspect(
    shown(ed),
    content=(
      #|abcxdefni @0:4 composing 0:3-0:4
    ),
  )
}

///|
test "a blocked update keeps the composition it had" {
  // Blocked where the text before the cursor already reads like it.
  let ed = @headless.Editor::new("hello")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(0, 5),
      options=@model.MarkOptions::new(read_only=true, inclusive_right=true),
    ),
  )
  ed.doc().set_selection(@selection.Pos::new(0, 5))
  ed.compose_update("o")
  ed.compose_cancel()
  inspect(shown(ed), content="hello @0:5")
  // A first update goes through; a second is blocked: the first stays the
  // composition.
  let ed = @headless.Editor::new("x")
  ed.doc().set_selection(@selection.Pos::new(0, 1))
  ed.compose_update("ab")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 1),
      @selection.Pos::new(0, 3),
      options=@model.MarkOptions::new(read_only=true, inclusive_right=true),
    ),
  )
  ed.compose_update("abc")
  inspect(
    shown(ed),
    content=(
      #|xab @0:3 composing 0:1-0:3
    ),
  )
}

///|
test "a multi-line composition replaces only what changed" {
  let ed = @headless.Editor::new("x")
  ed.doc().set_selection(@selection.Pos::new(0, 1))
  ed.compose_update("a\nb")
  // "a" made read-only: appending after it still works.
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 1),
      @selection.Pos::new(0, 2),
      options=@model.MarkOptions::new(read_only=true),
    ),
  )
  ed.compose_update("a\nbc")
  inspect(
    shown(ed),
    content=(
      #|xa/bc @1:2 composing 0:1-1:2
    ),
  )
}

///|
test "a canceled update whose listener moved the cursor starts afresh" {
  let ed = @headless.Editor::new("abXX")
  ed.doc().set_selection(@selection.Pos::new(0, 4))
  ed.compose_update("ab")
  let listener = ed
    .doc()
    .on("beforeChange", args => {
      if args[1] is BeforeChangeArg(change) {
        change.cancel()
        ed.doc().set_selection(@selection.Pos::new(0, 2))
      }
    })
  ed.compose_update("abc")
  ed.doc().off("beforeChange", listener)
  // The "ab" before the moved cursor is not taken for the composition.
  ed.compose_cancel()
  inspect(
    shown(ed),
    content=(
      #|abXXab @0:2
    ),
  )
}

///|
test "an empty first update keeps the selection marked" {
  let ed = @headless.Editor::new("one two")
  ed
  .doc()
  .set_selection(@selection.Pos::new(0, 4), head=@selection.Pos::new(0, 7))
  ed.compose_start()
  ed.compose_update("")
  inspect(
    shown(ed),
    content=(
      #|one two @0:7 composing 0:4-0:7
    ),
  )
}

///|
test "a listener that cancels the update and edits elsewhere" {
  let ed = @headless.Editor::new("abcXX")
  ed.doc().set_selection(@selection.Pos::new(0, 5))
  ed.compose_update("ab")
  let listener = ed
    .doc()
    .on("beforeChange", args => {
      if args[1] is BeforeChangeArg(change) &&
        change.origin() == Some("*compose") {
        change.cancel()
        ed.doc().replace_range("!", @selection.Pos::new(0, 0))
        ed.doc().set_selection(@selection.Pos::new(0, 4))
      }
    })
  ed.compose_update("abc")
  ed.doc().off("beforeChange", listener)
  // Nothing of the document is taken for the composition.
  ed.compose_cancel()
  inspect(
    shown(ed),
    content=(
      #|!abcXXab @0:4
    ),
  )
}

///|
test "a blocked first update keeps the selection marked" {
  let ed = @headless.Editor::new("one two")
  let listener = ed
    .doc()
    .on("beforeChange", args => {
      if args[1] is BeforeChangeArg(change) {
        change.cancel()
      }
    })
  ed
  .doc()
  .set_selection(@selection.Pos::new(0, 4), head=@selection.Pos::new(0, 7))
  ed.compose_start()
  ed.compose_update("k")
  ed.doc().off("beforeChange", listener)
  inspect(
    shown(ed),
    content=(
      #|one two @0:7 composing 0:4-0:7
    ),
  )
}

///|
test "a listener that starts a new composition ends the update" {
  let ed = @headless.Editor::new("abXX")
  ed.doc().set_selection(@selection.Pos::new(0, 4))
  ed.compose_update("ab")
  let listener = ed
    .doc()
    .on("beforeChange", args => {
      if args[1] is BeforeChangeArg(change) &&
        change.origin() == Some("*compose") {
        change.cancel()
        ed
        .doc()
        .set_selection(
          @selection.Pos::new(0, 0),
          head=@selection.Pos::new(0, 2),
        )
        ed.compose_start()
      }
    })
  ed.compose_update("abc")
  ed.doc().off("beforeChange", listener)
  ed.compose_cancel()
  // Nothing deleted, and no mark left behind.
  inspect(
    shown(ed),
    content=(
      #|abXXab @0:2
    ),
  )
  inspect(ed.doc().get_all_marks().length(), content="0")
}

///|
test "emoji sharing a first half are replaced whole" {
  let ed = @headless.Editor::new("")
  let seen = []
  let listener = ed
    .doc()
    .on("change", args => {
      if args[1] is Change(change) {
        seen.push("\{change.from().ch}")
      }
    })
  ed.compose_update("\u{1F600}")
  ed.compose_update("\u{1F601}")
  ed.doc().off("change", listener)
  inspect(
    shown(ed),
    content=(
      #|😁 @0:2 composing 0:0-0:2
    ),
  )
  // Both changes start at a character's boundary.
  debug_inspect(
    seen,
    content=(
      #|["0", "0"]
    ),
  )
}
