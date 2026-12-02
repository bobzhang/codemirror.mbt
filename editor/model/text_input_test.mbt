// Committed text input on a document alone.

///|
fn cursors(doc : @model.Doc, at : Array[(Int32, Int32)]) -> Unit {
  doc.set_selections(
    at.map(p => {
      let pos = @selection.Pos::new(p.0, p.1)
      @selection.Range::new(pos, pos)
    }),
  )
}

///|
fn input(
  doc : @model.Doc,
  text : String,
  deleted~ : Int32 = 0,
  paste~ : Bool = false,
  overwrite~ : Bool = false,
  copied? : @model.CopiedText,
  lines_per_selection~ : Bool = true,
) -> String {
  let seen = []
  @model.apply_text_input(
    doc,
    text,
    doc.sel,
    if paste {
      "paste"
    } else {
      "+input"
    },
    deleted~,
    paste~,
    overwrite=() => overwrite,
    copied~,
    lines_per_selection~,
    on_change=c => {
      seen.push("\{c.from.line}:\{c.from.ch}-\{c.to.line}:\{c.to.ch}")
    },
  )
  "\{seen.join(" ")} | \{doc.get_value(line_sep="/")}"
}

///|
test "typing replaces every selection, last first" {
  let doc = @model.Doc::new("ab\ncd")
  cursors(doc, [(0, 1), (1, 2)])
  inspect(
    input(doc, "X"),
    content=(
      #|1:2-1:2 0:1-0:1 | aXb/cdX
    ),
  )
  doc.set_selection(@selection.Pos::new(0, 0), head=@selection.Pos::new(1, 1))
  inspect(
    input(doc, "1\n2"),
    content=(
      #|0:0-1:1 | 1/2dX
    ),
  )
  // A deletion count replaces that many code units before each cursor.
  cursors(doc, [(1, 2)])
  inspect(
    input(doc, "Z", deleted=2),
    content=(
      #|1:0-1:2 | 1/ZX
    ),
  )
}

///|
test "overwrite replaces as much as the last inserted line, up to the line end" {
  let doc = @model.Doc::new("abcd")
  cursors(doc, [(0, 1)])
  inspect(
    input(doc, "XY", overwrite=true),
    content=(
      #|0:1-0:3 | aXYd
    ),
  )
  inspect(
    input(doc, "1\nPQRS", overwrite=true),
    content=(
      #|0:3-0:4 | aXY1/PQRS
    ),
  )
  // Not when pasting.
  cursors(doc, [(0, 0)])
  inspect(
    input(doc, "-", overwrite=true, paste=true),
    content=(
      #|0:0-0:0 | -aXY1/PQRS
    ),
  )
}

///|
test "pasting into several cursors" {
  // The copied pieces, one per cursor, cycling when the count divides.
  let copied : @model.CopiedText = { text: ["a", "b\nc"], line_wise: false, }
  let doc = @model.Doc::new("1\n2\n3\n4")
  cursors(doc, [(0, 1), (1, 1), (2, 1), (3, 1)])
  inspect(
    input(doc, "a\nb\nc", paste=true, copied~),
    content=(
      #|3:1-3:1 2:1-2:1 1:1-1:1 0:1-0:1 | 1a/2b/c/3a/4b/c
    ),
  )
  // Not when it does not divide; and then not line by line either.
  let doc = @model.Doc::new("1\n2\n3")
  cursors(doc, [(0, 1), (1, 1), (2, 1)])
  inspect(
    input(doc, "a\nb\nc", paste=true, copied~),
    content=(
      #|2:1-2:1 1:1-1:1 0:1-0:1 | 1a/b/c/2a/b/c/3a/b/c
    ),
  )
  // Other pasted text with one line per cursor goes line by line, unless
  // turned off.
  let doc = @model.Doc::new("1\n2")
  cursors(doc, [(0, 1), (1, 1)])
  inspect(
    input(doc, "x\ny", paste=true),
    content=(
      #|1:1-1:1 0:1-0:1 | 1x/2y
    ),
  )
  inspect(
    input(doc, "x\ny", paste=true, lines_per_selection=false),
    content=(
      #|1:2-1:2 0:2-0:2 | 1xx/y/2yx/y
    ),
  )
}

///|
test "pasting copied whole lines inserts them above the cursor's line" {
  let copied : @model.CopiedText = { text: ["L\n"], line_wise: true, }
  let doc = @model.Doc::new("ab\ncd")
  cursors(doc, [(1, 1)])
  inspect(
    input(doc, "L\n", paste=true, copied~),
    content=(
      #|1:0-1:0 | ab/L/cd
    ),
  )
  // Only into an empty range, and only when pasting.
  doc.set_selection(@selection.Pos::new(0, 0), head=@selection.Pos::new(0, 1))
  inspect(
    input(doc, "L\n", paste=true, copied~),
    content=(
      #|0:0-0:1 | L/b/L/cd
    ),
  )
  cursors(doc, [(0, 1)])
  inspect(
    input(doc, "L\n", copied~),
    content=(
      #|0:1-0:1 | LL//b/L/cd
    ),
  )
}

///|
test "whole-line copies" {
  let doc = @model.Doc::new("ab\ncd\nef")
  cursors(doc, [(0, 1), (2, 0)])
  debug_inspect(
    @model.copyable_ranges(doc).0,
    content=(
      #|["ab\n", "ef"]
    ),
  )
}

///|
test "overwrite is read for each range" {
  let doc = @model.Doc::new("abc\nabc")
  cursors(doc, [(0, 1), (1, 1)])
  // On for the last range (visited first), then off.
  let reads = []
  @model.apply_text_input(doc, "X", doc.sel, "+input", overwrite=() => {
    reads.push(())
    reads.length() == 1
  })
  inspect(
    doc.get_value(line_sep="/"),
    content=(
      #|aXbc/aXc
    ),
  )
}

///|
test "an empty copied list is no copy" {
  let copied : @model.CopiedText = { text: [], line_wise: true, }
  let doc = @model.Doc::new("a\nb")
  cursors(doc, [(0, 1), (1, 1)])
  inspect(
    input(doc, "", paste=true, copied~),
    content=(
      #|1:1-1:1 0:1-0:1 | a/b
    ),
  )
}

///|
test "deletion stops at the start of the line" {
  let doc = @model.Doc::new("abcd")
  cursors(doc, [(0, 1)])
  inspect(
    input(doc, "Z", deleted=2),
    content=(
      #|0:0-0:1 | Zbcd
    ),
  )
}

///|
test "a stale selection is clipped to the document" {
  let doc = @model.Doc::new("x")
  let far = @selection.Pos::new(0, 10)
  @model.apply_text_input(
    doc,
    "abc",
    @model.Selection::new([@selection.Range::new(far, far)], 0),
    "+input",
  )
  inspect(
    doc.get_value(),
    content=(
      #|xabc
    ),
  )
  doc.undo()
  inspect(
    doc.get_value(),
    content=(
      #|x
    ),
  )
}
