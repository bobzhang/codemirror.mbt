///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("tiki", aliases=["tikiwiki"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
