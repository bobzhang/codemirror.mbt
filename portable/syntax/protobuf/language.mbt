///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("protobuf", aliases=["proto"], build=_ => {
      mode().tokenizer()
    }),
  ]
}
