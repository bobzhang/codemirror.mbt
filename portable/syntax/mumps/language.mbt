///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "mumps", aliases: ["m"], build: _ => mode().tokenizer(), }]
}
