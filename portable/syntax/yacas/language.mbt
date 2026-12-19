///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "yacas", aliases: ["ys"], build: _ => mode().tokenizer(), }]
}
