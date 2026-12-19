///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "protobuf", aliases: ["proto"], build: _ => mode().tokenizer(), }]
}
