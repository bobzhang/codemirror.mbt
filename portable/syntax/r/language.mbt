///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "r", aliases: ["rscript"], build: _ => mode().tokenizer(), }]
}
