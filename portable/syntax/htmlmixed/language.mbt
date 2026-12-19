///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("htmlmixed", build=resolve => {
      mode(resolve~).tokenizer()
    }),
  ]
}
