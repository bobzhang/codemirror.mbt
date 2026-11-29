///|
fn tokens(state : @rpm.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "spec headers, sections, variable forms and macro arguments" {
  let state = @rpm.State::new()
  assert_eq(tokens(state, "Name(x): $RPM"), [
    ("Name(x):", Some("header")),
    (" ", None),
    ("$RPM", Some("def")),
  ])
  assert_eq(tokens(state, "%preinstallX"), [
    ("%preinstall", Some("atom")),
    ("X", None),
  ])
  assert_eq(tokens(state, "%attr(0755,"), [
    ("%attr(", Some("keyword")),
    ("0755", Some("number")),
    (",", None),
  ])
  assert_eq(tokens(state, "12) ${root} %{?with-a:! x} #𐐀"), [
    ("12", Some("number")),
    (")", Some("keyword")),
    (" ", None),
    ("${root}", Some("def")),
    (" ", None),
    ("%{?with-a:! x}", Some("def")),
    (" ", None),
    ("#𐐀", Some("comment")),
  ])
}

///|
test "control flow crosses lines until an architecture or conditional macro reaches EOL" {
  let state = @rpm.State::new()
  assert_eq(tokens(state, "%ifnarch 2"), [
    ("%ifnarch", Some("keyword")),
    (" ", None),
    ("2", Some("number")),
  ])
  assert_eq(tokens(state, ">= 23 x86_64"), [
    (">=", Some("operator")),
    (" ", None),
    ("23", Some("number")),
    (" ", None),
    ("x86_64", Some("number")),
  ])
  assert_eq(tokens(state, "<= 12"), [
    ("<", None),
    ("=", None),
    (" ", None),
    ("1", None),
    ("2", None),
  ])
  assert_eq(tokens(state, "%if 9 %{name}"), [
    ("%if", Some("keyword")),
    (" ", None),
    ("9", Some("number")),
    (" ", None),
    ("%{name}", Some("def")),
  ])
  assert_eq(tokens(state, "!"), [("!", None)])
  assert_eq(
    state.tokenize_line("𐐀#😀").map(t => (t.start, t.end, t.style)),
    [(0, 2, None), (2, 5, Some("comment"))],
  )
}

///|
test "change log separators, date headers and email addresses" {
  let state = @rpm.State::new(format=Changes)
  assert_eq(tokens(state, "----"), [("----", Some("tag"))])
  assert_eq(tokens(state, "Fri May  7 12:34:56 CEST 2021 - a+b@c.de"), [
    ("Fri May  7 12:34:56 CEST 2021 - ", Some("tag")),
    ("a+b@c.de", Some("string")),
  ])
  assert_eq(tokens(state, "😀a@b x@"), [
    ("😀", None),
    ("a@b", Some("string")),
    (" ", None),
    ("x", None),
    ("@", None),
  ])
  assert_eq(
    @rpm.tokenize("---\r\n\r", format=Changes).map(line => line.length()),
    [1, 0, 0],
  )
}

///|
test "failed local parts form one unstyled span and do not affect later addresses" {
  let state = @rpm.State::new(format=Changes)
  let run = "x".repeat(5000)
  let tokens = state.tokenize_line(run + "@ " + run + "@d")
  assert_eq(tokens.length(), 4)
  assert_eq(tokens[0].end, run.length())
  assert_eq(tokens[0].style, None)
  assert_eq(tokens[3].style, Some("string"))
  assert_eq(state.tokenize_line(run + "@d")[0].style, Some("string"))
}
