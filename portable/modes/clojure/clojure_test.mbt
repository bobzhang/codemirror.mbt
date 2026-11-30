///|
fn tokens(s : @clojure.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Clojure numerics and qualified symbols" {
  let s = @clojure.State::new()
  assert_eq(tokens(s, "1/2 16rFF -2.5e-2 0xAf 2N 3M 123' /9 /foo :ns/😀"), [
    ("1/2", Some("number")),
    (" ", None),
    ("16rFF", Some("number")),
    (" ", None),
    ("-2.5e-2", Some("number")),
    (" ", None),
    ("0xAf", Some("number")),
    (" ", None),
    ("2N", Some("number")),
    (" ", None),
    ("3M", Some("number")),
    (" ", None),
    ("123", Some("number")),
    ("'", Some("meta")),
    (" ", None),
    ("/9", Some("error")),
    (" ", None),
    ("/foo", Some("variable")),
    (" ", None),
    (":ns/😀", Some("atom")),
  ])
  assert_eq(tokens(s, "\\space \\o123 \\u03BB \\x0001 \\😀 \\)"), [
    ("\\space", Some("string-2")),
    (" ", None),
    ("\\o123", Some("string-2")),
    (" ", None),
    ("\\u03BB", Some("string-2")),
    (" ", None),
    ("\\x0001", Some("string-2")),
    (" ", None),
    ("\\😀", Some("error")),
    (" ", None),
    ("\\)", Some("string-2")),
  ])
}

///|
test "block comments hand the closing bracket to the base scanner" {
  let s = @clojure.State::new(indent_unit=3)
  assert_eq(tokens(s, "\t(defn f"), [
    ("\t", None),
    ("(", Some("bracket")),
    ("defn", Some("keyword")),
    (" ", None),
    ("f", Some("variable")),
  ])
  assert_eq(s.indentation(), 7)
  assert_eq(tokens(s, "(comment (😀)"), [
    ("(", Some("bracket")),
    ("comment (😀)", Some("comment")),
  ])
  assert_eq(tokens(s, "):done"), [
    (")", Some("bracket")),
    (":done", Some("atom")),
  ])
  assert_eq(s.indentation(), 7)
  assert_eq(tokens(s, "\"a\\\"😀"), [("\"a\\\"😀", Some("string"))])
  assert_eq(tokens(s, "z\")"), [("z\"", Some("string")), (")", Some("bracket"))])
  assert_eq(s.indentation(), 0)
  assert_eq(@clojure.tokenize("😀\r\n").length(), 2)
}
