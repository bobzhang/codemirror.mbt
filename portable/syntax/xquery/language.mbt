///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "xquery", aliases: ["xq", "xqy"], build: _ => mode().tokenizer(), }]
}
