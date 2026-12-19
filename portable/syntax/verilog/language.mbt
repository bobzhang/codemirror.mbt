///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("verilog", aliases=["v"], build=_ => {
      mode().tokenizer()
    }),
    @syntax.Language::new("systemverilog", aliases=["sv"], build=_ => {
      mode(systemverilog=true).tokenizer()
    }),
  ]
}
