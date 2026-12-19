///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "erlang", aliases: ["erl"], build: _ => mode().tokenizer(), }]
}
