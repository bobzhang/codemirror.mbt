// The portable finders, run on a headless editor (a FoldHost).

///|
fn go_editor(text : String) -> @headless.Editor {
  @go.register()
  @headless.Editor::new(text, mode=@mode.ModeSpec::new("text/x-go"))
}

///|
fn range(r : @folding.FoldRange?) -> String {
  match r {
    Some(r) => "\{r.from.line}:\{r.from.ch}-\{r.to.line}:\{r.to.ch}"
    None => "none"
  }
}

///|
fn p(line : Int32, ch : Int32) -> @selection.Pos {
  @selection.Pos::new(line, ch)
}

///|
test "brace finders" {
  let ed = go_editor("f(a,\n  b) {\n  x := [1,\n    2]\n}\ns := \"{\"\n// {")
  // The brace on line 1 (the parenthesis is not a brace).
  inspect(
    range(@folding.brace_finder(ed, p(1, 0))),
    content=(
      #|1:6-4:0
    ),
  )
  inspect(
    range(@folding.brace_finder(ed, p(0, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@folding.brace_paren_finder(ed, p(0, 0))),
    content=(
      #|0:2-1:3
    ),
  )
  inspect(
    range(@folding.brace_finder(ed, p(2, 0))),
    content=(
      #|2:8-3:5
    ),
  )
  // Braces in strings and comments are not folds.
  inspect(
    range(@folding.brace_finder(ed, p(5, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@folding.brace_finder(ed, p(6, 0))),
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
    range(@folding.import_finder(ed, p(0, 0))),
    content=(
      #|0:7-2:10
    ),
  )
  // Not from the second import of a block.
  inspect(
    range(@folding.import_finder(ed, p(1, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@folding.indent_finder(ed, p(3, 0))),
    content=(
      #|3:1-5:3
    ),
  )
  inspect(
    range(@folding.indent_finder(ed, p(4, 0))),
    content=(
      #|none
    ),
  )
  inspect(
    range(@folding.comment_finder(ed, p(7, 0))),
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
    range(@folding.find_fold(ed, p(2, 1), @folding.brace_finder)),
    content=(
      #|none
    ),
  )
  inspect(
    range(@folding.find_fold(ed, p(2, 1), @folding.brace_finder, scan_up=true)),
    content=(
      #|0:10-3:0
    ),
  )
  // Too few lines.
  inspect(
    range(
      @folding.find_fold(ed, p(0, 0), @folding.brace_finder, min_fold_size=4),
    ),
    content=(
      #|none
    ),
  )
  // Folded already: toggling unfolds (nothing to fold); forcing a fold
  // keeps it.
  ed.fold_code(p(0, 0))
  inspect(
    range(@folding.find_fold(ed, p(0, 0), @folding.brace_finder, force=Fold)),
    content=(
      #|0:10-3:0
    ),
  )
  inspect(
    range(@folding.find_fold(ed, p(0, 0), @folding.brace_finder)),
    content=(
      #|none
    ),
  )
  inspect(ed.is_folded(p(0, 10)), content="false")
}

///|
test "the finders a mode names, the comment finder once" {
  let ed = go_editor("func f() {\n}\n/* a\nb */")
  // Go names "brace" and has block comments: two finders.
  inspect(@folding.mode_finders(ed, p(0, 0)).length(), content="2")
  inspect(
    range(@folding.auto_finder(ed, p(0, 0))),
    content=(
      #|0:10-1:0
    ),
  )
  inspect(
    range(@folding.auto_finder(ed, p(2, 0))),
    content=(
      #|2:2-3:2
    ),
  )
}
