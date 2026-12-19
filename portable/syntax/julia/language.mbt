///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("julia", aliases=["jl"], build=_ => mode().tokenizer()),
  ]
}
