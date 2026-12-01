///|
/// The portable line-class helpers agree with the JavaScript regexp versions
/// for ordinary class names (they differ only for names with regexp syntax).
test "portable line-class helpers match JavaScript" {
  let lists = [
    "", "a", "a b", "b a", "a  b", " a", "a ", "ab a", "a ab", "x a y", "a a", "aa",
    "a\tb", "c b a", "foo bar-baz", "bar-baz foo", "bar baz",
  ]
  let names = ["a", "b", "ab", "foo", "bar-baz", "bar", "x"]
  for classes in lists {
    for cls in names {
      assert_eq(
        line_class_has_portable(classes, cls),
        line_class_has(classes, cls),
      )
      assert_eq(
        line_class_remove_portable(classes, cls),
        line_class_remove(classes, cls),
      )
    }
  }
}
