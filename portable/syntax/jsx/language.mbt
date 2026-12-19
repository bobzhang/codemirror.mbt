///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("jsx", build=_ => mode().tokenizer()),
    @syntax.Language::new("tsx", build=_ => mode(typescript=true).tokenizer()),
  ]
}
