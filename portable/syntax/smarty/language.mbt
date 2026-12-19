///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [@syntax.Language::new("smarty", build=resolve => mode(resolve~).tokenizer())]
}
