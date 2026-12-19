///|
/// XQuery 3.1 as a `Mode[State]`, with its XML constructors.
///
/// The state is a stack of what is open: nested `(: ... :)` comments,
/// strings, XML elements and their start tags and attribute values, XML
/// comments, CDATA sections and processing instructions, and the `{ }`
/// blocks that embed expressions in element content and attribute values.
/// An empty stack is plain XQuery.
///
/// Within a line, a name before `(` is a call, built in when it has no
/// prefix or the `fn:`, `math:`, `map:` or `array:` prefix; `xs:` types are
/// built-in types; the variable `for`, `let`, `some`, `every` and
/// `declare variable` bind is a declaration, as are the name and parameters
/// of `declare function`.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("xquery", initial=State(List([])), tokenize_line~)
}

///|
/// The XQuery mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// One open construct.
#derive(Eq, Hash, Debug)
priv enum Frame {
  /// A `{ }` block of expressions.
  Block
  /// A comment, with its nesting depth.
  Comment(Int32)
  /// A string literal, with its quote.
  Str(UInt16)
  /// Inside a start tag, among its attributes.
  StartTag
  /// An attribute value, with its quote.
  AttributeValue(UInt16)
  /// An element's content, before its end tag.
  Content
  XmlComment
  Cdata
  ProcessingInstruction
}

///|
/// The open constructs at a line start, innermost first.
#derive(Eq, Hash, Debug)
struct State(@list.List[Frame])

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
/// Keywords that take parentheses without being calls: `if (`,
/// `element()`, `map {`.
fn is_syntax_with_parens(word : StringView) -> Bool {
  word
  is ("if"
  | "switch"
  | "typeswitch"
  | "element"
  | "attribute"
  | "text"
  | "node"
  | "item"
  | "document-node"
  | "namespace-node"
  | "comment"
  | "processing-instruction"
  | "schema-attribute"
  | "schema-element"
  | "array"
  | "map"
  | "function"
  | "empty-sequence"
  | "return"
  | "satisfies"
  | "where"
  | "in"
  | "and"
  | "or"
  | "then"
  | "else"
  | "case"
  | "default"
  | "catch"
  | "try")
}

///|
/// What the next name or variable means.
priv enum Expect {
  Nothing
  /// After `for`, `let`, `some`, `every`, `variable` or `at`.
  Binding
  /// After `declare function`.
  FunctionName
  /// After `declare namespace` or `module namespace`.
  Prefix
}

///|
/// Write an entity or character reference at `at` if `view` starts with
/// one, and return its length.
fn reference(view : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32 {
  lexmatch view {
    (re"^&(?:[a-zA-Z][a-zA-Z0-9]*|#[0-9]+|#x[0-9a-fA-F]+);" as s, after=_) => {
      sink.push(at, at + s.length(), escape)
      s.length()
    }
    _ => 0
  }
}

///|
/// The tag of a name in an expression, from what follows it.
fn name_tag(name : StringView, rest : StringView) -> @syntax.Tag {
  let call = lexmatch rest {
    (re"^[ \t]*\(", after=_) => true
    _ => false
  }
  let axis = lexmatch rest {
    (re"^[ \t]*::", after=_) => true
    _ => false
  }
  if axis {
    // An axis: `child::`.
    return keyword
  }
  if name.has_prefix("xs:") {
    return type_.add(Builtin)
  }
  if call && !is_syntax_with_parens(name) {
    let builtin = match name.find(":") {
      None => true
      Some(i) => name[:i] is ("fn" | "math" | "map" | "array")
    }
    return if builtin { function.add(Builtin) } else { function }
  }
  if is_keyword(name) {
    keyword
  } else {
    variable
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  State(tokenize_stack(line, state.0, sink))
}

///|
fn tokenize_stack(
  line : StringView,
  state : @list.List[Frame],
  sink : @syntax.TokenSink,
) -> @list.List[Frame] {
  let mut expect = Nothing
  // Inside `declare function f(...)`, at this parenthesis depth.
  let mut params = 0
  for at = 0, view = line, stack = state {
    if view.is_empty() {
      break stack
    }
    match stack {
      More(Comment(depth), tail~) =>
        lexmatch view {
          re"^$" => break stack
          (re"^\(:", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, tail.prepend(Comment(depth + 1))
          }
          (re"^:\)", after=rest) => {
            sink.push(at, at + 2, comment)
            let next = if depth == 1 {
              tail
            } else {
              tail.prepend(Comment(depth - 1))
            }
            continue at + 2, rest, next
          }
          (re"^(?:[^(:]+|.)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, comment)
            continue end, rest, stack
          }
        }
      More(Str(quote) as frame, tail~)
      | More(AttributeValue(quote) as frame, tail~) => {
        let n = reference(view, at, sink)
        if n > 0 {
          continue at + n, view[n:], stack
        }
        if view[0] == quote {
          if view.length() > 1 && view[1] == quote {
            sink.push(at, at + 2, escape)
            continue at + 2, view[2:], stack
          }
          sink.push(at, at + 1, string)
          continue at + 1, view[1:], tail
        }
        if frame is AttributeValue(_) {
          match view {
            ['{', '{', ..] | ['}', '}', ..] => {
              sink.push(at, at + 2, escape)
              continue at + 2, view[2:], stack
            }
            ['{', ..] => {
              sink.push(at, at + 1, punctuation)
              continue at + 1, view[1:], stack.prepend(Block)
            }
            _ => ()
          }
        }
        let mut i = 1
        while i < view.length() &&
              !(view[i] is ('&' | '{' | '}')) &&
              view[i] != quote {
          i += 1
        }
        sink.push(at, at + i, string)
        continue at + i, view[i:], stack
      }
      More(XmlComment | Cdata | ProcessingInstruction as frame, tail~) => {
        let (close, tag) = match frame {
          XmlComment => ("-->", comment)
          Cdata => ("]]>", string)
          _ => ("?>", meta)
        }
        match view.find(close) {
          Some(i) => {
            let end = at + i + close.length()
            sink.push(at, end, tag)
            continue end, line[end:], tail
          }
          None => {
            sink.push(at, line.length(), tag)
            break stack
          }
        }
      }
      More(StartTag, tail~) =>
        lexmatch view {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
          (re"^/>", after=rest) => {
            sink.push(at, at + 2, tag)
            continue at + 2, rest, tail
          }
          (re"^>", after=rest) => {
            sink.push(at, at + 1, tag)
            continue at + 1, rest, tail.prepend(Content)
          }
          (re"^[a-zA-Z_][a-zA-Z0-9_.:\-]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, attribute)
            continue end, rest, stack
          }
          (re"^=", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, stack
          }
          (re"^['\"]", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(AttributeValue(view[0]))
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, invalid)
            continue end, rest, stack
          }
        }
      More(Content, tail~) => {
        let n = reference(view, at, sink)
        if n > 0 {
          continue at + n, view[n:], stack
        }
        lexmatch view {
          re"^$" => break stack
          (re"^</[^>]*>?" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, tag)
            continue end, rest, tail
          }
          (re"^<!--", after=rest) => {
            sink.push(at, at + 4, comment)
            continue at + 4, rest, stack.prepend(XmlComment)
          }
          (re"^<!\[CDATA\[", after=rest) => {
            sink.push(at, at + 9, string)
            continue at + 9, rest, stack.prepend(Cdata)
          }
          (re"^<\?", after=rest) => {
            sink.push(at, at + 2, meta)
            continue at + 2, rest, stack.prepend(ProcessingInstruction)
          }
          (re"^<[a-zA-Z_][a-zA-Z0-9_.:\-]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, tag)
            continue end, rest, stack.prepend(StartTag)
          }
          (re"^(?:[{][{]|[}][}])", after=rest) => {
            sink.push(at, at + 2, escape)
            continue at + 2, rest, stack
          }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, stack.prepend(Block)
          }
          (re"^(?:[^<{}&]+|.)" as s, after=rest) =>
            continue at + s.length(), rest, stack
        }
      }
      More(Block, tail=_) | Empty =>
        lexmatch view {
          re"^$" => break stack
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
          (re"^\(:", after=rest) => {
            sink.push(at, at + 2, comment)
            continue at + 2, rest, stack.prepend(Comment(1))
          }
          (re"^['\"]", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(Str(view[0]))
          }
          (re"^<!--", after=rest) => {
            sink.push(at, at + 4, comment)
            continue at + 4, rest, stack.prepend(XmlComment)
          }
          (re"^<!\[CDATA\[", after=rest) => {
            sink.push(at, at + 9, string)
            continue at + 9, rest, stack.prepend(Cdata)
          }
          (re"^<\?[a-zA-Z]", after=_) => {
            sink.push(at, at + 2, meta)
            continue at + 2, view[2:], stack.prepend(ProcessingInstruction)
          }
          // A direct element constructor: `<` right before a name.
          (re"^<[a-zA-Z_][a-zA-Z0-9_.:\-]*" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, tag)
            continue end, rest, stack.prepend(StartTag)
          }
          (
            re"^%[a-zA-Z_][a-zA-Z0-9_.\-]*(?::[a-zA-Z_][a-zA-Z0-9_.\-]*)?" as s,
            after=rest,
          ) => {
            // An annotation: `%public`.
            let end = at + s.length()
            sink.push(at, end, meta)
            continue end, rest, stack
          }
          (
            re"^\$[a-zA-Z_][a-zA-Z0-9_.\-]*(?::[a-zA-Z_][a-zA-Z0-9_.\-]*)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let declared = expect is Binding || params > 0
            sink.push(
              at,
              end,
              if declared {
                variable.add(Declaration)
              } else {
                variable
              },
            )
            expect = Nothing
            continue end, rest, stack
          }
          (
            re"^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, stack
          }
          (
            re"^[a-zA-Z_][a-zA-Z0-9_.\-]*(?::[a-zA-Z_][a-zA-Z0-9_.\-]*)?" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            match expect {
              FunctionName => {
                sink.push(at, end, function.add(Declaration))
                expect = Nothing
                params = -1
                continue end, rest, stack
              }
              Prefix => {
                sink.push(at, end, meta.add(Declaration))
                expect = Nothing
                continue end, rest, stack
              }
              _ => ()
            }
            // A path step after `/` or `@` names a node, not a keyword.
            let step = at > 0 && line[at - 1] is ('/' | '@')
            // A step is a call before `(` and an axis before `::`; otherwise
            // it names a node, even when the name is a keyword.
            let tag = if step {
              lexmatch rest {
                (re"^[ \t]*[(:]", after=_) => name_tag(s, rest)
                _ => variable
              }
            } else {
              name_tag(s, rest)
            }
            sink.push(at, end, tag)
            if tag == keyword {
              expect = match s {
                "for" | "let" | "some" | "every" | "variable" | "at" => Binding
                "function" if !(rest is ['(', ..]) && expect is Nothing =>
                  FunctionName
                "namespace" => Prefix
                _ => expect
              }
            }
            continue end, rest, stack
          }
          (re"^@", after=rest) =>
            // The attribute axis: `@id`.
            match rest {
              ['a'..<='z' | 'A'..<='Z' | '_', ..] => {
                let mut i = 1
                while i < rest.length() &&
                      rest[i]
                      is ('a'..<='z'
                      | 'A'..<='Z'
                      | '0'..<='9'
                      | '_'
                      | '.'
                      | '-'
                      | ':') {
                  i += 1
                }
                sink.push(at, at + 1 + i, attribute)
                continue at + 1 + i, rest[i:], stack
              }
              _ => {
                sink.push(at, at + 1, operator)
                continue at + 1, rest, stack
              }
            }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, stack.prepend(Block)
          }
          (re"^[}]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            match stack {
              More(Block, tail~) => continue at + 1, rest, tail
              _ => continue at + 1, rest, stack
            }
          }
          (re"^\(", after=rest) => {
            sink.push(at, at + 1, punctuation)
            if params != 0 {
              params = if params < 0 { 1 } else { params + 1 }
            }
            continue at + 1, rest, stack
          }
          (re"^\)", after=rest) => {
            sink.push(at, at + 1, punctuation)
            if params > 0 {
              params -= 1
            }
            continue at + 1, rest, stack
          }
          (re"^[\[\],;]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            continue at + 1, rest, stack
          }
          (re"^::", after=rest) => {
            sink.push(at, at + 2, punctuation)
            continue at + 2, rest, stack
          }
          (
            re"^(?::=|!=|<=|>=|<<|>>|=>|\|\||//|[=<>|!?*/+\-.:#])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, operator)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, invalid)
            continue end, rest, stack
          }
        }
    }
  }
}
