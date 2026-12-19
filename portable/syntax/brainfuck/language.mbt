///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("brainfuck", aliases=["bf"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
