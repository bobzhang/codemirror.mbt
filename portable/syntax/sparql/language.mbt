///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "sparql", aliases: ["rq"], build: _ => mode().tokenizer(), }]
}
