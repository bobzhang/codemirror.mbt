///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("vhdl", aliases=["vhd"], build=_ => mode().tokenizer()),
  ]
}
