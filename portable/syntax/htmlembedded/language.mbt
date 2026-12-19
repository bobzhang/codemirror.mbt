///|
/// The languages this package highlights, for a `@syntax.Registry`:
/// templates whose `<% %>` blocks are plain text, JavaScript (EJS), Ruby
/// (ERB), Java (JSP) or C# (ASP.NET).
pub fn languages() -> Array[@syntax.Language] {
  [
    @syntax.Language::new("htmlembedded", build=resolve => {
      mode(resolve~).tokenizer()
    }),
    @syntax.Language::new("ejs", build=resolve => {
      mode(script="javascript", resolve~).tokenizer()
    }),
    @syntax.Language::new("erb", build=resolve => {
      mode(script="ruby", resolve~).tokenizer()
    }),
    @syntax.Language::new("jsp", build=resolve => {
      mode(script="java", resolve~).tokenizer()
    }),
    @syntax.Language::new("aspx", aliases=["asp"], build=resolve => {
      mode(script="csharp", resolve~).tokenizer()
    }),
  ]
}
