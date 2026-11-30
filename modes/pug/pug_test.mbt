///|
fn style_at(spans : Array[@tokenizer.Span], at : Int32) -> String? {
  for span in spans {
    if span.start <= at && at < span.end {
      return span.style
    }
  }
  None
}

///|
test "a complete JavaScript value lets Pug read the next attribute" {
  for
    value in [
      "left + right", "flag ? yes : no", "import(\"x\")", "/\\p{Script=Greek}/u",
      "`hi ${name}`", "\"🌍\"", "fn({ a: [1, 2] })", "{'is-active': ok, \"aria-hidden\": flag}",
      "{1234: name}", "{get title() {return 1}}", "{set title(x) {this.value=x}}",
      "{async load() {return 1}}", "{async: 1, get: x, set: y}", "{async(){return 1}}",
      "obj.async", "obj?.get", "obj.set", "{async [name](){return 1}}", "{async *items(){yield 1}}",
      "{*items(){}}", "{get [name]() {return 1}}", "{set [name](x) {}}", "{async(){}, get name(){return 1}}",
      "{get 'some-key'(){return 1}}",
    ] {
    let before = "div(a=" + value + " "
    let line = before + "next=done)"
    let spans = @pug.tokenize(line)[0]
    assert_eq(style_at(spans, before.length()), Some("attribute"), msg=line)
    assert_eq(style_at(spans, before.length() + 5), Some("variable"), msg=line)
  }
  let spans = @pug.tokenize("div(a=left + right next=done)")[0]
  assert_eq(style_at(spans, "div(a=left + ".length()), Some("variable"))
}

///|
test "embedded JavaScript shares state across indented physical lines" {
  let state = @pug.State::new()
  ignore(state.tokenize_line("script."))
  let first = state.tokenize_line("  /* unfinished")
  assert_eq(style_at(first, 4), Some("comment"))
  let next = state.tokenize_line("  done */ const n = 2")
  assert_eq(style_at(next, 2), Some("comment"))
  assert_eq(style_at(next, "  done */ ".length()), Some("keyword"))
  assert_eq(style_at(state.tokenize_line("p Hello"), 0), Some("tag"))
}

///|
test "a custom filter sees the physical line and UTF-16 content offset" {
  let seen = []
  let state = @pug.State::new(resolve_filter=name => {
    guard name == "custom" else { return None }
    Some(
      @pug.Filter::new((line, _) => {
        seen.push((line.text, line.start))
        (_, _) => (line.text.length(), Some("custom"))
      }),
    )
  })
  ignore(state.tokenize_line(":custom"))
  let tokens = state.tokenize_line("\t😀", tab_size=4)
  assert_eq(seen, [("\t😀", 1)])
  assert_eq(tokens.length(), 1)
  assert_eq(
    (tokens[0].start, tokens[0].end, tokens[0].style),
    (0, 3, Some("custom")),
  )
  assert_eq(style_at(state.tokenize_line("p"), 0), Some("tag"))
}

///|
test "a Markdown filter sees the following physical line for a SETEXT heading" {
  let source = ":markdown\n  Title\n  -----\np done"
  let doc = @pug.tokenize(source)
  assert_eq(style_at(doc[1], 2), Some("header header-2"))
  let state = @pug.State::new()
  ignore(state.tokenize_line(":markdown", next_line="  Title"))
  assert_eq(state.tokenize_line("  Title", next_line="  -----"), doc[1])
  let paragraph = @pug.tokenize(":markdown\n  Title\n  text")
  assert_eq(style_at(paragraph[1], 2), None)
}

///|
test "script type attribute names follow ECMAScript whitespace" {
  for space in ["\u{00a0}", "\u{000c}", "\u{feff}", "\u{2003}"] {
    let doc = @pug.tokenize(
      "script(" + space + "TyPe" + space + "='text/plain').\n  const n = 2",
    )
    assert_eq(style_at(doc[1], 2), Some("string"))
  }
  let doc = @pug.tokenize("script(\u{0085}type='text/plain').\n  const n = 2")
  assert_eq(style_at(doc[1], 2), Some("keyword"))
}
