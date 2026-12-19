///|
/// XML document type definitions as a `Mode[State]`.
///
/// A markup declaration (`<!ELEMENT`, `<!ATTLIST`, `<!ENTITY`,
/// `<!NOTATION`, `<!DOCTYPE`) often spans lines, so the state says which
/// declaration is open and which of its parts comes next, beside the
/// comment, processing instruction or quoted literal a line may start in.
///
/// The declared element is a tag declaration and an element in a content
/// model a tag; an attribute list names its element, then each attribute
/// (attribute), its type (built-in type or enumeration) and its default.
/// An entity's name is a variable declaration, and `%name;` and `&name;`
/// references are variables.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "dtd",
    initial={ context: Markup, declaration: Outside, },
    tokenize_line~,
  )
}

///|
/// The DTD mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts: the lexical context and the open declaration.
#derive(Eq, Hash, Debug)
struct State {
  context : Context
  declaration : Declaration
}

///|
#derive(Eq, Hash, Debug)
priv enum Context {
  Markup
  /// Inside `<!-- ... -->`.
  Comment
  /// Inside `<? ... ?>`.
  Instruction
  /// Inside a literal opened by this quote.
  Quoted(Char)
}

///|
/// The declaration being read, and which of its parts comes next.
#derive(Eq, Hash, Debug)
priv enum Declaration {
  Outside
  /// `<!ELEMENT`: true until the element's name has been read.
  Element(Bool)
  /// `<!ATTLIST`, at this part of an attribute definition.
  Attlist(Part)
  /// `<!ENTITY`: true until the entity's name has been read.
  Entity(Bool)
  /// `<!NOTATION`: true until the notation's name has been read.
  Notation(Bool)
  /// `<!DOCTYPE`: true until the document element has been read.
  Doctype(Bool)
  /// Any other `<!` declaration.
  Other
}

///|
#derive(Eq, Hash, Debug)
priv enum Part {
  ElementName
  AttributeName
  AttributeType
  DefaultValue
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let builtin_type : @syntax.Tag = @syntax.Tag::new(Type).add(Builtin)

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | ':') || c >= 0x80
}

///|
fn is_name(c : UInt16) -> Bool {
  is_name_start(c) || c is ('0'..<='9' | '-' | '.')
}

///|
fn name_end(line : StringView, start : Int32) -> Int32 {
  let mut i = start
  while i < line.length() && is_name(line[i]) {
    i += 1
  }
  i
}

///|
/// The end of `terminator` searched from `start`, or `None`.
fn find_end(line : StringView, start : Int32, terminator : String) -> Int32? {
  line[start:].find(terminator).map(i => start + i + terminator.length())
}

///|
/// Read a quoted literal from `start`, just after its opening quote.
/// Returns where it ends, or `None` when it is still open at the line end.
fn quoted(
  line : StringView,
  start : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> Int32? {
  let mut i = start
  let mut run = start
  while i < line.length() {
    let c = line[i]
    if c == quote.to_int().to_uint16() {
      sink.push(run, i + 1, string)
      return Some(i + 1)
    }
    if c is ('%' | '&') && i + 1 < line.length() {
      // An entity or character reference inside a literal.
      let end = if line[i + 1] == '#' {
        let mut j = i + 2
        while j < line.length() &&
              line[j] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F' | 'x') {
          j += 1
        }
        j
      } else {
        name_end(line, i + 1)
      }
      if end > i + 1 && end < line.length() && line[end] == ';' {
        sink.push(run, i, string)
        sink.push(i, end + 1, variable)
        i = end + 1
        run = i
        continue
      }
    }
    i += 1
  }
  sink.push(run, line.length(), string)
  None
}

///|
/// The tag of a name inside a declaration, and the declaration after it.
fn name_in(
  declaration : Declaration,
  word : StringView,
) -> (@syntax.Tag, Declaration) {
  match declaration {
    Element(true) => (tag.add(Declaration), Element(false))
    Element(false) =>
      match word {
        "EMPTY" | "ANY" | "#PCDATA" => (keyword, declaration)
        _ => (tag, declaration)
      }
    Attlist(ElementName) => (tag, Attlist(AttributeName))
    Attlist(AttributeName) => (attribute, Attlist(AttributeType))
    Attlist(AttributeType) =>
      match word {
        "CDATA"
        | "ID"
        | "IDREF"
        | "IDREFS"
        | "ENTITY"
        | "ENTITIES"
        | "NMTOKEN"
        | "NMTOKENS" => (builtin_type, Attlist(DefaultValue))
        "NOTATION" => (builtin_type, declaration)
        _ => (variable, declaration)
      }
    Attlist(DefaultValue) =>
      match word {
        "#FIXED" => (keyword, declaration)
        "#REQUIRED" | "#IMPLIED" => (keyword, Attlist(AttributeName))
        _ => (variable, Attlist(AttributeName))
      }
    Entity(true) => (variable.add(Declaration), Entity(false))
    Notation(true) => (variable.add(Declaration), Notation(false))
    Doctype(true) => (tag, Doctype(false))
    Entity(false) | Notation(false) | Doctype(false) | Other | Outside =>
      match word {
        "SYSTEM" | "PUBLIC" | "NDATA" | "INCLUDE" | "IGNORE" =>
          (keyword, declaration)
        _ => (if word[0] == '#' { keyword } else { variable }, declaration)
      }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut declaration = state.declaration
  let mut i = 0
  // Finish the token the line starts in.
  match state.context {
    Markup => ()
    Comment =>
      match find_end(line, 0, "-->") {
        Some(end) => {
          sink.push(0, end, comment)
          i = end
        }
        None => {
          sink.push(0, n, comment)
          return state
        }
      }
    Instruction =>
      match find_end(line, 0, "?>") {
        Some(end) => {
          sink.push(0, end, meta)
          i = end
        }
        None => {
          sink.push(0, n, meta)
          return state
        }
      }
    Quoted(q) =>
      match quoted(line, 0, q, sink) {
        Some(end) => {
          i = end
          declaration = after_literal(declaration)
        }
        None => return state
      }
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '<' if line[i:] is ['<', '!', '-', '-', ..] =>
        match find_end(line, i + 4, "-->") {
          Some(end) => {
            sink.push(i, end, comment)
            i = end
          }
          None => {
            sink.push(i, n, comment)
            return { context: Comment, declaration, }
          }
        }
      '<' if line[i:] is ['<', '?', ..] =>
        match find_end(line, i + 2, "?>") {
          Some(end) => {
            sink.push(i, end, meta)
            i = end
          }
          None => {
            sink.push(i, n, meta)
            return { context: Instruction, declaration, }
          }
        }
      '<' if line[i:] is ['<', '!', '[', ..] => {
        // A conditional section: `<![INCLUDE[` or `<![%entity;[`.
        sink.push(i, i + 3, keyword)
        i += 3
      }
      '<' if line[i:] is ['<', '!', ..] => {
        let end = name_end(line, i + 2)
        sink.push(i, end, keyword)
        declaration = match line[i + 2:end] {
          "ELEMENT" => Element(true)
          "ATTLIST" => Attlist(ElementName)
          "ENTITY" => Entity(true)
          "NOTATION" => Notation(true)
          "DOCTYPE" => Doctype(true)
          _ => Other
        }
        i = end
      }
      ']' if line[i:] is [']', ']', '>', ..] => {
        sink.push(i, i + 3, punctuation)
        i += 3
      }
      '>' => {
        sink.push(i, i + 1, punctuation)
        declaration = Outside
        i += 1
      }
      '"' | '\'' => {
        let q = c.to_int().unsafe_to_char()
        sink.push(i, i + 1, string)
        match quoted(line, i + 1, q, sink) {
          Some(end) => {
            i = end
            declaration = after_literal(declaration)
          }
          None => return { context: Quoted(q), declaration, }
        }
      }
      '%' | '&' if i + 1 < n && is_name_start(line[i + 1]) => {
        // A parameter entity reference, `%name;`.
        let end = name_end(line, i + 1)
        let end = if end < n && line[end] == ';' { end + 1 } else { end }
        sink.push(i, end, variable)
        i = end
      }
      '%' => {
        // `<!ENTITY % name`: a parameter entity.
        sink.push(i, i + 1, operator)
        i += 1
      }
      '#' if i + 1 < n && is_name_start(line[i + 1]) => {
        let end = name_end(line, i + 1)
        let (t, next) = name_in(declaration, line[i:end])
        sink.push(i, end, t)
        declaration = next
        i = end
      }
      '(' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      ')' => {
        sink.push(i, i + 1, punctuation)
        if declaration is Attlist(AttributeType) {
          declaration = Attlist(DefaultValue)
        }
        i += 1
      }
      '[' | ']' | ',' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      '|' | '?' | '*' | '+' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      _ if is_name(c) => {
        let end = name_end(line, i)
        let (t, next) = name_in(declaration, line[i:end])
        sink.push(i, end, t)
        declaration = next
        i = end
      }
      _ => i += 1
    }
  }
  { context: Markup, declaration, }
}

///|
/// The declaration after a quoted literal: an attribute's default value
/// ends its definition.
fn after_literal(declaration : Declaration) -> Declaration {
  match declaration {
    Attlist(DefaultValue) => Attlist(AttributeName)
    _ => declaration
  }
}
