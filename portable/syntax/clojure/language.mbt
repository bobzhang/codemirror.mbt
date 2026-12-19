///|
/// The languages this package highlights, for a `@syntax.Registry`.
pub fn languages() -> Array[@syntax.Language] {
  [
    {
      name: "clojure",
      aliases: ["clj", "cljs", "cljc", "edn"],
      build: _ => mode().tokenizer(),
    },
  ]
}
