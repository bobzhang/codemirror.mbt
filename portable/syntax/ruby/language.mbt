///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [@syntax.Language::new("ruby", aliases=["rb"], build=_ => mode().tokenizer())]
}
