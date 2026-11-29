///|
fn tokens(s : @puppet.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Puppet class declarations, attribute tags, resources and function calls" {
  let s = @puppet.State::new()
  assert_eq(tokens(s, "class my::pkg {"), [
    ("class", Some("keyword")),
    (" ", None),
    ("my::pkg ", Some("def")),
    ("{", Some("bracket")),
  ])
  assert_eq(tokens(s, "ensure => present"), [
    ("ensure", Some("tag")),
    (" ", None),
    ("=>", Some("operator")),
    (" ", None),
    ("present", Some("atom")),
  ])
  assert_eq(tokens(s, "@@user {"), [
    ("@@", Some("special")),
    ("user", Some("builtin")),
    (" ", None),
    ("{", Some("bracket")),
  ])
  assert_eq(tokens(s, "𠮷f("), [
    ("𠮷", None),
    ("f", Some("def")),
    ("(", None),
  ])
}

///|
test "Puppet variables, namespaces and interpolation retain quote state" {
  let s = @puppet.State::new()
  assert_eq(tokens(s, "$ns::Value ${::foo} $abcD::y $::bad::1"), [
    ("$ns::Value", Some("variable")),
    (" ", None),
    ("${::foo}", Some("variable")),
    (" ", None),
    ("$abcD", Some("variable")),
    (":", None),
    (":y", None),
    (" ", None),
    ("$::bad::1", Some("variable")),
  ])
  assert_eq(tokens(s, "\"hello $x"), [
    ("\"hello ", Some("string")),
    ("$x", Some("variable-2")),
  ])
  assert_eq(tokens(s, " world\""), [(" ", None), ("world\"", Some("string"))])
  assert_eq(@puppet.tokenize("😀\r\n").length(), 2)
}
