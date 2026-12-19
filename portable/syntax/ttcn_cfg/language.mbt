///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "ttcn-cfg", aliases: [], build: _ => mode().tokenizer(), }]
}
