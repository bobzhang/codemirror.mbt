///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("asciiarmor", aliases=["pgp"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
