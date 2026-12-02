// A headless editor driven by key names and typed text.

///|
fn state(ed : @headless.Editor) -> String {
  let doc = ed.doc()
  let sels = doc
    .list_selections()
    .map(r => "\{r.anchor.line}:\{r.anchor.ch}-\{r.head.line}:\{r.head.ch}")
  "\{doc.get_value(line_sep="/")} [\{sels.join(" ")}]"
}

///|
fn press(ed : @headless.Editor, key : String, shift~ : Bool = false) -> Unit {
  ignore(ed.press_key(key, shift~))
}

///|
fn type_text(ed : @headless.Editor, text : String) -> Unit {
  for c in text {
    ignore(ed.type_char(c.to_string()))
  }
}

///|
test "typing, motion and selection by key" {
  let ed = @headless.Editor::new("one two\nthree")
  type_text(ed, "> ")
  inspect(
    state(ed),
    content=(
      #|> one two/three [0:2-0:2]
    ),
  )
  press(ed, "End")
  press(ed, "Left", shift=true)
  press(ed, "Left", shift=true)
  inspect(
    state(ed),
    content=(
      #|> one two/three [0:9-0:7]
    ),
  )
  press(ed, "Ctrl-Left")
  inspect(
    state(ed),
    content=(
      #|> one two/three [0:7-0:7]
    ),
  )
  press(ed, "Down")
  inspect(
    state(ed),
    content=(
      #|> one two/three [1:5-1:5]
    ),
  )
  press(ed, "Ctrl-End")
  press(ed, "Enter")
  type_text(ed, "four")
  inspect(
    state(ed),
    content=(
      #|> one two/three/four [2:4-2:4]
    ),
  )
}

///|
test "vertical motion keeps the goal column" {
  let ed = @headless.Editor::new("abcdef\nab\nabcdef")
  ed.doc().set_cursor(@selection.Pos::new(0, 5))
  press(ed, "Down")
  inspect(
    state(ed),
    content=(
      #|abcdef/ab/abcdef [1:2-1:2]
    ),
  )
  press(ed, "Down")
  inspect(
    state(ed),
    content=(
      #|abcdef/ab/abcdef [2:5-2:5]
    ),
  )
}

///|
test "one key's edits are one undo step, typing merges" {
  let ed = @headless.Editor::new("a\nb")
  ed
  .doc()
  .set_selections([
    @selection.Range::new(@selection.Pos::new(0, 1), @selection.Pos::new(0, 1)),
    @selection.Range::new(@selection.Pos::new(1, 1), @selection.Pos::new(1, 1)),
  ])
  ed.insert_text("xy")
  inspect(
    state(ed),
    content=(
      #|axy/bxy [0:3-0:3 1:3-1:3]
    ),
  )
  ed.doc().undo()
  inspect(
    state(ed),
    content=(
      #|a/b [0:1-0:1 1:1-1:1]
    ),
  )
  press(ed, "Backspace")
  inspect(
    state(ed),
    content=(
      #|/ [0:0-0:0 1:0-1:0]
    ),
  )
  ed.doc().undo()
  inspect(
    state(ed),
    content=(
      #|a/b [0:1-0:1 1:1-1:1]
    ),
  )
}

///|
test "overwrite, multi-key sequences and read-only" {
  let ed = @headless.Editor::new("abcd")
  press(ed, "Insert")
  type_text(ed, "XY")
  inspect(
    state(ed),
    content=(
      #|XYcd [0:2-0:2]
    ),
  )
  press(ed, "Insert")
  let map = @commands.normalize_key_map(
    @commands.KeyMap::new({ "Ctrl-K Ctrl-E": @commands.Cmd("goLineEnd") }),
  )
  ed.add_key_map(map)
  inspect(
    ed.press_key("Ctrl-K").consumed(),
    content=(
      #|true
    ),
  )
  debug_inspect(
    ed.pending_keys(),
    content=(
      #|Some("Ctrl-K")
    ),
  )
  press(ed, "Ctrl-E")
  inspect(
    state(ed),
    content=(
      #|XYcd [0:4-0:4]
    ),
  )
  // The sequence stays pending until the host pauses.
  ed.pause()
  debug_inspect(
    ed.pending_keys(),
    content=(
      #|None
    ),
  )
  ed.options().read_only = true
  press(ed, "Backspace")
  type_text(ed, "!")
  inspect(
    state(ed),
    content=(
      #|XYcd [0:4-0:4]
    ),
  )
  ed.dispose()
}

///|
test "commands defined for headless editors, and Enter indenting" {
  @headless.define_command("insertStar", ed => {
    @commands.CommandHost::doc(ed).replace_selection("*")
  })
  let ed = @headless.Editor::new("x")
  ed.add_key_map(
    @commands.KeyMap::new({ "Alt-S": @commands.Cmd("insertStar") }),
  )
  press(ed, "End")
  press(ed, "Alt-S")
  inspect(
    state(ed),
    content=(
      #|x* [0:2-0:2]
    ),
  )
  ed.exec_command("selectAll")
  press(ed, "Tab")
  inspect(
    state(ed),
    content=(
      #|  x* [0:0-0:4]
    ),
  )
}

///|
test "a document with no place to edit refuses input and commands" {
  let ed = @headless.Editor::new("abc")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(0, 3),
      options=@model.MarkOptions::new(
        is_atomic=true,
        inclusive_left=true,
        inclusive_right=true,
      ),
    ),
  )
  inspect(
    ed.is_read_only(),
    content=(
      #|true
    ),
  )
  ed.insert_text("x")
  press(ed, "Delete")
  inspect(
    state(ed),
    content=(
      #|abc [0:0-0:0]
    ),
  )
}

///|
test "a new atomic mark moves the cursor out of it" {
  let ed = @headless.Editor::new("abcdef")
  ed.doc().set_cursor(@selection.Pos::new(0, 3))
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 1),
      @selection.Pos::new(0, 5),
      options=@model.MarkOptions::new(is_atomic=true),
    ),
  )
  inspect(
    state(ed),
    content=(
      #|abcdef [0:5-0:5]
    ),
  )
}

///|
test "a binding's edits are one undo step, with events at its end" {
  let ed = @headless.Editor::new("ab")
  let seen = []
  ignore(ed.doc().on("change", _ => seen.push(ed.doc().get_value())))
  ed.add_key_map(
    @commands.KeyMap::new({
      "Alt-D": @commands.Fn(e => {
        let doc = @commands.CommandHost::doc(e)
        doc.replace_range("1", @selection.Pos::new(0, 0))
        doc.replace_range("2", @selection.Pos::new(0, 3))
      }),
    }),
  )
  press(ed, "Alt-D")
  // The events arrive when the key's operation ends.
  debug_inspect(
    seen,
    content=(
      #|["1ab2", "1ab2"]
    ),
  )
  ed.doc().undo()
  inspect(
    state(ed),
    content=(
      #|ab [0:0-0:0]
    ),
  )
}

///|
test "a disabled character binding leaves the character to input" {
  let ed = @headless.Editor::new("")
  ed.add_key_map(@commands.KeyMap::new({ "'a'": @commands.Disabled }))
  inspect(
    ed.type_char("a"),
    content=(
      #|false
    ),
  )
  inspect(
    state(ed),
    content=(
      #|a [0:1-0:1]
    ),
  )
}

///|
test "a zero tab size counts as 8 for the commands" {
  let ed = @headless.Editor::new("", config=@mode.ModeConfig::new(tab_size=0))
  ed.exec_command("insertSoftTab")
  inspect(
    state(ed).length(),
    content=(
      #|18
    ),
  )
}

///|
test "line heights and out-of-document hits follow the layout" {
  let ed = @headless.Editor::new("a\nb\nc")
  inspect(
    ed.doc().height(),
    content=(
      #|48
    ),
  )
  ed.insert_text("x\ny")
  inspect(
    ed.doc().height(),
    content=(
      #|64
    ),
  )
  let past = @commands.CommandHost::hit_test(ed, 0.0, 1000.0)
  let above = @commands.CommandHost::hit_test(ed, 0.0, -5.0)
  debug_inspect(
    (past.line, past.ch, past.outside, above.line, above.outside),
    content=(
      #|(3, 1, 1, 0, -1)
    ),
  )
  // Moving down from the last line hits the side.
  ed.doc().set_cursor(@selection.Pos::new(3, 0))
  let down = @commands.find_pos_v_by(
    ed,
    @selection.Pos::new(3, 0),
    1,
    "line",
    None,
  )
  debug_inspect(
    (down.line, down.ch, down.hit_side),
    content=(
      #|(3, 1, true)
    ),
  )
}

///|
test "switching key maps attaches and detaches them" {
  let log = []
  let a : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  a.set_attach((_, prev) => log.push("attach a, prev \{prev is Some(_)}"))
  a.set_detach((_, next) => log.push("detach a, next \{next is Some(_)}"))
  @headless.define_key_map("test-a", a)
  let ed = @headless.Editor::new("")
  ed.set_key_map("test-a")
  ed.set_key_map("default")
  debug_inspect(
    log,
    content=(
      #|["attach a, prev true", "detach a, next true"]
    ),
  )
}

///|
test "nested editors share one batch of document events" {
  let a = @headless.Editor::new("a")
  let b = @headless.Editor::new("b")
  let seen = []
  ignore(a.doc().on("change", _ => seen.push("a:" + a.doc().get_value())))
  ignore(b.doc().on("change", _ => seen.push("b:" + b.doc().get_value())))
  a.operation(() => {
    a.doc().replace_range("1", @selection.Pos::new(0, 0))
    b.insert_text("2")
    a.doc().replace_range("3", @selection.Pos::new(0, 2))
  })
  // All three arrive when the outer operation ends, in order.
  debug_inspect(
    seen,
    content=(
      #|["a:1a3", "b:2b", "a:1a3"]
    ),
  )
}

///|
test "folded lines take no room in the layout" {
  let ed = @headless.Editor::new("l0\nl1\nl2\nl3")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 1),
      @selection.Pos::new(2, 1),
      options=@model.MarkOptions::new(collapsed=true),
    ),
  )
  // The second row shows line 3.
  let hit = @commands.CommandHost::hit_test(ed, 0.0, 20.0)
  debug_inspect(
    (hit.line, ed.doc().height()),
    content=(
      #|(3, 32)
    ),
  )
}

///|
test "a failing binding stops the key; Pass hands it on" {
  let ed = @headless.Editor::new("ab")
  ed.doc().set_cursor(@selection.Pos::new(0, 2))
  ed.add_key_map(
    @commands.KeyMap::new({
      "Backspace": @commands.Fn(_ => fail("broken")),
      "Delete": @commands.Fn(_ => raise @commands.Pass),
    }),
  )
  inspect(
    ed.press_key("Backspace").consumed(),
    content=(
      #|true
    ),
  )
  inspect(
    state(ed),
    content=(
      #|ab [0:2-0:2]
    ),
  )
  inspect(
    ed.take_error() is Some(_),
    content=(
      #|true
    ),
  )
  ed.doc().set_cursor(@selection.Pos::new(0, 0))
  press(ed, "Delete")
  inspect(
    state(ed),
    content=(
      #|b [0:0-0:0]
    ),
  )
  inspect(
    ed.take_error() is None,
    content=(
      #|true
    ),
  )
}

///|
test "a negative tab size counts as 8" {
  let ed = @headless.Editor::new("", config=@mode.ModeConfig::new(tab_size=-1))
  ed.exec_command("insertSoftTab")
  inspect(
    ed.doc().get_value().length(),
    content=(
      #|8
    ),
  )
}

///|
test "the attached key map is the one detached, also on dispose" {
  let log = []
  let first : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  first.set_attach((_, _) => log.push("attach first"))
  first.set_detach((_, _) => log.push("detach first"))
  @headless.define_key_map("test-first", first)
  let ed = @headless.Editor::new("")
  ed.set_key_map("test-first")
  // Replacing the named map does not change which one is attached.
  let second : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  second.set_detach((_, _) => log.push("detach second"))
  @headless.define_key_map("test-first", second)
  ed.dispose()
  debug_inspect(
    log,
    content=(
      #|["attach first", "detach first"]
    ),
  )
}

///|
test "markers hidden and shown by edits are reported; undo depth is 200" {
  let ed = @headless.Editor::new("ab\ncd")
  let m = ed
    .doc()
    .mark_text(@selection.Pos::new(1, 0), @selection.Pos::new(1, 1))
  let log = []
  ignore(m.on("hide", _ => log.push("hide")))
  ignore(m.on("unhide", _ => log.push("unhide")))
  ed.operation(() => {
    ed
    .doc()
    .replace_range("", @selection.Pos::new(0, 2), to=@selection.Pos::new(1, 2))
  })
  ed.operation(() => ed.doc().undo())
  debug_inspect(
    log,
    content=(
      #|["hide", "unhide"]
    ),
  )
  inspect(
    ed.doc().history().undo_depth(),
    content=(
      #|200
    ),
  )
}

///|
test "a key-sequence prefix alone stays pending through a pause" {
  let ed = @headless.Editor::new("")
  ed.add_key_map(
    @commands.normalize_key_map(
      @commands.KeyMap::new({ "Ctrl-K Ctrl-E": @commands.Cmd("goLineEnd") }),
    ),
  )
  press(ed, "Ctrl-K")
  ed.pause()
  debug_inspect(
    ed.pending_keys(),
    content=(
      #|Some("Ctrl-K")
    ),
  )
}

///|
test "undoing a deleted fold restores it without failing" {
  let ed = @headless.Editor::new("a\nb\nc\nd")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(1, 0),
      @selection.Pos::new(2, 1),
      options=@model.MarkOptions::new(collapsed=true, inclusive_left=true),
    ),
  )
  let before = ed.doc().height()
  ed.operation(() => {
    ed
    .doc()
    .replace_range("", @selection.Pos::new(1, 0), to=@selection.Pos::new(3, 0))
  })
  ed.operation(() => ed.doc().undo())
  debug_inspect(
    (before, ed.doc().height(), ed.doc().get_value()),
    content=(
      #|(48, 48, "a\nb\nc\nd")
    ),
  )
}

///|
test "a read-only editor's multi-cursor openLine leaves the document" {
  let ed = @headless.Editor::new("ab\ncd")
  ed
  .doc()
  .set_selections([
    @selection.Range::new(@selection.Pos::new(0, 1), @selection.Pos::new(0, 1)),
    @selection.Range::new(@selection.Pos::new(1, 1), @selection.Pos::new(1, 1)),
  ])
  ed.options().read_only = true
  ed.exec_command("openLine")
  inspect(
    state(ed),
    content=(
      #|ab/cd [0:1-0:1 1:1-1:1]
    ),
  )
}

///|
test "clearing a whole-line fold restores the line's height" {
  let ed = @headless.Editor::new("a\nb\nc")
  let m = ed
    .doc()
    .mark_text(
      @selection.Pos::new(1, 0),
      @selection.Pos::new(2, 0),
      options=@model.MarkOptions::new(
        collapsed=true,
        inclusive_left=true,
        inclusive_right=true,
      ),
    )
  let folded = ed.doc().height()
  ed.operation(() => m.clear())
  debug_inspect(
    (folded, ed.doc().height()),
    content=(
      #|(32, 48)
    ),
  )
}

///|
test "a nested editor's edits are one history event until the group ends" {
  let a = @headless.Editor::new("a")
  let b = @headless.Editor::new("b")
  a.operation(() => {
    b.doc().replace_range("1", @selection.Pos::new(0, 0))
    b.doc().replace_range("2", @selection.Pos::new(0, 2))
  })
  b.operation(() => b.doc().undo())
  inspect(
    b.doc().get_value(),
    content=(
      #|b
    ),
  )
}

///|
test "a hide caused by a change handler is reported in the same operation" {
  let ed = @headless.Editor::new("ab\ncd\nef")
  let m = ed
    .doc()
    .mark_text(@selection.Pos::new(2, 0), @selection.Pos::new(2, 1))
  let log = []
  ignore(m.on("hide", _ => log.push("hide")))
  let removed : Ref[Bool] = { val: false, }
  ignore(
    ed
    .doc()
    .on("change", _ => {
      if !removed.val {
        removed.val = true
        ed
        .doc()
        .replace_range(
          "",
          @selection.Pos::new(1, 2),
          to=@selection.Pos::new(2, 2),
        )
      }
    }),
  )
  ed.insert_text("x")
  debug_inspect(
    log,
    content=(
      #|["hide"]
    ),
  )
}

///|
test "setting the same key map again runs no hooks; hits carry x_rel" {
  let log = []
  let map : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  map.set_attach((_, _) => log.push("attach"))
  map.set_detach((_, _) => log.push("detach"))
  @headless.define_key_map("test-same", map)
  let ed = @headless.Editor::new("abc")
  ed.set_key_map("test-same")
  ed.set_key_map("test-same")
  debug_inspect(
    log,
    content=(
      #|["attach"]
    ),
  )
  let left = @commands.CommandHost::hit_test(ed, 6.0, 1.0)
  let right = @commands.CommandHost::hit_test(ed, 9.0, 1.0)
  // Exactly on a boundary: the side before it (forwards only at column 0).
  let on = @commands.CommandHost::hit_test(ed, 8.0, 1.0)
  let start = @commands.CommandHost::hit_test(ed, 0.0, 1.0)
  debug_inspect(
    ((on.ch, on.sticky), (start.ch, start.sticky)),
    content=(
      #|((1, Some(Before)), (0, Some(After)))
    ),
  )
  debug_inspect(
    ((left.ch, left.x_rel), (right.ch, right.x_rel)),
    content=(
      #|((1, -2), (1, 1))
    ),
  )
}

///|
test "a nonpositive tab size is 8 for the mode too" {
  let ed = @headless.Editor::new(
    "func f() {\n\tif x {",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=-1, indent_unit=8),
  )
  ed.exec_command("goDocEnd")
  press(ed, "Enter")
  inspect(
    ed.doc().get_line(2).unwrap().length(),
    content=(
      #|16
    ),
  )
}

///|
test "a marker listener's edit is an operation with its own events" {
  let ed = @headless.Editor::new("ab\ncd")
  let m = ed
    .doc()
    .mark_text(@selection.Pos::new(1, 0), @selection.Pos::new(1, 1))
  let seen = []
  ignore(ed.doc().on("change", _ => seen.push(ed.doc().get_value())))
  ignore(
    m.on("hide", _ => ed.doc().replace_range("!", @selection.Pos::new(0, 0))),
  )
  ed.operation(() => {
    ed
    .doc()
    .replace_range("", @selection.Pos::new(0, 2), to=@selection.Pos::new(1, 2))
  })
  debug_inspect(
    seen,
    content=(
      #|["ab", "!ab"]
    ),
  )
}

///|
test "a fold's first line hides when an edit to its end covers it" {
  let ed = @headless.Editor::new("a\nbx\nc")
  ignore(
    ed
    .doc()
    .mark_text(
      @selection.Pos::new(0, 0),
      @selection.Pos::new(1, 1),
      options=@model.MarkOptions::new(
        collapsed=true,
        inclusive_left=true,
        inclusive_right=true,
      ),
    ),
  )
  let before = ed.doc().height()
  ed.operation(() => {
    ed
    .doc()
    .replace_range("", @selection.Pos::new(1, 1), to=@selection.Pos::new(1, 2))
  })
  debug_inspect(
    (before, ed.doc().height()),
    content=(
      #|(32, 16)
    ),
  )
}

///|
test "highlighting first does not change indentation with a bad tab size" {
  let ed = @headless.Editor::new(
    "func f() {\n\tif x {\n",
    mode=@mode.ModeSpec::new("text/x-go"),
    config=@mode.ModeConfig::new(tab_size=-1, indent_unit=8),
  )
  ignore(ed.session().highlight_to(3, max_lines=10))
  ed.doc().set_cursor(@selection.Pos::new(2, 0))
  ed.exec_command("indentAuto")
  inspect(
    ed.doc().get_line(2).unwrap().length(),
    content=(
      #|16
    ),
  )
}

///|
test "a detach hook that switches key maps itself runs once" {
  let log = []
  let ed = @headless.Editor::new("")
  let map : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  map.set_attach((_, _) => log.push("attach"))
  map.set_detach((e, _) => {
    log.push("detach")
    e.set_key_map("default")
  })
  @headless.define_key_map("test-reentrant", map)
  ed.set_key_map("test-reentrant")
  ed.set_key_map("default")
  debug_inspect(
    log,
    content=(
      #|["attach", "detach"]
    ),
  )
}

///|
test "a hit on an empty line sticks forwards" {
  let ed = @headless.Editor::new("a\n\nb")
  let hit = @commands.CommandHost::hit_test(ed, 0.0, 20.0)
  debug_inspect(
    (hit.line, hit.ch, hit.sticky),
    content=(
      #|(1, 0, Some(After))
    ),
  )
}

///|
test "a switch made by a detach hook attaches with the real predecessor" {
  let log = []
  let a : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  let b : @commands.KeyMap[@headless.Editor] = @commands.KeyMap::new({})
  a.set_detach((e, _) => {
    log.push("detach a")
    e.set_key_map("test-b")
  })
  b.set_attach((_, prev) => {
    log.push("attach b, prev a: \{prev is Some(p) && physical_equal(p, a)}")
  })
  @headless.define_key_map("test-a2", a)
  @headless.define_key_map("test-b", b)
  let ed = @headless.Editor::new("")
  ed.set_key_map("test-a2")
  ed.set_key_map("test-b")
  debug_inspect(
    log,
    content=(
      #|["detach a", "attach b, prev a: true"]
    ),
  )
}
