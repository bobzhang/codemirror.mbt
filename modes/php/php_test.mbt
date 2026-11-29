///|
fn words(s : @php.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "PHP embedded in a multiline HTML attribute resumes the same quote" {
  let s = @php.State::new()
  assert_eq(words(s, "<a title=\"a<?php"), [
    ("<", Some("tag bracket")),
    ("a", Some("tag")),
    (" ", None),
    ("title", Some("attribute")),
    ("=", None),
    ("\"a", Some("string")),
    ("<?php", Some("meta")),
  ])
  assert_eq(s.indent("$x"), Some(10))
  assert_eq(words(s, "$x ?>b\">😀</a>"), [
    ("$x", Some("variable-2")),
    (" ", None),
    ("?>", Some("meta")),
    ("b\"", Some("string")),
    (">", Some("tag bracket")),
    ("😀", None),
    ("</", Some("tag bracket")),
    ("a", Some("tag")),
    (">", Some("tag bracket")),
  ])
}

///|
test "PHP open documents retain nested state while crossing into HTML" {
  let s = @php.State::new(start_open=true)
  let tokens = words(s, "if ($x) { ?>a<?php echo \"?>\";")
  assert_eq(tokens[8], ("?>", Some("meta")))
  assert_eq(tokens[10], ("<?php", Some("meta")))
  assert_eq(tokens[15], ("?>\"", Some("string")))
  assert_eq(s.indent("}"), Some(8))
  assert_eq(words(s, "} ?>z"), [
    ("}", None),
    (" ", None),
    ("?>", Some("meta")),
    ("z", None),
  ])
}

///|
test "PHP can start inside an HTMLMixed script token or end inside a line comment" {
  let s = @php.State::new()
  let ts = words(s, "<script>const s = \"<?php echo 2;?>\";</script>")
  assert_eq(ts[3], ("const", Some("keyword")))
  assert_eq(ts[10], ("<?php", Some("meta")))
  assert_eq(ts[16], ("?>", Some("meta")))
  assert_eq(ts[17], ("\"", Some("string")))
  assert_eq(words(s, "a<?=1?>b<?php // X ?>c"), [
    ("a", None),
    ("<?", Some("meta")),
    ("=", Some("operator")),
    ("1", Some("number")),
    ("?>", Some("meta")),
    ("b", None),
    ("<?php", Some("meta")),
    (" ", None),
    ("// X ", Some("comment")),
    ("?>", Some("meta")),
    ("c", None),
  ])
  assert_eq(@php.tokenize("a\r\n").length(), 2)
}

///|
test "apparent HTML closing tags inside PHP leave embedded CSS and JS ready to resume" {
  let css = words(
    @php.State::new(),
    "<style>/*<?php $end='</style>'; echo '*/'; ?>a{color:red}</style>",
  )
  assert_true(css.contains(("a", Some("tag"))))
  assert_true(css.contains(("color", Some("property"))))
  let js = words(
    @php.State::new(),
    "<script>`<?php $end='</script>'; echo '`'; ?>alert(1)</script>",
  )
  assert_true(js.contains(("alert", Some("variable"))))
  let s = @php.State::new()
  ignore(words(s, "<script>"))
  ignore(words(s, "const result ="))
  let inline = words(s, "/* x => */<?php echo 0; ?>   y;<?php echo 1; ?>")
  assert_true(inline.contains(("y", Some("variable"))))
}

///|
test "PHP style siblings keep an unquoted CSS URL open through an island" {
  let s = @php.State::new()
  ignore(s.tokenize_line("<?php $end = ')'; ?>"))
  let rule = "<style>a{background:url(x<?= $end ?>}</style>"
  let tokens = words(s, rule.repeat(256))
  assert_eq(tokens.filter(t => t == ("$end", Some("variable-2"))).length(), 256)
  assert_eq(
    tokens.filter(t => t == ("background", Some("property"))).length(),
    256,
  )
  assert_true(words(s, "<p>after</p>").contains(("p", Some("tag"))))
}

///|
test "PHP islands close CSS URLs and JavaScript comments across sibling elements" {
  for
    (setup, source) in [
      (
        "<?php $end = ')'; ?>", "<style>a{background:url(x\\)<?= $end ?>}</style>",
      ),
      ("<?php $end = '*/'; ?>", "<script>/*<?= $end ?></script>"),
    ] {
    let s = @php.State::new()
    ignore(s.tokenize_line(setup))
    let tokens = words(s, source.repeat(256))
    assert_eq(
      tokens.filter(t => t == ("$end", Some("variable-2"))).length(),
      256,
    )
    assert_true(words(s, "<p>after</p>").contains(("p", Some("tag"))))
  }
}
