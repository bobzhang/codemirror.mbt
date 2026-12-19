///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("python", aliases=["py", "python3", "py3"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
