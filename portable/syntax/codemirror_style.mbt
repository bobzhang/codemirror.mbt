///|
/// How one CodeMirror 5 style class maps onto the new tags: a token type,
/// modifiers, or both. A class with neither carries no meaning here, such
/// as a mode's private bookkeeping class.
priv struct ClassMapping {
  token_type : TokenType?
  modifiers : Int32
}

///|
/// When a style string has several classes, the type that appears earliest
/// here wins: `comment variable-2` (code in a Markdown list) is a comment.
let type_precedence : ReadOnlyArray[TokenType] = [
  Invalid,
  Comment,
  Regexp,
  Escape,
  String,
  Heading,
  Quote,
  Strong,
  Emphasis,
  Deleted,
  Inserted,
  Link,
  Tag,
  Attribute,
  Meta,
  Keyword,
  Number,
  Type,
  Function,
  Property,
  Operator,
  Punctuation,
  Variable,
]

///|
/// The fixed table from CodeMirror 5 style classes to token types and
/// modifiers. Classes not listed carry no meaning.
fn class_mapping(class : StringView) -> ClassMapping? {
  let (token_type, modifiers) : (TokenType?, Array[Modifier]) = match class {
    "keyword" | "null" => (Some(Keyword), [])
    "atom" | "constant" => (Some(Variable), [Readonly, Builtin])
    "number" | "numeric" => (Some(Number), [])
    "def" => (Some(Variable), [Declaration])
    "variable" | "variable-2" | "identifier" => (Some(Variable), [])
    "variable-3" | "type" => (Some(Type), [])
    "builtin" => (Some(Type), [Builtin])
    "property" | "field" => (Some(Property), [])
    "callee" | "function" => (Some(Function), [])
    "operator" => (Some(Operator), [])
    "punctuation" | "bracket" => (Some(Punctuation), [])
    "comment" => (Some(Comment), [])
    "doc" => (None, [Doc])
    "string" | "string-2" => (Some(String), [])
    "regex" | "regexp" => (Some(Regexp), [])
    "escape" | "esc" | "escaped" => (Some(Escape), [])
    "meta" | "qualifier" => (Some(Meta), [])
    "tag" => (Some(Tag), [])
    "attribute" => (Some(Attribute), [])
    "header"
    | "header-1"
    | "header-2"
    | "header-3"
    | "header-4"
    | "header-5"
    | "header-6" => (Some(Heading), [])
    "link" | "url" | "image" | "image-alt-text" | "image-marker" =>
      (Some(Link), [])
    "em" => (Some(Emphasis), [])
    "strong" => (Some(Strong), [])
    "quote" => (Some(Quote), [])
    "hr" => (Some(Punctuation), [])
    "positive" => (Some(Inserted), [])
    "negative" | "strikethrough" => (Some(Deleted), [])
    "error" | "invalid" | "illegal" => (Some(Invalid), [])
    _ => return None
  }
  let mut bits = 0
  for m in modifiers {
    bits = bits | m.bit()
  }
  Some({ token_type, modifiers: bits, })
}

///|
/// Map a CodeMirror 5 style string, such as `"header header-1"`, to a tag.
/// Returns `None` when no class names a token type.
pub fn tag_of_codemirror_style(style : StringView) -> Tag? {
  let mut best : Int32? = None
  let mut modifiers = 0
  for class in style.split(" ") {
    guard class_mapping(class) is Some(mapping) else { continue }
    modifiers = modifiers | mapping.modifiers
    if mapping.token_type is Some(t) {
      let rank = type_precedence.search(t).unwrap()
      if best is Some(b) && b <= rank {
        continue
      }
      best = Some(rank)
    }
  }
  best.map(rank => Tag(type_precedence[rank].ordinal() | modifiers))
}

///|
/// What the table says about one class: its token type and modifiers, or
/// `None` for a class it drops.
pub fn codemirror_class(class : StringView) -> (TokenType?, Array[Modifier])? {
  guard class_mapping(class) is Some(mapping) else { return None }
  let mods = modifiers.iter().filter(m => (mapping.modifiers & m.bit()) != 0)
  Some((mapping.token_type, mods.collect()))
}
