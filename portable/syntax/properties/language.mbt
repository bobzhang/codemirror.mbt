///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("properties", aliases=["ini"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
