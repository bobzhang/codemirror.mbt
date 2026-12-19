///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [@syntax.Language::new("sas", build=_ => mode().tokenizer())]
}
