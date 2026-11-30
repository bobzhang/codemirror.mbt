///|
fn first(st : @commonlisp.State, line : String) -> (String, String?) {
  let t = st.tokenize_line(line)[0]
  (line[t.start:t.end].to_owned(), t.style)
}

///|
test "ordered numbers and reader macros retain their original boundaries" {
  for
    (line, word, k) in [
      ("12.34", "12", "number"),
      ("12/5", "12", "number"),
      ("-.2d-3", "-.2d-3", "number"),
      ("#x-faZ", "#x-fa", "number"),
      ("#xFe", "#x", "error"),
      ("#b012", "#b01", "number"),
      ("#23#", "#23#", ""),
      ("#:long-name", "#:long-name", "meta"),
      ("#\\Space", "#\\Space", "string-2"),
      ("|a b|", "|a b|", "symbol"),
      ("|unterminated", "|unterminated", "error"),
      ("foo\\ bar", "foo\\ bar", "variable"),
    ] {
    assert_eq(
      first(@commonlisp.State::new(), line),
      (word, if k == "" { None } else { Some(k) }),
    )
  }
}

///|
test "special forms, shared word prefixes and tab-expanded indentation" {
  let st = @commonlisp.State::new(indent_unit=3)
  assert_eq(
    st.tokenize_line("\t(with-open-file", tab_size=4)[2].style,
    Some("keyword"),
  )
  assert_eq(st.indent(), 7)
  assert_eq(st.tokenize_line("(lett)")[1].style, Some("keyword"))
  assert_eq(st.tokenize_line("(let*)")[1].style, Some("variable"))
  assert_eq(st.tokenize_line("(:arg &key nil t)")[1].style, Some("atom"))
}

///|
test "multiline strings and comments and whole-scalar symbol ranges" {
  let st = @commonlisp.State::new()
  assert_eq(first(st, "#| \"quoted"), ("#| \"quoted", Some("comment")))
  assert_eq(first(st, "end|# a"), ("end|#", Some("comment")))
  assert_eq(first(st, "\"open"), ("\"open", Some("string")))
  assert_eq(first(st, "😀\" x"), ("😀\"", Some("string")))
  assert_eq(first(st, "😀)"), ("😀", Some("variable")))
  assert_eq(@commonlisp.tokenize("a\r\n\r").length(), 3)
}

///|
test "editor copies share indentation for an already open list" {
  let original = @commonlisp.State::new(indent_unit=4)
  ignore(original.tokenize_line("("))
  let copy = original.copy()
  assert_eq(original.indent(), 1)
  ignore(copy.read_code_unit("(defun", 1, start=1, origin=0, column=() => 1))
  assert_eq(copy.indent(), 4)
  assert_eq(original.indent(), 4)
}
