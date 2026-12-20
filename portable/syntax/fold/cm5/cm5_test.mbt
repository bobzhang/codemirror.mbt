// The finders, on a document styled by a toy tokenizer (source_test.mbt).

///|
test "brace finders" {
  let d = doc("f(a,\n  b) {\n  x := [1,\n    2]\n}\ns := \"{\"\n// {")
  // The brace on line 1 (the parenthesis is not a brace).
  inspect(range(@cm5.brace_finder(d, p(1, 0))), content="1:6-4:0")
  inspect(range(@cm5.brace_finder(d, p(0, 0))), content="none")
  inspect(range(@cm5.brace_paren_finder(d, p(0, 0))), content="0:2-1:3")
  inspect(range(@cm5.brace_finder(d, p(2, 0))), content="2:8-3:5")
  // Braces in strings and comments are not folds.
  inspect(range(@cm5.brace_finder(d, p(5, 0))), content="none")
  inspect(range(@cm5.brace_finder(d, p(6, 0))), content="none")
}

///|
test "brace finder: the opening brace nearest before the position first" {
  let d = doc("a { b {\n}\n}")
  // From the start, the last brace on the line; it closes on the next line.
  inspect(range(@cm5.brace_finder(d, p(0, 0))), content="0:7-1:0")
  // Before the second brace, the first one.
  inspect(range(@cm5.brace_finder(d, p(0, 4))), content="0:3-2:0")
  // A closing brace styled differently does not count.
  let d = doc("{\n\"}\"\n}")
  inspect(range(@cm5.brace_finder(d, p(0, 0))), content="0:1-2:0")
}

///|
test "import, include, indent and comment finders" {
  let d = doc(
    "import \"a\";\nimport \"b\";\nimport \"c\";\nx\n  y\n  z\nw\n/* one\ntwo */",
  )
  inspect(range(@cm5.import_finder(d, p(0, 0))), content="0:7-2:10")
  // Not from the second import of a block.
  inspect(range(@cm5.import_finder(d, p(1, 0))), content="none")
  inspect(range(@cm5.indent_finder(d, p(3, 0))), content="3:1-5:3")
  inspect(range(@cm5.indent_finder(d, p(4, 0))), content="none")
  inspect(range(@cm5.comment_finder(d, p(7, 0))), content="7:2-8:4")
  let d = doc("#include <a.h>\n#include \"b.h\"\nint x;\n#include <c.h>")
  inspect(range(@cm5.include_finder(d, p(0, 0))), content="0:9-1:14")
  inspect(range(@cm5.include_finder(d, p(1, 0))), content="none")
  inspect(range(@cm5.include_finder(d, p(3, 0))), content="3:9-3:14")
}

///|
test "indent finder: tabs, blank and comment lines" {
  let d = doc("a\n\tb\n\n    // c\n    d\ne\n  // f")
  // A tab is four columns; blank and comment lines do not end the block.
  inspect(range(@cm5.indent_finder(d, p(0, 0))), content="0:1-4:5")
  // A comment line starts no block.
  inspect(range(@cm5.indent_finder(d, p(3, 0))), content="none")
}

///|
test "markdown finder" {
  let d = doc(
    "# A\ntext\n## B\nmore\n# C\nlast",
    fold=["markdown"],
    markdown=true,
  )
  inspect(range(@cm5.markdown_finder(d, p(0, 0))), content="0:3-3:4")
  inspect(range(@cm5.markdown_finder(d, p(2, 0))), content="2:4-3:4")
  inspect(range(@cm5.markdown_finder(d, p(1, 0))), content="none")
  inspect(range(@cm5.markdown_finder(d, p(4, 0))), content="4:3-5:4")
}

///|
test "find_fold: scanning up, a least size, forcing" {
  let d = doc("func f() {\n\ta()\n\tb()\n}\nfunc g() { c() }")
  let brace = @cm5.brace_finder
  // From inside the body, scanning up finds the function's brace.
  inspect(range(@cm5.find_fold(d, d, p(2, 1), brace)), content="none")
  inspect(
    range(@cm5.find_fold(d, d, p(2, 1), brace, scan_up=true)),
    content="0:10-3:0",
  )
  // Too few lines.
  inspect(
    range(@cm5.find_fold(d, d, p(0, 0), brace, min_fold_size=4)),
    content="none",
  )
  // Folded already: forcing a fold keeps it, and scanning up passes over
  // it; toggling unfolds it (nothing to fold).
  d.folded.push(p(0, 10))
  inspect(
    range(@cm5.find_fold(d, d, p(0, 0), brace, force=Fold)),
    content="0:10-3:0",
  )
  inspect(
    range(@cm5.find_fold(d, d, p(2, 1), brace, scan_up=true)),
    content="none",
  )
  inspect(range(@cm5.find_fold(d, d, p(0, 0), brace)), content="none")
  inspect(d.folded.length(), content="0")
  // Scanning up passes over a folded range to the one above it.
  let nested = doc("func f() {\n\tif x {\n\t\ta()\n\t}\n}")
  nested.folded.push(p(1, 7))
  inspect(
    range(@cm5.find_fold(nested, nested, p(2, 2), brace, scan_up=true)),
    content="0:10-4:0",
  )
  inspect(nested.folded.length(), content="1")
  // Unfolding never folds.
  inspect(
    range(@cm5.find_fold(d, d, p(0, 0), brace, force=Unfold)),
    content="none",
  )
}

///|
test "the finders a mode names, the comment finder once" {
  let d = doc("func f() {\n}\n/* a\nb */", fold=["brace"])
  // A mode naming "brace", with block comments: two finders.
  debug_inspect(
    @cm5.mode_helpers(d, p(0, 0)),
    content=(
      #|["brace", "comment"]
    ),
  )
  inspect(range(@cm5.auto_finder(d, p(0, 0))), content="0:10-1:0")
  inspect(range(@cm5.auto_finder(d, p(2, 0))), content="2:2-3:2")
  // Where both find a range, the first finder's wins.
  let d = doc("func f() { /* a\nb */\n}", fold=["brace"])
  inspect(range(@cm5.comment_finder(d, p(0, 0))), content="0:13-1:2")
  inspect(range(@cm5.auto_finder(d, p(0, 0))), content="0:10-2:0")
  // Naming the comment finder itself: it is not added again.
  let d = doc("/* a\nb */", fold=["comment"])
  debug_inspect(
    @cm5.mode_helpers(d, p(0, 0)),
    content=(
      #|["comment"]
    ),
  )
  // Without a fold property, the finder named like the mode, if any.
  let d = doc("# A\nb", markdown=true)
  debug_inspect(
    @cm5.mode_helpers(d, p(0, 0)),
    content=(
      #|["markdown", "comment"]
    ),
  )
  inspect(range(@cm5.auto_finder(d, p(0, 0))), content="0:3-1:1")
  let d = doc("{\n}", block_comment=("", ""))
  debug_inspect(@cm5.mode_helpers(d, p(0, 0)), content="[]")
  // Names it does not know are skipped.
  let d = doc("{\n}", fold=["xml", "brace"])
  debug_inspect(
    @cm5.mode_helpers(d, p(0, 0)),
    content=(
      #|["brace", "comment"]
    ),
  )
  inspect(
    range(@cm5.combine([@cm5.indent_finder, @cm5.brace_finder])(d, p(0, 0))),
    content="0:1-1:0",
  )
}
