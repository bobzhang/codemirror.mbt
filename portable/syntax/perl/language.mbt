///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("perl", aliases=["pl", "pm"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
