// Line indentation on a document alone, as a headless host drives it.

///|
/// Brace nesting, indenting two columns per level. A line starting with "?"
/// cannot be indented (CodeMirror.Pass), and one starting with "!" asks for
/// more than 150 columns.
priv struct Braces {
  mut depth : Int32
}

///|
impl @mode.ModeState for Braces with fn copy(self) {
  { depth: self.depth, }
}

///|
impl @mode.ModeState for Braces with fn token(self, stream) {
  match stream.next() {
    Some("{") => self.depth += 1
    Some("}") => self.depth -= 1
    _ => ()
  }
  None
}

///|
impl @mode.ModeState for Braces with fn indent(self, after, _) {
  if after.has_prefix("?") {
    None
  } else if after.has_prefix("!") {
    Some(151)
  } else if after.has_prefix("}") {
    Some((self.depth - 1) * 2)
  } else {
    Some(self.depth * 2)
  }
}

///|
fn braces_doc(text : String) -> @model.Doc {
  let doc = @model.Doc::new(text)
  doc.set_mode(@mode.Mode::new("braces", _ => { depth: 0, }, has_indent=true))
  doc
}

///|
fn spaces(tab_size~ : Int32 = 4, tabs~ : Bool = false) -> @model.IndentOptions {
  { tab_size, indent_unit: 2, indent_with_tabs: tabs, }
}

///|
fn indent(
  doc : @model.Doc,
  n : Int32,
  how : @model.IndentHow,
  options~ : @model.IndentOptions = spaces(),
  aggressive~ : Bool = false,
) -> String {
  let changed = @model.indent_line(
    doc,
    n,
    how,
    () => options,
    config(),
    aggressive~,
  )
  "\{changed} \{doc.get_line(n).unwrap()}"
}

///|
test "relative and named indentation" {
  let doc = braces_doc("a\n  b\n\tc\n   ")
  inspect(indent(doc, 1, Add), content="true     b")
  inspect(indent(doc, 1, Subtract), content="true   b")
  inspect(indent(doc, 1, By(-5)), content="true b")
  inspect(indent(doc, 1, By(3)), content="true    b")
  inspect(indent(doc, 1, Clear), content="true b")
  // A tab counts as tab_size columns; with tabs, they fill what they can.
  inspect(indent(doc, 2, Add), content="true       c")
  inspect(
    indent(doc, 2, Subtract, options=spaces(tabs=true)),
    content="true \tc",
  )
  inspect(indent(doc, 2, Prev), content="true c")
  // A blank line loses its indentation unless indented aggressively.
  inspect(indent(doc, 3, Add), content="true ")
  inspect(indent(doc, 3, Add, aggressive=true), content="true   ")
  // The first line has no previous line: Prev clears it.
  doc.replace_range("  ", @selection.Pos::new(0, 0))
  inspect(indent(doc, 0, Prev), content="true a")
}

///|
test "smart indentation asks the mode" {
  let doc = braces_doc("f {\nx\n  }\n?y\n!z\nw")
  inspect(indent(doc, 1, Smart), content="true   x")
  inspect(indent(doc, 2, Smart), content="true }")
  // The mode declines: the line stays unless indenting aggressively, which
  // copies the previous line.
  inspect(indent(doc, 3, Smart), content="false ?y")
  inspect(indent(doc, 2, Add), content="true   }")
  inspect(indent(doc, 3, Smart, aggressive=true), content="true   ?y")
  inspect(indent(doc, 4, Smart), content="false !z")
  inspect(indent(doc, 4, Smart, aggressive=true), content="true   !z")
  // A mode without indentation means Prev.
  let plain = @model.Doc::new("  a\nb")
  inspect(indent(plain, 1, Smart), content="true   b")
}

///|
test "an unchanged line moves a cursor out of its indentation" {
  let doc = braces_doc("    a\n    b")
  doc.set_cursor(@selection.Pos::new(1, 1))
  inspect(indent(doc, 1, By(0)), content="false     b")
  inspect(
    doc.get_cursor(),
    content=(
      #|Pos(1, 4)
    ),
  )
  // A cursor at or past the end of the indentation stays.
  doc.set_cursor(@selection.Pos::new(0, 4))
  inspect(indent(doc, 0, By(0)), content="false     a")
  inspect(
    doc.get_cursor(),
    content=(
      #|Pos(0, 4)
    ),
  )
}

///|
test "indentation requests by name" {
  debug_inspect(
    ["smart", "prev", "add", "subtract", "2", ""].map(
      @model.IndentHow::from_name,
    ),
    content=(
      #|[Smart, Prev, Add, Subtract, Clear, Clear]
    ),
  )
}

///|
test "options are read before and after asking the mode" {
  let doc = braces_doc("{\nx")
  let reads = []
  let changed = @model.indent_line(
    doc,
    1,
    Smart,
    () => {
      reads.push(reads.length())
      // The second read (after the mode answered 2) asks for tabs, 2 wide.
      { tab_size: 2, indent_unit: 2, indent_with_tabs: reads.length() > 1, }
    },
    config(),
  )
  inspect(
    changed,
    content=(
      #|true
    ),
  )
  debug_inspect(
    reads,
    content=(
      #|[0, 1]
    ),
  )
  debug_inspect(
    doc.get_line(1).unwrap(),
    content=(
      #|"\tx"
    ),
  )
}

///|
test "a zero tab size counts as 8, and wide indentation is written out" {
  let doc = braces_doc("\tx")
  inspect(
    indent(doc, 0, Add, options={
      tab_size: 0,
      indent_unit: 2,
      indent_with_tabs: true,
    }),
    content=(
      #|true 	  x
    ),
  )
  let doc = braces_doc("x")
  inspect(
    indent(doc, 0, By(100000)).length(),
    content=(
      #|100006
    ),
  )
}

///|
test "a zero tab size in the highlight config counts as 8 too" {
  let doc = braces_doc("\t{\n\tx")
  let changed = @model.indent_line(doc, 1, Smart, () => spaces(), {
    ..config(),
    tab_size: 0,
  })
  inspect(
    changed,
    content=(
      #|true
    ),
  )
  debug_inspect(
    doc.get_line(1).unwrap(),
    content=(
      #|"  x"
    ),
  )
}

///|
test "a missing line or an over-wide request leaves the document alone" {
  let doc = @model.Doc::new("  x", first_line=10)
  let missing = [0, 11].map(n => {
    @model.indent_line(doc, n, Add, () => spaces(), config())
  })
  debug_inspect(
    missing,
    content=(
      #|[false, false]
    ),
  )
  inspect(
    indent(doc, 10, By(1_000_000)),
    content=(
      #|false   x
    ),
  )
  inspect(
    indent(doc, 10, By(2147483647)),
    content=(
      #|false   x
    ),
  )
  inspect(
    indent(doc, 10, By(-2147483648)),
    content=(
      #|true x
    ),
  )
}

///|
test "a huge indent unit is refused, not wrapped" {
  let doc = braces_doc(" x")
  let options : @model.IndentOptions = {
    tab_size: 4,
    indent_unit: 2147483647,
    indent_with_tabs: false,
  }
  inspect(
    indent(doc, 0, Add, options~),
    content=(
      #|false  x
    ),
  )
  inspect(
    indent(doc, 0, Subtract, options~),
    content=(
      #|true x
    ),
  )
}

///|
/// Answers `decision` to every richer question (recording the tab size it
/// was asked with), and 5 to the plain one.
priv struct Decide {
  decision : Ref[@mode.IndentDecision?]
  asked : Array[Int32]
}

///|
impl @mode.ModeState for Decide with fn copy(self) {
  self
}

///|
impl @mode.ModeState for Decide with fn token(_, stream) {
  stream.skip_to_end()
  None
}

///|
impl @mode.ModeState for Decide with fn indent(_, _, _) {
  Some(5)
}

///|
impl @mode.ModeState for Decide with fn indent_decision(self, _, _, tab_size) {
  self.asked.push(tab_size)
  self.decision.val
}

///|
fn name(decision : @mode.IndentDecision?) -> String {
  match decision {
    Some(Column(n)) => "Column(\{n})"
    Some(Default) => "Default"
    Some(Keep) => "Keep"
    Some(Pass) => "Pass"
    None => "None"
  }
}

///|
test "decisions: columns, the previous line's, kept, passed, or the plain answer" {
  let out = StringBuilder()
  let decisions : Array[@mode.IndentDecision?] = [
    Some(Column(3)),
    Some(Column(150)),
    Some(Column(151)),
    Some(Column(-2)),
    Some(Default),
    Some(Keep),
    Some(Pass),
    None,
  ]
  for exact in [false, true] {
    for decision in decisions {
      for case in [("  x", false), ("   ", false), ("   ", true)] {
        let (line, aggressive) = case
        let state : Decide = { decision: { val: decision, }, asked: [], }
        let doc = @model.Doc::new("      p\n\{line}")
        doc.set_mode(
          @mode.Mode::new(
            "decide",
            _ => state,
            has_indent=true,
            exact_indent=exact,
          ),
        )
        let changed = @model.indent_line(
          doc,
          1,
          Smart,
          () => spaces(tab_size=8),
          config(),
          aggressive~,
        )
        let after = doc.get_line(1).unwrap()
        if !exact {
          out.write_string(
            "\{name(decision)} \{if aggressive { "enter" } else { "line" }} [\{line}]: \{changed} [\{after}] asked \{state.asked.map(t => t.to_string()).join(",")}\n",
          )
        } else {
          // The exact read answers the same.
          let doc2 = @model.Doc::new("      p\n\{line}")
          doc2.set_mode(@mode.Mode::new("decide", _ => state, has_indent=true))
          ignore(
            @model.indent_line(
              doc2,
              1,
              Smart,
              () => spaces(tab_size=8),
              config(),
              aggressive~,
            ),
          )
          assert_eq(after, doc2.get_line(1).unwrap())
        }
      }
    }
  }
  inspect(
    out.to_string(),
    content=(
      #|Column(3) line [  x]: true [   x] asked 8
      #|Column(3) line [   ]: true [] asked 8
      #|Column(3) enter [   ]: false [   ] asked 8
      #|Column(150) line [  x]: true [                                                                                                                                                      x] asked 8
      #|Column(150) line [   ]: true [] asked 8
      #|Column(150) enter [   ]: true [                                                                                                                                                      ] asked 8
      #|Column(151) line [  x]: false [  x] asked 8
      #|Column(151) line [   ]: true [] asked 8
      #|Column(151) enter [   ]: true [      ] asked 8
      #|Column(-2) line [  x]: true [x] asked 8
      #|Column(-2) line [   ]: true [] asked 8
      #|Column(-2) enter [   ]: true [] asked 8
      #|Default line [  x]: true [      x] asked 8
      #|Default line [   ]: true [] asked 8
      #|Default enter [   ]: true [      ] asked 8
      #|Keep line [  x]: false [  x] asked 8
      #|Keep line [   ]: false [   ] asked 8
      #|Keep enter [   ]: false [   ] asked 8
      #|Pass line [  x]: false [  x] asked 8
      #|Pass line [   ]: true [] asked 8
      #|Pass enter [   ]: true [      ] asked 8
      #|None line [  x]: true [     x] asked 8
      #|None line [   ]: true [] asked 8
      #|None enter [   ]: true [     ] asked 8
      #|
    ),
  )
}

///|
/// Brace depth from exact states: a line's column is two per open brace.
priv struct ExactBraces {
  mut level : Int32
}

///|
impl @mode.ModeState for ExactBraces with fn copy(self) {
  { level: self.level, }
}

///|
impl @mode.ModeState for ExactBraces with fn token(self, stream) {
  match stream.next() {
    Some("{") => self.level += 1
    Some("}") => self.level -= 1
    _ => ()
  }
  None
}

///|
impl @mode.ModeState for ExactBraces with fn indent_decision(self, _, _, _) {
  Some(Column(self.level * 2))
}

///|
test "decisions: an exact mode reads the state a replay gives, not a guess" {
  // Past 100 unindented lines with no saved state, the highlighter's read
  // restarts below the brace: the plain read guesses depth 0.
  let text = "{\n" + "x\n".repeat(300) + "y"
  for exact in [true, false] {
    let doc = @model.Doc::new(text)
    doc.set_mode(
      @mode.Mode::new(
        "exact braces",
        _ => { level: 0, },
        has_indent=true,
        exact_indent=exact,
        independent_copies=true,
      ),
    )
    ignore(@model.indent_line(doc, 301, Smart, () => spaces(), config()))
    inspect(
      "\{exact} [\{doc.get_line(301).unwrap()}]",
      content=if exact { "true [  y]" } else { "false [y]" },
    )
  }
}
