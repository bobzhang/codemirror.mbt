///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("octave", aliases=["matlab"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
