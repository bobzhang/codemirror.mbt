///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("cobol", aliases=["cbl", "cob"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
