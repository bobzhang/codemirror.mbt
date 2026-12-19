///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "asn1", aliases: ["asn.1"], build: _ => mode().tokenizer(), }]
}
