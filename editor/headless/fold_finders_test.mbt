// The fold finders, on a headless editor with a CodeMirror mode (the
// editor as a fold source).

///|
fn go_editor(text : String) -> @headless.Editor {
  @go.register()
  @headless.Editor::new(text, mode=@mode.ModeSpec::new("text/x-go"))
}

///|
fn range(r : @cm5.Range?) -> String {
  match r {
    Some(r) => "\{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch}"
    None => "none"
  }
}

///|
fn p(line : Int32, ch : Int32) -> @fold.Pos {
  @fold.Pos::new(line, ch)
}

///|
test "brace finders" {
  let ed = go_editor("f(a,\n  b) {\n  x := [1,\n    2]\n}\ns := \"{\"\n// {")
  // The brace on line 1 (the parenthesis is not a brace).
  inspect(
    range(@cm5.brace_finder(ed, p(1, 0))),
    content=(
      #|1:6-4:0
    ),
  )
  inspect(
    range(@cm5.brace_finder(ed, p(0, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@cm5.brace_paren_finder(ed, p(0, 0))),
    content=(
      #|0:2-1:3
    ),
  )
  inspect(
    range(@cm5.brace_finder(ed, p(2, 0))),
    content=(
      #|2:8-3:5
    ),
  )
  // Braces in strings and comments are not folds.
  inspect(
    range(@cm5.brace_finder(ed, p(5, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@cm5.brace_finder(ed, p(6, 0))),
    content=(
      #|none
    ),
  )
}

///|
test "import, indent and comment finders" {
  let ed = go_editor(
    "import \"a\";\nimport \"b\";\nimport \"c\";\nx\n  y\n  z\nw\n/* one\ntwo */",
  )
  inspect(
    range(@cm5.import_finder(ed, p(0, 0))),
    content=(
      #|0:7-2:10
    ),
  )
  // Not from the second import of a block.
  inspect(
    range(@cm5.import_finder(ed, p(1, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@cm5.indent_finder(ed, p(3, 0))),
    content=(
      #|3:1-5:3
    ),
  )
  inspect(
    range(@cm5.indent_finder(ed, p(4, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@cm5.comment_finder(ed, p(7, 0))),
    content=(
      #|7:2-8:4
    ),
  )
}

///|
test "find_fold: scanning up, a least size, forcing" {
  let ed = go_editor("func f() {\n\ta()\n\tb()\n}\nfunc g() { c() }")
  // From inside the body, scanning up finds the function's brace.
  inspect(
    range(@cm5.find_fold(ed, ed, p(2, 1), @cm5.brace_finder)),
    content=(
      #|none
    ),
  )
  inspect(
    range(@cm5.find_fold(ed, ed, p(2, 1), @cm5.brace_finder, scan_up=true)),
    content=(
      #|0:10-3:0
    ),
  )
  // Too few lines.
  inspect(
    range(@cm5.find_fold(ed, ed, p(0, 0), @cm5.brace_finder, min_fold_size=4)),
    content=(
      #|none
    ),
  )
  // Folded already: toggling unfolds (nothing to fold); forcing a fold
  // keeps it.
  ed.fold_code(@selection.Pos::new(0, 0))
  inspect(
    range(@cm5.find_fold(ed, ed, p(0, 0), @cm5.brace_finder, force=Fold)),
    content=(
      #|0:10-3:0
    ),
  )
  inspect(
    range(@cm5.find_fold(ed, ed, p(0, 0), @cm5.brace_finder)),
    content=(
      #|none
    ),
  )
  inspect(ed.is_folded(@selection.Pos::new(0, 10)), content="false")
}

///|
test "the finders a mode names, the comment finder once" {
  let ed = go_editor("func f() {\n}\n/* a\nb */")
  // Go names "brace" and has block comments.
  debug_inspect(
    @cm5.mode_helpers(ed, p(0, 0)),
    content=(
      #|["brace", "comment"]
    ),
  )
  inspect(
    range(@cm5.auto_finder(ed, p(0, 0))),
    content=(
      #|0:10-1:0
    ),
  )
  inspect(
    range(@cm5.auto_finder(ed, p(2, 0))),
    content=(
      #|2:2-3:2
    ),
  )
}
