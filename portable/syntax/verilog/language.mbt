///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    { name: "verilog", aliases: ["v"], build: _ => mode().tokenizer(), },
    {
      name: "systemverilog",
      aliases: ["sv"],
      build: _ => mode(systemverilog=true).tokenizer(),
    },
  ]
}
