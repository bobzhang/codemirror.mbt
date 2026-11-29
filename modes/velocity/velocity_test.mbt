///|
fn words(s : @velocity.State, text : String) -> Array[(String, String?)] {
  s.tokenize_line(text).map(t => (text[t.start:t.end].to_owned(), t.style))
}

///|
test "Velocity directives, interpolated parameters and special variables" {
  let s = @velocity.State::new()
  assert_eq(words(s, "#set(\"xy $a  z\")"), [
    ("#set", Some("keyword")),
    ("(", None),
    ("\"xy ", Some("string")),
    ("$a", Some("builtin")),
    ("  ", None),
    ("z", Some("string")),
    ("\"", Some("string")),
    (")", None),
  ])
  assert_eq(words(s, "$foreach.count #My(a) #IF(x)"), [
    ("$foreach.count", Some("keyword")),
    (" ", None),
    ("#My", Some("keyword")),
    ("(", None),
    ("a", None),
    (")", None),
    (" ", None),
    ("#IF", None),
    ("(", None),
    ("x", None),
    (")", None),
  ])
}

///|
test "Velocity literal blocks, block comments and method calls" {
  let s = @velocity.State::new()
  assert_eq(words(s, "# [ [ x"), [("# [ [ x", Some("meta"))])
  assert_eq(words(s, "] ] # done"), [
    ("] ] #", Some("meta")),
    (" ", None),
    ("done", None),
  ])
  assert_eq(words(s, "#* note"), [("#* note", Some("comment"))])
  assert_eq(words(s, ""), [])
  assert_eq(words(s, "end *# $x().call"), [
    ("end *#", Some("comment")),
    (" ", None),
    ("$x", Some("builtin")),
    ("(", None),
    (")", None),
    (".", None),
    ("call", Some("builtin")),
  ])
}

///|
test "Velocity scalar boundaries retain following ASCII and multiline string state" {
  let s = @velocity.State::new()
  assert_eq(words(s, "😀foo$bar #if('abc\\"), [
    ("😀", None),
    ("foo$bar", None),
    (" ", None),
    ("#if", Some("keyword")),
    ("(", None),
    ("'abc\\", Some("string")),
  ])
  assert_eq(words(s, "end')"), [("end'", Some("string")), (")", None)])
  assert_eq(@velocity.tokenize("x\r\n").length(), 2)
}
