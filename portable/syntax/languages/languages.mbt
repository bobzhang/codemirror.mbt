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
    "asn1" | "asn.1" => Some("asn1")
    "dtd" => Some("dtd")
    "ebnf" => Some("ebnf")
    "pegjs" | "peggy" => Some("pegjs")
    "idl" => Some("idl")
    "webidl" | "web-idl" => Some("webidl")
    "ttcn" | "ttcn3" | "ttcnpp" => Some("ttcn")
    "ttcn-cfg" => Some("ttcn-cfg")
    "mscgen" | "msc" => Some("mscgen")
    "xu" => Some("xu")
    "msgenny" => Some("msgenny")
    "tiddlywiki" => Some("tiddlywiki")
    "tiki" | "tikiwiki" => Some("tiki")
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
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    "gfm" => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
    "asn1" => @asn1.tokenizer
    "dtd" => @dtd.tokenizer
    "ebnf" => @ebnf.tokenizer
    "pegjs" => @pegjs.mode(resolve=tokenizer).tokenizer()
    "idl" => @idl.tokenizer
    "webidl" => @webidl.tokenizer
    "ttcn" => @ttcn.tokenizer
    "ttcn-cfg" => @ttcn_cfg.tokenizer
    "mscgen" => @mscgen.tokenizer
    "xu" => @mscgen.mode(dialect=Xu).tokenizer()
    "msgenny" => @mscgen.mode(dialect=Msgenny).tokenizer()
    "tiddlywiki" => @tiddlywiki.tokenizer
    _ => @tiki.tokenizer
  }
  built[key] = tokenizer
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "asn1", "asn.1", "dtd", "ebnf", "pegjs",
  "peggy", "idl", "webidl", "web-idl", "ttcn", "ttcn3", "ttcnpp", "ttcn-cfg", "mscgen",
  "msc", "xu", "msgenny", "tiddlywiki", "tiki", "tikiwiki",
]
