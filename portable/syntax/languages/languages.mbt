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
    "markdown" => @markdown.mode(resolve=tokenizer).tokenizer()
    "asn1" => @asn1.mode().tokenizer()
    "dtd" => @dtd.mode().tokenizer()
    "ebnf" => @ebnf.mode().tokenizer()
    "pegjs" => @pegjs.mode(resolve=tokenizer).tokenizer()
    "idl" => @idl.mode().tokenizer()
    "webidl" => @webidl.mode().tokenizer()
    "ttcn" => @ttcn.mode().tokenizer()
    "ttcn-cfg" => @ttcn_cfg.mode().tokenizer()
    "mscgen" => @mscgen.mode().tokenizer()
    "xu" => @mscgen.mode(dialect=Xu).tokenizer()
    "msgenny" => @mscgen.mode(dialect=Msgenny).tokenizer()
    "tiddlywiki" => @tiddlywiki.mode().tokenizer()
    "tiki" => @tiki.mode().tokenizer()
    _ => @markdown.mode(gfm=true, resolve=tokenizer).tokenizer()
  }
  Some(tokenizer)
}

///|
/// The names `tokenizer` accepts.
pub let names : ReadOnlyArray[String] = [
  "moonbit", "mbt", "markdown", "md", "gfm", "asn1", "asn.1", "dtd", "ebnf", "pegjs",
  "peggy", "idl", "webidl", "web-idl", "ttcn", "ttcn3", "ttcnpp", "ttcn-cfg", "mscgen",
  "msc", "xu", "msgenny", "tiddlywiki", "tiki", "tikiwiki",
]
