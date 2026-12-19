///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("z80", build=_ => mode().tokenizer()),
    @syntax.Language::new("ez80", build=_ => mode(ez80=true).tokenizer()),
  ]
}
