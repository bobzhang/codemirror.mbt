///|
/// What a token is, after LSP semantic token types. A theme colors these.
#derive(Eq, Hash, Compare, Debug)
pub(all) enum TokenType {
  Keyword
  Variable
  Function
  Type
  Property
  String
  Number
  Comment
  Operator
  Punctuation
  Tag
  Attribute
  Regexp
  Escape
  Meta
  Heading
  Link
  Emphasis
  Strong
  Quote
  Inserted
  Deleted
  Invalid
}

///|
/// Every token type, in declaration order.
pub let token_types : ReadOnlyArray[TokenType] = [
  Keyword,
  Variable,
  Function,
  Type,
  Property,
  String,
  Number,
  Comment,
  Operator,
  Punctuation,
  Tag,
  Attribute,
  Regexp,
  Escape,
  Meta,
  Heading,
  Link,
  Emphasis,
  Strong,
  Quote,
  Inserted,
  Deleted,
  Invalid,
]

///|
fn TokenType::ordinal(self : TokenType) -> Int32 {
  match self {
    Keyword => 0
    Variable => 1
    Function => 2
    Type => 3
    Property => 4
    String => 5
    Number => 6
    Comment => 7
    Operator => 8
    Punctuation => 9
    Tag => 10
    Attribute => 11
    Regexp => 12
    Escape => 13
    Meta => 14
    Heading => 15
    Link => 16
    Emphasis => 17
    Strong => 18
    Quote => 19
    Inserted => 20
    Deleted => 21
    Invalid => 22
  }
}

///|
/// The LSP-style name of a token type, such as `keyword`.
pub fn TokenType::name(self : TokenType) -> String {
  match self {
    Keyword => "keyword"
    Variable => "variable"
    Function => "function"
    Type => "type"
    Property => "property"
    String => "string"
    Number => "number"
    Comment => "comment"
    Operator => "operator"
    Punctuation => "punctuation"
    Tag => "tag"
    Attribute => "attribute"
    Regexp => "regexp"
    Escape => "escape"
    Meta => "meta"
    Heading => "heading"
    Link => "link"
    Emphasis => "emphasis"
    Strong => "strong"
    Quote => "quote"
    Inserted => "inserted"
    Deleted => "deleted"
    Invalid => "invalid"
  }
}

///|
/// A refinement of a token type, after LSP semantic token modifiers.
#derive(Eq, Hash, Compare, Debug)
pub(all) enum Modifier {
  /// The name being defined: `fn name`, `let name`, `struct Name`.
  Declaration
  /// Provided by the language or its standard library.
  Builtin
  /// Documentation, such as a `///` comment.
  Doc
  /// Cannot be assigned, such as a constant.
  Readonly
}

///|
/// Every modifier, in declaration order.
pub let modifiers : ReadOnlyArray[Modifier] = [
  Declaration,
  Builtin,
  Doc,
  Readonly,
]

///|
fn Modifier::bit(self : Modifier) -> Int32 {
  match self {
    Declaration => 1 << 5
    Builtin => 1 << 6
    Doc => 1 << 7
    Readonly => 1 << 8
  }
}

///|
/// The LSP-style name of a modifier, such as `declaration`.
pub fn Modifier::name(self : Modifier) -> String {
  match self {
    Declaration => "declaration"
    Builtin => "builtin"
    Doc => "doc"
    Readonly => "readonly"
  }
}

///|
/// A token type plus a set of modifiers, packed into one `Int`.
/// The low five bits hold the type; the modifiers are bits above them.
#derive(Eq, Hash, Compare)
struct Tag(Int32)

///|
/// A tag with the given type and no modifiers.
pub fn Tag::new(token_type : TokenType) -> Tag {
  Tag(token_type.ordinal())
}

///|
/// This tag with `modifier` added.
pub fn Tag::add(self : Tag, modifier : Modifier) -> Tag {
  Tag(self.0 | modifier.bit())
}

///|
pub fn Tag::token_type(self : Tag) -> TokenType {
  token_types[self.0 & 31]
}

///|
pub fn Tag::has(self : Tag, modifier : Modifier) -> Bool {
  (self.0 & modifier.bit()) != 0
}

///|
/// The modifiers set on this tag, in declaration order.
pub fn Tag::modifiers(self : Tag) -> Iter[Modifier] {
  modifiers.iter().filter(m => self.has(m))
}

///|
/// The type name followed by each modifier, joined by `+`:
/// `type+declaration`.
pub impl Show for Tag with fn output(self, logger) {
  logger.write_string(self.token_type().name())
  for m in self.modifiers() {
    logger.write_char('+')
    logger.write_string(m.name())
  }
}

///|
pub impl Debug for Tag with fn to_repr(self) {
  Repr(Show::to_string(self))
}

///|
pub extend Tag with Show::{to_string}
