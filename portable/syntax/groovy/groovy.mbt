///|
/// Groovy as a `Mode[State]`.
///
/// The state between lines is the stack of constructs open at the end of a
/// line, innermost first: a `/* */` comment, a string (`'''`, `"""`,
/// slashy `/.../` and dollar-slashy `$/.../$` may span lines; `'` and `"`
/// strings end with their line), and `${ }` interpolations with how many
/// `{` are open inside them, so a closure inside an interpolation may span
/// lines too.
///
/// Within a line, a name after `.`, `?.` or `*.` is a property, a name
/// before `(` or `{` is a call, capitalized names are types, and the name
/// after `def`, `var`, a type or `class`-like keywords is a declaration.
/// `/` starts a slashy string only where an operand is expected.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("groovy", initial=Code, tokenize_line~).with_folding([
    Brackets("{}[]"),
    BlockComments("/*", "*/", nested=false),
    LineComments("//", docs=None),
    Regions(prefix="//", start="region", end="endregion"),
    Regions(prefix="//", start="#region", end="#endregion"),
  ])
}

///|
/// What is open at the end of a line: nothing, or a frame inside the rest.
#derive(Eq, Hash, Debug)
enum State {
  Code
  In(Frame, State)
}

///|
/// One open construct.
#derive(Eq, Hash, Debug)
priv enum Frame {
  /// Inside `/* */`; `/** */` is a doc comment.
  Block(doc~ : Bool)
  /// Inside a string.
  Str(Quote)
  /// Code inside `${ }`, with `depth` unclosed `{` inside it.
  Interp(depth~ : Int32)
}

///|
/// The kinds of Groovy string.
#derive(Eq, Hash, Debug)
priv enum Quote {
  /// `'...'`: no interpolation, one line.
  Single
  /// `"..."`: a GString, one line.
  Double
  /// `'''...'''`
  TripleSingle
  /// `"""..."""`
  TripleDouble
  /// `/.../`, mostly a regular expression.
  Slashy
  /// `$/.../$`
  DollarSlashy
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
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let builtin_variable : @syntax.Tag = variable.add(Builtin)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
/// What the next name means, from the token before it.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `def`, `var` or a type: the name being declared.
  Declaration
  /// After `class`, `interface`, `trait`, `enum` and `record`.
  TypeName
  /// After `package` and `import`, up to `;` or the end of the line.
  Path
}

///|
/// What a word is when no context overrides it.
priv enum Word {
  Plain
  /// A keyword; `then` is what the next name means, `value` whether it
  /// is an operand (`null`, `true`).
  Key(Expect, value~ : Bool)
  /// A primitive type.
  BuiltinType
  /// `this` and `super`.
  BuiltinName
  /// `println` and the other methods every object has.
  BuiltinFunction
}

///|
fn word(w : StringView) -> Word {
  words.get(w).unwrap_or(Plain)
}

///|
let words : @syntax.WordMap[Word] = @syntax.WordMap::new([
  (
    ["class", "interface", "trait", "enum", "record"],
    Key(TypeName, value=false),
  ),
  (["def", "var"], Key(Declaration, value=false)),
  (["package", "import"], Key(Path, value=false)),
  (["true", "false", "null"], Key(Nothing, value=true)),
  (
    [
      "abstract", "as", "assert", "break", "case", "catch", "const", "continue",
      "default", "do", "else", "extends", "final", "finally", "for", "goto", "if",
      "implements", "in", "instanceof", "native", "new", "non-sealed", "permits",
      "private", "protected", "public", "return", "sealed", "static", "strictfp",
      "switch", "synchronized", "threadsafe", "throw", "throws", "transient", "try",
      "volatile", "while", "yield",
    ],
    Key(Nothing, value=false),
  ),
  (
    [
      "boolean", "byte", "char", "short", "int", "long", "float", "double", "void",
    ],
    BuiltinType,
  ),
  (["this", "super"], BuiltinName),
  (["println", "print", "printf", "sprintf", "sleep"], BuiltinFunction),
])

///|
/// Whether `w` is a class Groovy imports by default from `java.lang`,
/// `java.util` or `groovy.lang`.
fn builtin_type_name(w : StringView) -> Bool {
  builtin_type_names.contains(w)
}

///|
let builtin_type_names : @syntax.WordSet = @syntax.WordSet::new([
  "Object", "String", "Boolean", "Byte", "Character", "Short", "Integer", "Long",
  "Float", "Double", "Number", "Void", "BigInteger", "BigDecimal", "Math", "System",
  "Class", "Thread", "Runnable", "Iterable", "Comparable", "CharSequence", "StringBuilder",
  "Throwable", "Exception", "RuntimeException", "Error", "List", "Map", "Set", "Collection",
  "ArrayList", "LinkedList", "HashMap", "LinkedHashMap", "HashSet", "Closure", "GString",
  "Range",
])

///|
fn skip_spaces(line : StringView, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The code unit at `i`, or 0 past the end.
fn at(line : StringView, i : Int32) -> UInt16 {
  if i >= 0 && i < line.length() {
    line[i]
  } else {
    0
  }
}

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0x80
}

///|
fn is_name_unit(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '$') || c >= 0x80
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut stack = state
  let mut pos = 0
  let mut expect = Nothing
  // Whether the token before is an operand, so that `/` divides.
  let mut value = false
  // Whether the token before is `.`, `?.`, `*.`, `.&`, `.@` or `::`.
  let mut after_member = false
  // How deep inside `<...>` type arguments the line is.
  let mut generic = 0
  while pos < n {
    match stack {
      In(Block(doc~), outer) => {
        let tag = if doc { doc_comment } else { comment }
        match find_close(line, pos) {
          Some(end) => {
            sink.push(pos, end, tag)
            pos = end
            stack = outer
          }
          None => {
            sink.push(pos, n, tag)
            pos = n
          }
        }
        continue
      }
      In(Str(quote), outer) => {
        match string_body(line, pos, quote, sink) {
          Closed(end) => {
            pos = end
            stack = outer
            value = true
            after_member = false
            expect = Nothing
          }
          Opened(end) => {
            pos = end
            stack = In(Interp(depth=0), stack)
            value = false
            after_member = false
            expect = Nothing
          }
          Open => pos = n
        }
        continue
      }
      _ => ()
    }
    let c = line[pos]
    if c is (' ' | '\t') {
      pos += 1
      continue
    }
    let rest = line[pos:]
    let next = at(line, pos + 1)
    let was_value = value
    let was_member = after_member
    let was_expect = expect
    let space_before = pos > 0 && line[pos - 1] is (' ' | '\t')
    value = false
    after_member = false
    expect = Nothing
    match (c, stack) {
      ('{', In(Interp(depth~), outer)) => {
        stack = In(Interp(depth=depth + 1), outer)
        sink.push(pos, pos + 1, punctuation)
        pos += 1
        continue
      }
      ('}', In(Interp(depth=0), outer)) => {
        sink.push(pos, pos + 1, escape)
        stack = outer
        pos += 1
        continue
      }
      ('}', In(Interp(depth~), outer)) => {
        stack = In(Interp(depth=depth - 1), outer)
        sink.push(pos, pos + 1, punctuation)
        value = true
        pos += 1
        continue
      }
      _ => ()
    }
    // Type arguments: `List<String> names`.
    if generic > 0 || (c == '<' && was_expect == Declaration && !space_before) {
      match c {
        '<' => {
          generic += 1
          sink.push(pos, pos + 1, punctuation)
          expect = Declaration
          pos += 1
          continue
        }
        '>' => {
          generic -= 1
          sink.push(pos, pos + 1, punctuation)
          expect = Declaration
          pos += 1
          continue
        }
        ',' | '?' | '&' => {
          sink.push(pos, pos + 1, punctuation)
          expect = Declaration
          pos += 1
          continue
        }
        _ => ()
      }
    }
    // A slashy string where an operand is expected.
    if !was_value && c == '/' && !(next is ('/' | '*')) {
      sink.push(pos, pos + 1, regexp)
      stack = In(Str(Slashy), stack)
      pos += 1
      continue
    }
    if !was_value && c == '$' && next == '/' {
      sink.push(pos, pos + 2, string)
      stack = In(Str(DollarSlashy), stack)
      pos += 2
      continue
    }
    lexmatch rest {
      (re"^//.*", after=_) => {
        sink.push(pos, n, comment)
        pos = n
      }
      (re"^/\*\*/", after=_) => {
        sink.push(pos, pos + 4, comment)
        pos += 4
      }
      (re"^/\*\*", after=_) => {
        sink.push(pos, pos + 3, doc_comment)
        stack = In(Block(doc=true), stack)
        pos += 3
      }
      (re"^/\*", after=_) => {
        sink.push(pos, pos + 2, comment)
        stack = In(Block(doc=false), stack)
        pos += 2
      }
      (re"^#!.*", after=_) => {
        sink.push(pos, n, comment)
        pos = n
      }
      (re"^(?:'''|\"\"\"|'|\")" as s, after=_) => {
        let quote = match s {
          "'''" => TripleSingle
          "\"\"\"" => TripleDouble
          "'" => Single
          _ => Double
        }
        sink.push(pos, pos + s.length(), string)
        stack = In(Str(quote), stack)
        pos += s.length()
      }
      (re"^@interface\b" as s, after=_) => {
        sink.push(pos, pos + s.length(), keyword)
        expect = TypeName
        pos += s.length()
      }
      (
        re"^@[a-zA-Z_][a-zA-Z0-9_$]*(?:\.[a-zA-Z_][a-zA-Z0-9_$]*)*" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), meta)
        pos += s.length()
      }
      (
        re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[eE][+\-]?[0-9_]+)?)[lLiIgGdDfF]?" as s,
        after=_,
      ) => {
        sink.push(pos, pos + s.length(), number)
        value = true
        pos += s.length()
      }
      (
        re"^[a-zA-Z_$\u{80}-\u{10ffff}][a-zA-Z0-9_$\u{80}-\u{10ffff}]*" as s,
        after=_,
      ) => {
        let end = pos + s.length()
        let after = skip_spaces(line, end)
        let following = at(line, after)
        // A map key or named argument: `key: value`.
        let label = at(line, end) == ':' && at(line, end + 1) != ':'
        value = true
        let tag = if was_expect == Path && word(s) is Plain {
          expect = Path
          if s[0] is ('A'..<='Z') {
            type_
          } else {
            variable
          }
        } else if was_member {
          if following is ('(' | '{') {
            function
          } else {
            property
          }
        } else {
          match word(s) {
            Key(then, value=v) if !label || s == "default" => {
              expect = if was_expect == Path { Path } else { then }
              value = v
              keyword
            }
            BuiltinType => {
              expect = Declaration
              builtin_type
            }
            BuiltinName => builtin_variable
            _ if was_expect == TypeName => type_.add(Declaration)
            // `static final int MAX = 3` declares a constant.
            _ if was_expect == Declaration &&
              generic == 0 &&
              following is ('=' | ';' | ',' | ')' | 0) =>
              variable.add(Declaration)
            _ if s[0] is ('A'..<='Z') => {
              expect = Declaration
              if builtin_type_name(s) {
                builtin_type
              } else {
                type_
              }
            }
            _ if was_expect == Declaration && following != '.' =>
              if following == '(' {
                function.add(Declaration)
              } else {
                variable.add(Declaration)
              }
            _ if label => property
            BuiltinFunction => builtin_function
            _ if following is ('(' | '{') => function
            _ => variable
          }
        }
        sink.push(pos, end, tag)
        pos = end
      }
      (re"^(?:\?\.|\*\.|\.&|\.@|::)" as s, after=_) => {
        let tag = if s == "::" { punctuation } else { operator }
        sink.push(pos, pos + s.length(), tag)
        after_member = true
        pos += s.length()
      }
      (re"^\.\.<?" as s, after=_) => {
        sink.push(pos, pos + s.length(), operator)
        pos += s.length()
      }
      (re"^\.", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        after_member = true
        if was_expect == Path {
          expect = Path
        }
        pos += 1
      }
      (re"^(?:/=?|[+\-*%=<>!&|\^~?:]+)" as s, after=_) => {
        // A lone `:` is punctuation; `?:` and `::` are not lone.
        let tag = if s == ":" { punctuation } else { operator }
        sink.push(pos, pos + s.length(), tag)
        if was_expect == Path && s == "*" {
          expect = Path
        }
        pos += s.length()
      }
      (re"^[\[\]]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        // `String[] names` still declares `names`.
        if was_expect == Declaration {
          expect = Declaration
        }
        value = c == ']'
        pos += 1
      }
      (re"^[)}]", after=_) => {
        sink.push(pos, pos + 1, punctuation)
        value = true
        pos += 1
      }
      _ => {
        sink.push(pos, pos + 1, punctuation)
        pos += 1
      }
    }
  }
  // Single-line strings end with their line.
  match stack {
    In(Str(Single | Double), outer) => outer
    _ => stack
  }
}

///|
/// Where a block comment closes, after its `*/`, if on this line.
fn find_close(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut i = from
  while i + 1 < n {
    if line[i] == '*' && line[i + 1] == '/' {
      return Some(i + 2)
    }
    i += 1
  }
  None
}

///|
/// How a string's body ended on this line.
priv enum Step {
  /// It closed; code resumes at the offset.
  Closed(Int32)
  /// A `${` interpolation opened; code resumes at the offset.
  Opened(Int32)
  /// The line ended inside the string.
  Open
}

///|
/// Scan a string body from `from`, styling escapes and interpolation.
fn string_body(
  line : StringView,
  from : Int32,
  quote : Quote,
  sink : @syntax.TokenSink,
) -> Step {
  let n = line.length()
  let tag = if quote == Slashy { regexp } else { string }
  let interp = quote is (Double | TripleDouble | Slashy | DollarSlashy)
  let mut i = from
  let mut run = from
  while i < n {
    let c = line[i]
    let next = at(line, i + 1)
    // Escapes.
    let size = match quote {
      DollarSlashy if c == '$' && next is ('$' | '/') => 2
      DollarSlashy => 0
      Slashy if c == '\\' && next != 0 => 2
      Slashy => 0
      _ if c == '\\' => escape_size(line[i:])
      _ => 0
    }
    if size > 0 {
      sink.push(run, i, tag)
      sink.push(i, i + size, escape)
      i += size
      run = i
      continue
    }
    // The closing quote.
    let close = match quote {
      Single => c == '\''
      Double => c == '"'
      TripleSingle => c == '\'' && next == '\'' && at(line, i + 2) == '\''
      TripleDouble => c == '"' && next == '"' && at(line, i + 2) == '"'
      Slashy => c == '/'
      DollarSlashy => c == '/' && next == '$'
    }
    if close {
      let end = match quote {
        TripleSingle | TripleDouble => i + 3
        DollarSlashy => i + 2
        _ => i + 1
      }
      sink.push(run, end, tag)
      return Closed(end)
    }
    // Interpolation: `${expr}` or `$name.path`.
    if interp && c == '$' && next == '{' {
      sink.push(run, i, tag)
      sink.push(i, i + 2, escape)
      return Opened(i + 2)
    }
    if interp && c == '$' && is_name_start(next) {
      sink.push(run, i, tag)
      sink.push(i, i + 1, escape)
      let mut j = i + 1
      let mut first = true
      while true {
        let start = j
        while j < n && is_name_unit(line[j]) && line[j] != '$' {
          j += 1
        }
        sink.push(start, j, if first { variable } else { property })
        first = false
        if at(line, j) == '.' && is_name_start(at(line, j + 1)) {
          sink.push(j, j + 1, punctuation)
          j += 1
        } else {
          break
        }
      }
      i = j
      run = j
      continue
    }
    i += 1
  }
  sink.push(run, n, tag)
  Open
}

///|
/// The length of the escape sequence at the start of `s`.
fn escape_size(s : StringView) -> Int32 {
  lexmatch s {
    (re"^\\(?:u[0-9a-fA-F]{4}|[0-7]{1,3})" as e, after=_) => e.length()
    _ => if s.length() > 1 { 2 } else { 1 }
  }
}
