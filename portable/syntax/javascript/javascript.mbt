///|
/// A JavaScript dialect: TypeScript adds type positions, JSON and JSON-LD
/// are the data subsets, with object keys as properties. `Json` reads JSON
/// as JavaScript would, with comments, as for JSONC and JSON5; strict JSON
/// is `json()`.
#derive(Eq, Debug)
pub(all) enum Dialect {
  JavaScript
  TypeScript
  Json
  JsonLd
}

///|
/// JavaScript, TypeScript, JSON or JSON-LD as a `Mode[State]`.
///
/// The state is a stack of open brackets, each with what it holds (a block,
/// an object literal, a binding pattern, parameters, a class body, a
/// template string and so on), plus what the previous token allows next: a
/// regular expression or a division, a declaration name, a type. Block
/// comments, template strings and strings continued by a backslash carry
/// over to the next line.
pub fn mode(dialect~ : Dialect = JavaScript) -> @syntax.Mode[State] {
  let name = match dialect {
    JavaScript => "javascript"
    TypeScript => "typescript"
    Json => "json"
    JsonLd => "jsonld"
  }
  @syntax.Mode::new(name, initial~, tokenize_line=(line, state, sink) => {
    run(dialect, line, 0, state, sink).0
  }).with_indenter(indenter(flavor(dialect)))
}

///|
/// Upstream's parser settings for `dialect`: JSON and JSON-LD are its
/// `json` and `jsonld` modes.
fn flavor(dialect : Dialect) -> Flavor {
  {
    typescript: dialect is TypeScript,
    json: dialect is (Json | JsonLd),
    jsonld: dialect is JsonLd,
  }
}

///|
/// The state at the start of a document.
pub let initial : State = {
  comment: NoComment,
  string: 0,
  stack: @list.List([]),
  prev: Start,
  decl: NoDecl,
  typing: false,
  ended: false,
}

///|
/// The state for a JSX expression container, after its `{`: `run` stops at
/// the `}` that closes it. The same as `expression(Brace)`.
pub let hole : State = embedded(Brace)

///|
/// The delimiter that ends an expression embedded in another language.
#derive(Eq, Hash, Debug)
pub(all) enum Delimiter {
  /// `}`, as after JSX's `{` or Pug's `#{`.
  Brace
  /// `)`, as after a Pug mixin call's `(`.
  Paren
  /// `:`, as after Pug's `when`; the `:` of a ternary does not count.
  Colon
}

///|
/// The state for an expression embedded in another language, which ends at
/// `until`: `run` starts it where an operand may start, and stops with
/// `Stop::Hole` before the first `until` outside the brackets, strings,
/// template strings, regular expressions and comments the expression opens.
/// The host reads the delimiter itself.
pub fn expression(until : Delimiter) -> State {
  match until {
    Brace => hole
    Paren => paren
    Colon => colon
  }
}

///|
let paren : State = embedded(Paren)

///|
let colon : State = embedded(Colon)

///|
fn embedded(until : Delimiter) -> State {
  { ..initial, stack: @list.List([Hole(until, 0)]), prev: Expr, }
}

///|
/// `state` after a JSX element ends: the element is an operand.
pub fn State::after_element(self : State) -> State {
  { ..self, prev: Operand, }
}

///|
/// Where `run` stopped.
#derive(Eq, Debug)
pub(all) enum Stop {
  /// At the end of the line.
  End
  /// At a `<` that opens a JSX element.
  Element(Int32)
  /// Before the delimiter that ends an `expression` or a `hole`.
  Hole(Int32)
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  comment : Comment
  /// The quote of a string continued by a backslash at the line end, or 0.
  string : UInt16
  /// The open brackets, innermost first.
  stack : @list.List[Frame]
  prev : Prev
  decl : Decl
  /// TypeScript: the next tokens are a type.
  typing : Bool
  /// The previous line ended with an operand: unless the next token
  /// continues the statement, the statement ended there.
  ended : Bool
}

///|
#derive(Eq, Hash, Debug)
priv enum Comment {
  NoComment
  Plain
  Doc
}

///|
/// What an open bracket holds.
#derive(Eq, Hash, Debug)
priv enum Frame {
  /// Statements.
  Block
  /// Class members.
  ClassBody
  /// Enum members.
  EnumBody
  /// An object literal's entries.
  Object
  /// A TypeScript object type's members; `body` for an interface's.
  TypeLit(body~ : Bool)
  /// A destructuring pattern; `init` while in a default value.
  Pattern(init~ : Bool)
  /// Parameters; `init` while in a default value, `typed` in a function type.
  Params(init~ : Bool, typed~ : Bool)
  /// Parentheses that are not parameters; `typed` around a type.
  Paren(typed~ : Bool)
  /// An array literal or an index; `typed` for a tuple type.
  Bracket(typed~ : Bool)
  /// TypeScript type arguments or parameters; `signature` before parameters.
  Angle(signature~ : Bool)
  /// The text of a template string.
  Template
  /// A template string's `${}`.
  Interp
  /// An embedded expression up to its delimiter, with the number of
  /// ternary `?` still waiting for their `:`.
  Hole(Delimiter, Int32)
}

///|
/// What the previous token leaves the next one to be.
#derive(Eq, Hash, Debug)
priv enum Prev {
  /// The start of a statement, or of a class member.
  Start
  /// An expression may start: after an operator, `(`, `,`, `return` and
  /// the like.
  Expr
  /// After an operand: `/` divides and `<` compares.
  Operand
  /// After the `)` of a condition or call.
  Close
  /// After the `)` of parameters, before a return type or body.
  CloseParams
  /// After the `)` of a function type's parameters, before its `=>`.
  CloseTypeParams
  /// After `=>`.
  Arrow
  /// At a key of an object, object type, enum or pattern.
  Key
  /// After `.` or `?.`.
  Dot
  /// After a function or method name: `(` opens parameters.
  Signature
}

///|
/// What names are being declared.
#derive(Eq, Hash, Debug)
priv enum Decl {
  NoDecl
  /// After `let`, `const` or `var`, at this stack depth.
  Binding(Int32)
  /// After a bound name.
  Bound(Int32)
  /// In an initializer.
  Init(Int32)
  FunctionName
  ClassName
  /// Between a class name and its body.
  ClassHead
  InterfaceName
  InterfaceHead
  TypeName
  /// Between `type Name` and its `=`.
  TypeAlias
  EnumName
  EnumHead
  /// In an `import` clause, before `from`.
  Import
  /// In an `export` clause, before `from`.
  Export
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let doc_comment : @syntax.Tag = comment.add(Doc)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let atom : @syntax.Tag = @syntax.Tag::new(Variable).add(Builtin).add(Readonly)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)
