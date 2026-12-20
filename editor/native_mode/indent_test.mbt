// The native mode indents with its tokenizer's indentation rules.

///|
/// Brackets, words and `//` comments, with no state of its own.
fn braces() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("braces", initial=(), tokenize_line=(line, _, sink) => {
    let n = line.length()
    let mut at = 0
    while at < n {
      let c = line[at]
      if c == ' ' || c == '\t' {
        at += 1
      } else if c == '/' && line.get(at + 1) == Some('/') {
        sink.push(at, n, @syntax.Tag::new(Comment))
        at = n
      } else if c is ('a'..<='z') {
        let start = at
        while at < n && line[at] is ('a'..<='z') {
          at += 1
        }
        sink.push(start, at, @syntax.Tag::new(Variable))
      } else {
        sink.push(at, at + 1, @syntax.Tag::new(Punctuation))
        at += 1
      }
    }
  })
}

///|
fn highlight_config(tab_size~ : Int32 = 4) -> @model.HighlightConfig {
  {
    tab_size,
    flatten_spans: true,
    add_mode_class: false,
    max_highlight_length: 10000,
    mode_gen: 1,
    overlays: [],
    view_from: 0,
    view_to: 1000,
  }
}

///|
fn indent_options() -> @model.IndentOptions {
  { tab_size: 4, indent_unit: 2, indent_with_tabs: false, }
}

///|
fn indent_all(doc : @model.Doc, tab_size~ : Int32 = 4) -> String {
  for n in 0..<doc.line_count() {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(tab_size~),
      ),
    )
  }
  doc.get_value()
}

///|
fn native_doc(
  text : String,
  rules? : @syntax.IndentRules[Unit],
  indent_unit~ : Int32 = 2,
) -> @model.Doc {
  let rules = rules.unwrap_or_else(() => @syntax.IndentRules::new())
  let doc = @model.Doc::new(text)
  doc.set_mode(
    @native_mode.mode(
      braces().with_indent_rules(rules).tokenizer(),
      indent_unit~,
    ),
  )
  doc
}

///|
test "indenting with brackets, from exact states" {
  let doc = native_doc(
    (
      #|f {
      #|x (
      #|y,
      #|z)
      #|// {
      #|}
      #|g
    ),
  )
  inspect(
    indent_all(doc),
    content=(
      #|f {
      #|  x (
      #|    y,
      #|    z)
      #|  // {
      #|}
      #|g
    ),
  )
  let mode = doc.get_mode()
  assert_true(mode.has_indent && mode.exact_indent && mode.independent_copies)
  // The indent unit is the mode config's.
  let wide = native_doc("f {\nx\n}", indent_unit=4)
  inspect(indent_all(wide), content="f {\n    x\n}")
}

///|
test "Enter between brackets" {
  let doc = native_doc("f {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 3))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="f {\n  \n}")
}

///|
test "electric closers re-indent as typed" {
  let doc = native_doc("f {\n  x\n  }")
  assert_eq(doc.get_mode().electric_chars, Some(")]}"))
  doc.set_cursor(@selection.Pos::new(2, 3))
  let changed = []
  @model.reindent_electric(doc, "}", indent_options, () => highlight_config(), line => {
    changed.push(line)
  })
  assert_eq((changed, doc.get_line(2)), ([2], Some("}")))
  // Electric words: electric input.
  let words = native_doc(
    "x",
    rules=@syntax.IndentRules::new(
      electric=@syntax.Electric::new(words=["else", "}"]),
    ),
  ).get_mode()
  assert_true(words.electric_chars is None)
  let input = words.electric_input.unwrap()
  assert_eq(["  else", "  }", "x}", "elsewhere"].map(s => input.matches(s)), [
    true, true, false, false,
  ])
}

///|
test "without rules, nothing changes" {
  let mode = @native_mode.mode(braces().tokenizer())
  // The mode answers, with `Pass`, from any state: no exact states needed.
  assert_true(mode.has_indent && !mode.exact_indent)
  assert_true(mode.electric_chars is None && mode.electric_input is None)
  assert_true(mode.independent_copies)
  assert_eq(mode.props.get("indentRules"), Some(Json::boolean(false)))
  let state = @mode.start_state(mode)
  assert_eq(state.indent_decision("x", "x", 4), Some(Pass))
  assert_eq(state.indent("x", "x"), None)
  let ruled = @native_mode.mode(
    braces().with_indent_rules(@syntax.IndentRules::new()).tokenizer(),
  )
  assert_eq(ruled.props.get("indentRules"), Some(Json::boolean(true)))
}

///|
test "without rules, a re-indent keeps each line and Enter the line above" {
  let text =
    #|- item
    #|  - nested {
    #|      deeper
    #|
    #|    back
  let doc = @model.Doc::new(text)
  doc.set_mode(@native_mode.mode(braces().tokenizer()))
  // Re-indenting changes no line that has text: copying each line's
  // predecessor would flatten the list.
  inspect(indent_all(doc), content=text)
  // A new line, as Enter makes it, takes the previous line's indentation.
  doc.replace_range("\n", @selection.Pos::new(2, 12))
  assert_true(
    @model.indent_line(
      doc,
      3,
      Smart,
      indent_options,
      highlight_config(),
      aggressive=true,
    ),
  )
  assert_eq(doc.get_line(3), Some("      "))
  // Indenting by hand still works.
  assert_true(
    @model.indent_line(doc, 0, Add, indent_options, highlight_config()),
  )
  assert_eq(doc.get_line(0), Some("  - item"))
}

///|
fn answer(doc : @model.Doc, n : Int32, tab_size~ : Int32 = 4) -> Int32? {
  let state = @model.exact_state_before(doc, highlight_config(tab_size~), n)
  match state.indent_decision("", "", tab_size) {
    Some(Column(n)) => Some(n)
    _ => None
  }
}

///|
test "the rules read the lines above, past blank lines, alone or in an overlay" {
  let text = "a {\n\n\n  b (\n\nc"
  let doc = native_doc(text)
  assert_eq(answer(doc, 1), Some(2))
  assert_eq(answer(doc, 5), Some(4))
  let overlaid = @model.Doc::new(text)
  let native = @native_mode.mode(
    braces().with_indent_rules(@syntax.IndentRules::new()).tokenizer(),
  )
  overlaid.set_mode(
    @mode.overlay_mode(
      native,
      @mode.Mode::stateless("overlay", stream => {
        stream.skip_to_end()
        None
      }),
    ),
  )
  assert_eq(answer(overlaid, 5), Some(4))
}

///|
test "the tab size is the stream's, and the base the start state's" {
  // A tab-indented opener: its line's indentation counts with the stream's
  // tab size, not the mode config's 4.
  let doc = native_doc("\tf {\nx")
  assert_eq(answer(doc, 1, tab_size=8), Some(10))
  assert_eq(answer(doc, 1, tab_size=2), Some(4))
  let mode = @native_mode.mode(
    braces().with_indent_rules(@syntax.IndentRules::new()).tokenizer(),
  )
  let state = @mode.start_state(mode, base=5)
  assert_eq(state.indent_decision("", "", 4), Some(Column(5)))
  // The plain answer projects a column.
  assert_eq(state.indent("", ""), Some(5))
}

///|
test "answers project to the plain interface" {
  for
    case in [
      (
        @syntax.Indent::Column(3),
        Some(@mode.IndentDecision::Column(3)),
        Some(3),
      ),
      (Default, Some(Default), None),
      (Keep, Some(Keep), None),
      (Pass, Some(Pass), None),
    ] {
    let (answer, decision, plain) = case
    let rules : @syntax.IndentRules[Unit] = @syntax.IndentRules::new(literal=_ => {
      Some(answer)
    })
    let state = @mode.start_state(
      @native_mode.mode(braces().with_indent_rules(rules).tokenizer()),
    )
    assert_eq(state.indent_decision("x", "  x", 4), decision)
    assert_eq(state.indent("x", "  x"), plain)
  }
}

///|
test "the target line is the whole line when it ends with the text after" {
  let seen = []
  let rules : @syntax.IndentRules[Unit] = @syntax.IndentRules::new(inside=facts => {
    seen.push(facts.text.to_string())
    None
  })
  let state = @mode.start_state(
    @native_mode.mode(braces().with_indent_rules(rules).tokenizer()),
  )
  ignore(state.indent_decision("x", "  x", 4))
  ignore(state.indent_decision("x", "", 4))
  assert_eq(seen, ["  x", "x"])
}

///|
test "a line's indentation is measured over the whole line, tab stops included" {
  let mode = @native_mode.mode(
    braces().with_indent_rules(@syntax.IndentRules::new()).tokenizer(),
  )
  let state = @mode.start_state(mode)
  // A host hides the first character: the tab still stops at column 4, so
  // the line after the `{` goes to 6.
  let stream = @mode.StringStream::new(" \t{", tab_size=4)
  stream.line_start = 1
  stream.start = 1
  stream.pos = 1
  while !stream.eol() {
    ignore(state.token(stream))
    stream.start = stream.pos
  }
  assert_eq(state.indent_decision("", "", 4), Some(Column(6)))
}

///|
test "CSS: re-indenting, Enter and an electric brace" {
  let css = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(@native_mode.mode(@css.mode().tokenizer(), name="css"))
    doc
  }
  let doc = css(
    (
      #|@media screen {
      #|a {
      #|color: red;
      #|background:
      #|url(x.png);
      #|}
      #|}
    ),
  )
  inspect(
    indent_all(doc),
    content=(
      #|@media screen {
      #|  a {
      #|    color: red;
      #|    background:
      #|      url(x.png);
      #|  }
      #|}
    ),
  )
  let mode = doc.get_mode()
  // `{` and every closer, alone on a line, where CodeMirror 5 re-indents
  // on any `}`.
  assert_true(mode.electric_chars is None)
  let input = mode.electric_input.unwrap()
  assert_eq(["  {", "  }", "  )", "a {", "a }"].map(s => input.matches(s)), [
    true, true, true, false, false,
  ])
  // Enter between braces opens an indented line and dedents the brace.
  let doc = css("a {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 3))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="a {\n  \n}")
  // A `}` typed on an indented line dedents it.
  let doc = css("a {\n  b: c;\n  }")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, "}", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some("}"))
}

///|
test "Rust: re-indenting, Enter and an electric brace" {
  let rust = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(@native_mode.mode(@rust.mode().tokenizer(), name="rust"))
    doc
  }
  let doc = rust(
    (
      #|fn main() {
      #|let v = vec![
      #|1,
      #|];
      #|/* a {
      #|b */
      #|match v[0] {
      #|_ => {
      #|foo(|x| {
      #|x
      #|});
      #|}
      #|}
      #|let n = v
      #|.iter()
      #|.count();
      #|}
    ),
  )
  // A line inside a block comment keeps its whitespace.
  inspect(
    indent_all(doc),
    content=(
      #|fn main() {
      #|  let v = vec![
      #|    1,
      #|  ];
      #|  /* a {
      #|b */
      #|  match v[0] {
      #|    _ => {
      #|      foo(|x| {
      #|        x
      #|      });
      #|    }
      #|  }
      #|  let n = v
      #|    .iter()
      #|    .count();
      #|}
    ),
  )
  // Enter between braces opens an indented line and dedents the brace.
  let doc = rust("fn f() {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 8))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="fn f() {\n  \n}")
  // A closer, `{`, or a chain's `.` alone on its line is electric.
  let mode = doc.get_mode()
  assert_true(mode.electric_chars is None)
  let input = mode.electric_input.unwrap()
  assert_eq(["  }", "x }", "  )", "  .", "x."].map(s => input.matches(s)), [
    true, false, true, true, false,
  ])
  let doc = rust("fn f() {\n  x\n  }")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, "}", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some("}"))
  // A `.` starting a line carries a method chain on; a struct update's
  // `..` takes that back.
  let doc = rust("fn f() {\n  let n = v\n  .")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, ".", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some("    ."))
  let doc = rust("fn f() {\n  C {\n    a,\n      ..")
  doc.set_cursor(@selection.Pos::new(3, 8))
  @model.reindent_electric(doc, ".", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(3), Some("    .."))
}

///|
test "Go: re-indenting, Enter and electric input" {
  let go = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(@native_mode.mode(@go.mode().tokenizer(), name="go"))
    doc
  }
  let doc = go(
    (
      #|func f(a int,
      #|b int) {
      #|switch a {
      #|case 1:
      #|case 2:
      #|g(a,
      #|b)
      #|default:
      #|}
      #|}
    ),
  )
  // As gofmt: arguments one level in, `case` at its `switch`'s level and
  // its body one level in.
  inspect(
    indent_all(doc),
    content=(
      #|func f(a int,
      #|  b int) {
      #|  switch a {
      #|  case 1:
      #|  case 2:
      #|    g(a,
      #|      b)
      #|  default:
      #|  }
      #|}
    ),
  )
  let mode = doc.get_mode()
  assert_true(mode.electric_chars is None)
  let input = mode.electric_input.unwrap()
  assert_eq(
    ["  }", "  default:", "  case 1:", "  a)"].map(s => input.matches(s)),
    [true, true, true, false],
  )
  // Enter between braces opens an indented line and dedents the brace.
  let doc = go("func f() {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 10))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="func f() {\n  \n}")
  // A `)` typed on an indented line goes back under its opener's line.
  let doc = go("x := f(\n  a,\n  )")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, ")", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some(")"))
  // Inside a raw string the line is left alone.
  let doc = go("s := `a\n      b`")
  inspect(indent_all(doc), content="s := `a\n      b`")
}

///|
test "MoonBit: re-indenting, Enter and an electric brace" {
  let moonbit = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(@native_mode.mode(@moonbit.mode().tokenizer(), name="moonbit"))
    doc
  }
  let doc = moonbit(
    (
      #|fn f(x : Int) -> String {
      #|let doc =
      #|#|first {
      #|        #|  second (
      #|let v = match x {
      #|0 => 1
      #|n =>
      #|n * 2
      #|}
      #|if x > 0 &&
      #|x < 10 {
      #|println(doc)
      #|}
      #|let t = $|a \{x} {
      #|$|b
      #|t
      #|}
    ),
  )
  // Values and arm bodies on their own lines go one unit in, a `#|` block
  // moves as a whole with the text after its markers untouched, a
  // condition's `{` belongs to the `if`, and a `$|` line after a string
  // that starts after code goes at the statement's level.
  inspect(
    indent_all(doc),
    content=(
      #|fn f(x : Int) -> String {
      #|  let doc =
      #|    #|first {
      #|    #|  second (
      #|  let v = match x {
      #|    0 => 1
      #|    n =>
      #|      n * 2
      #|  }
      #|  if x > 0 &&
      #|    x < 10 {
      #|    println(doc)
      #|  }
      #|  let t = $|a \{x} {
      #|  $|b
      #|  t
      #|}
    ),
  )
  // Enter after a `#|` line continues the block.
  let doc = moonbit("fn f() {\n  let s =\n    #|a\n}")
  doc.replace_range("\n", @selection.Pos::new(2, 7))
  ignore(
    @model.indent_line(
      doc,
      3,
      Smart,
      indent_options,
      highlight_config(),
      aggressive=true,
    ),
  )
  assert_eq(doc.get_line(3), Some("    "))
  // A closer, `|>`, `.` or a multi-line string's marker alone on its line
  // is electric.
  let mode = doc.get_mode()
  assert_true(mode.electric_chars is None)
  let input = mode.electric_input.unwrap()
  assert_eq(
    ["  }", "  )", "  ]", "  |>", "  .", "  #|", "x }", "  })"].map(s => {
      input.matches(s)
    }),
    [true, true, true, true, true, true, false, false],
  )
  let doc = moonbit("fn f() {\n  x\n  }")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, "}", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some("}"))
}

///|
test "C: re-indenting, Enter and an electric case label" {
  let c = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(@native_mode.mode(@clike.mode(C).tokenizer(), name="c"))
    doc
  }
  let doc = c(
    (
      #|int main(void) {
      #|switch (x) {
      #|case 1:
      #|f(a,
      #|b);
      #|break;
      #|default:
      #|g();
      #|}
      #|/* kept
      #|      as is */
      #|return x
      #|+ 1;
      #|}
    ),
  )
  inspect(
    indent_all(doc),
    content=(
      #|int main(void) {
      #|  switch (x) {
      #|    case 1:
      #|      f(a,
      #|        b);
      #|      break;
      #|    default:
      #|      g();
      #|  }
      #|  /* kept
      #|      as is */
      #|  return x
      #|    + 1;
      #|}
    ),
  )
  let mode = doc.get_mode()
  assert_true(mode.electric_chars is None)
  // Enter between braces opens an indented line and dedents the brace.
  let doc = c("int f() {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 9))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="int f() {\n  \n}")
  // Typing the `:` of a `case` label dedents it from the case body.
  let doc = c(
    "void f() {\n  switch (x) {\n    case 1:\n      g();\n      case 2:",
  )
  doc.set_cursor(@selection.Pos::new(4, 13))
  @model.reindent_electric(doc, ":", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(4), Some("    case 2:"))
}

///|
test "JavaScript: re-indenting, Enter and electric input" {
  let js = text => {
    let doc = @model.Doc::new(text)
    doc.set_mode(
      @native_mode.mode(@javascript.mode().tokenizer(), name="javascript"),
    )
    doc
  }
  let doc = js(
    (
      #|function f(a,
      #|b) {
      #|const x = 1,
      #|y = 2;
      #|switch (a) {
      #|case 1:
      #|g(x,
      #|y);
      #|break;
      #|default:
      #|h();
      #|}
      #|const s = `kept
      #|      as is`;
      #|return a
      #|+ b;
      #|}
    ),
  )
  inspect(
    indent_all(doc),
    content=(
      #|function f(a,
      #|  b) {
      #|  const x = 1,
      #|  y = 2;
      #|  switch (a) {
      #|    case 1:
      #|      g(x,
      #|        y);
      #|      break;
      #|    default:
      #|      h();
      #|  }
      #|  const s = `kept
      #|      as is`;
      #|  return a
      #|    + b;
      #|}
    ),
  )
  let mode = doc.get_mode()
  assert_true(mode.electric_chars is None)
  // Enter between braces opens an indented line and dedents the brace.
  let doc = js("if (x) {}")
  doc.replace_range("\n\n", @selection.Pos::new(0, 8))
  for n in [1, 2] {
    ignore(
      @model.indent_line(
        doc,
        n,
        Smart,
        indent_options,
        highlight_config(),
        aggressive=true,
      ),
    )
  }
  inspect(doc.get_value(), content="if (x) {\n  \n}")
  // Typing the `:` of a `case` label dedents it from the case body.
  let doc = js("switch (x) {\n  case 1:\n    g();\n    case 2:")
  doc.set_cursor(@selection.Pos::new(3, 11))
  @model.reindent_electric(doc, ":", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(3), Some("  case 2:"))
  // Typing a closing brace dedents it.
  let doc = js("if (x) {\n  g();\n  }")
  doc.set_cursor(@selection.Pos::new(2, 3))
  @model.reindent_electric(doc, "}", indent_options, () => highlight_config(), _ => {
    ()
  })
  assert_eq(doc.get_line(2), Some("}"))
}
