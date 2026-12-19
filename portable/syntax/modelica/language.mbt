///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "modelica", aliases: ["mo"], build: _ => mode().tokenizer(), }]
}
