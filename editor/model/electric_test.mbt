// Electric re-indentation on a document alone.

///|
fn electric_doc(text : String, chars? : String) -> @model.Doc {
  let doc = @model.Doc::new(text)
  doc.set_mode(
    @mode.Mode::new(
      "braces",
      _ => { depth: 0, },
      has_indent=true,
      electric_chars?=chars,
    ),
  )
  doc
}

///|
fn electric(doc : @model.Doc, inserted : String) -> String {
  let lines = []
  @model.reindent_electric(doc, inserted, () => spaces(), () => config(), line => {
    lines.push(line)
  })
  "\{Repr(lines)} \{doc.get_value()}"
}

///|
test "electric characters re-indent the cursors' lines, last first" {
  let doc = electric_doc("f {\n    }\n    }", chars="}")
  doc.set_selections([
    @selection.Range::new(@selection.Pos::new(1, 5), @selection.Pos::new(1, 5)),
    @selection.Range::new(@selection.Pos::new(2, 5), @selection.Pos::new(2, 5)),
  ])
  inspect(
    electric(doc, "}"),
    content=(
      #|[2, 1] f {
      #|}
      #|}
    ),
  )
  // Only typed electric characters count.
  let doc = electric_doc("f {\n    }", chars="}")
  doc.set_cursor(@selection.Pos::new(1, 5))
  inspect(
    electric(doc, "x"),
    content=(
      #|[] f {
      #|    }
    ),
  )
}

///|
test "electric re-indentation skips far cursors and repeats on a line" {
  let long = "f {\n" + "    " + "x".repeat(100) + "}"
  let doc = electric_doc(long, chars="}")
  doc.set_cursor(@selection.Pos::new(1, 105))
  // Past column 100: left alone.
  inspect(
    electric(doc, "}").has_prefix("[] f {\n    x"),
    content=(
      #|true
    ),
  )
  // Two cursors on one line: only the first is considered.
  let doc = electric_doc("f {\n    }}", chars="}")
  doc.set_selections([
    @selection.Range::new(@selection.Pos::new(1, 5), @selection.Pos::new(1, 5)),
    @selection.Range::new(@selection.Pos::new(1, 6), @selection.Pos::new(1, 6)),
  ])
  inspect(
    electric(doc, "}"),
    content=(
      #|[1] f {
      #|}}
    ),
  )
}

///|
test "a mode without electric characters or input does nothing" {
  let doc = electric_doc("f {\n    }")
  doc.set_cursor(@selection.Pos::new(1, 5))
  inspect(
    electric(doc, "}"),
    content=(
      #|[] f {
      #|    }
    ),
  )
  let doc = electric_doc("f {\n    }", chars="")
  doc.set_cursor(@selection.Pos::new(1, 5))
  inspect(
    electric(doc, "}"),
    content=(
      #|[] f {
      #|    }
    ),
  )
}
