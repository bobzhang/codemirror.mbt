///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("smalltalk", aliases=["st"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
