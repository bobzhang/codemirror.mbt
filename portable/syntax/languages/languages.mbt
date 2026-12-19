///|
/// Tokenizers built so far, by canonical name. Each language is built once,
/// so a fence that names it shares its interned states.
let built : Map[String, @syntax.Tokenizer] = Map([])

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
/// The tokenizer for a language name or alias, ASCII case-insensitive, or
/// `None` for a language without a native mode yet. Markdown fences resolve
/// their languages here too.
pub fn tokenizer(name : String) -> @syntax.Tokenizer? {
  guard canonical(name) is Some(key) else { return None }
  if built.get(key) is Some(tokenizer) {
    return Some(tokenizer)
  }
  let tokenizer = match key {
    "moonbit" => @moonbit.tokenizer
    "haskell" => @haskell.tokenizer
    "haskell-literate" => @haskell_literate.tokenizer
    "elm" => @elm.tokenizer
    "ocaml" => @mllike.tokenizer
    "fsharp" => @mllike.mode(dialect=FSharp).tokenizer()
    "sml" => @mllike.mode(dialect=SML).tokenizer()
    "erlang" => @erlang.tokenizer
    "clojure" => @clojure.tokenizer
    "scheme" => @scheme.tokenizer
    "commonlisp" => @commonlisp.tokenizer
    "julia" => @julia.tokenizer
    "r" => @r.tokenizer
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  built[key] = tokenizer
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
