///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [{ name: "vhdl", aliases: ["vhd"], build: _ => mode().tokenizer(), }]
}
