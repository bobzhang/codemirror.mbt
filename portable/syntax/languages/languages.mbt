///|
fn canonical(name : String) -> String? {
  match name.to_lower() {
    "moonbit" | "mbt" => Some("moonbit")
    "markdown" | "md" => Some("markdown")
    "gfm" => Some("gfm")
    "haskell" | "hs" => Some("haskell")
    "haskell-literate" | "lhs" => Some("haskell-literate")
    "elm" => Some("elm")
    "ocaml" | "mllike" | "ml" => Some("ocaml")
    "fsharp" | "f#" => Some("fsharp")
    "sml" => Some("sml")
    "erlang" | "erl" => Some("erlang")
    "clojure" | "clj" | "cljs" | "cljc" | "edn" => Some("clojure")
    "scheme" | "scm" => Some("scheme")
    "commonlisp" | "common-lisp" | "lisp" | "cl" => Some("commonlisp")
    "julia" | "jl" => Some("julia")
    "r" | "rscript" => Some("r")
    _ => None
  }
}

///|
/// A new tokenizer for a language name or alias, ASCII case-insensitive, or
/// `None` for a language without a native mode yet. Markdown fences and
/// MoonBit's `// language` blocks resolve their languages here too.
///
/// Each call builds a new tokenizer with its own table of interned states,
/// and the languages it embeds are built for it alone. Give each document
/// its own tokenizer and drop it with the document, so the states a
/// document produced do not outlive it.
pub fn tokenizer(name : String) -> @syntax.Tokenizer? {
  guard canonical(name) is Some(key) else { return None }
  let tokenizer = match key {
    "moonbit" => @moonbit.mode(resolve=tokenizer).tokenizer()
    "haskell" => @haskell.mode().tokenizer()
    "haskell-literate" => @haskell_literate.mode().tokenizer()
    "elm" => @elm.mode().tokenizer()
    "ocaml" => @mllike.mode().tokenizer()
    "fsharp" => @mllike.mode(dialect=FSharp).tokenizer()
    "sml" => @mllike.mode(dialect=SML).tokenizer()
    "erlang" => @erlang.mode().tokenizer()
    "clojure" => @clojure.mode().tokenizer()
    "scheme" => @scheme.mode().tokenizer()
    "commonlisp" => @commonlisp.mode().tokenizer()
    "julia" => @julia.mode().tokenizer()
    "r" => @r.mode().tokenizer()
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "haskell", "hs", "haskell-literate",
  "lhs", "elm", "ocaml", "mllike", "ml", "fsharp", "f#", "sml", "erlang", "erl",
  "clojure", "clj", "cljs", "cljc", "edn", "scheme", "scm", "commonlisp", "common-lisp",
  "lisp", "cl", "julia", "jl", "r", "rscript",
]
