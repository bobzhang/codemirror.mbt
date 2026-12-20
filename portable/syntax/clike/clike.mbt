///|
/// The C-family languages one configurable lexer covers.
#derive(Eq, Debug)
pub(all) enum Dialect {
  C
  Cpp
  Java
  CSharp
  Kotlin
  Scala
  ObjectiveC
  ObjectiveCpp
  Dart
  Glsl
  NesC
  Squirrel
  Ceylon
}

///|
/// A C-family language as a `Mode[State]`. The state between lines is the
/// construct a line leaves open: a block comment (with its nesting depth in
/// the languages that nest them) or a string that may span lines (a text
/// block, a raw or verbatim string, or a C string continued with `\`).
///
/// Within a line the mode colors what the line itself shows: the name after
/// a defining keyword (`class`, `fun`, `def`, `val`, `struct`) or after a
/// type in the type-first languages (`int main(`, `String name`) is a
/// declaration, a name before `(` is a call, a name after `.` or `->` is a
/// member, `<...>` after a type holds type arguments, and `::` qualifiers,
/// imports and preprocessor directives are meta. Every dialect is fixed when
/// the mode is built.
///
/// The mode indents by rules (`rules.mbt`): brackets, `switch` labels,
/// brace-less bodies and continued statements (see the README).
pub fn mode(dialect : Dialect) -> @syntax.Mode[State] {
  let config = config(dialect)
  let mode : @syntax.Mode[State] = @syntax.Mode::new(
    config.name,
    initial=Code,
    tokenize_line=(line, state, sink) => config.tokenize_line(line, state, sink),
  )
  mode
  .with_indent_rules(rules(dialect))
  .with_folding(
    match dialect {
      C | Cpp | ObjectiveC | ObjectiveCpp =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=config.nested_comments),
          LineComments("//", docs=None),
          Regions(prefix="#pragma", start="region", end="endregion"),
        ]
      CSharp =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=config.nested_comments),
          LineComments("//", docs=None),
          Regions(prefix="", start="#region", end="#endregion"),
        ]
      Java | Kotlin | Scala | Dart | Ceylon =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=config.nested_comments),
          LineComments("//", docs=None),
          Regions(prefix="//", start="region", end="endregion"),
          Regions(prefix="//", start="#region", end="#endregion"),
        ]
      Glsl | NesC | Squirrel =>
        [
          Brackets("{}[]"),
          BlockComments("/*", "*/", nested=config.nested_comments),
          LineComments("//", docs=None),
        ]
    },
  )
}

///|
/// What a line leaves open for the next one.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a block comment: its nesting depth, and whether it is a doc
  /// comment.
  Comment(Int32, Bool)
  /// Inside a string that continues on the next line.
  Text(Quote)
}

///|
/// How a string ends and what it holds. Fixed by the string's opening.
#derive(Eq, Hash, Debug)
priv struct Quote {
  close : String
  escapes : Escapes
  interpolation : Interpolation
  multiline : Bool
}

///|
#derive(Eq, Hash, Debug)
priv enum Escapes {
  /// `\n`, `\"` and the like.
  Backslash
  /// `""` stands for one quote (C# and Squirrel verbatim strings).
  Doubled
  /// Raw: nothing escapes.
  NoEscapes
}

///|
#derive(Eq, Hash, Debug)
priv enum Interpolation {
  NoInterpolation
  /// `$name` and `${expr}` (Kotlin, Scala, Dart).
  Dollar
  /// `{expr}`, with `{{` and `}}` for braces (C#).
  Brace
  /// ``` ``expr`` ``` (Ceylon).
  Backtick
}

///|
fn quote(
  close : String,
  escapes : Escapes,
  interpolation : Interpolation,
  multiline : Bool,
) -> Quote {
  { close, escapes, interpolation, multiline, }
}

// Tags.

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
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

// Lexing inside one line.

///|
/// Lexical modes within one line, innermost last.
priv enum Frame {
  Code
  /// Code inside a string interpolation, closed as the interpolation says.
  Interpolated(Interpolation)
  /// A bracket opened inside an interpolation: `(`, `[` or `{`.
  Nested
  Comment(Int32, Bool)
  Text(Quote)
}

///|
/// What the next name means, from the keyword before it.
priv enum Expect {
  Nothing
  /// After `fun`, `def` or `function`.
  FunctionName
  /// After `class`, `struct`, `interface` and the like.
  TypeName
  /// After `val`, `var`, `local` or `value`.
  BindingName
  /// After `package`, `import`, `using` or `namespace`: a path.
  Path
  /// After `#define`.
  MacroName
  /// Inside a C# `[Attribute]` at the start of a line.
  AttributeName
}

///|
/// The previous significant token, as far as the next name cares.
priv enum Prev {
  /// The start of a statement: the line start, `;`, `{`, `}` or `:`.
  Start
  Other
  /// A type: the next name in a type-first language is declared.
  TypeLike
  /// A plain name: in a type-first language, `Name name` declares.
  Ident
  Keyword
  /// `public`, `private` and the like: `public Name(` is a constructor.
  Modifier
  New
  /// `.` or `?.`: the next name is a member.
  Dot
  /// `->` in C: the next name is a member, and never a keyword.
  Arrow
  /// `[`, and whether a type came before it (`int[]`).
  Open(Bool)
  /// `)` or `]`.
  Close
}

///|
priv struct Cx {
  mut expect : Expect
  mut prev : Prev
  /// Depth of `<...>` type arguments.
  mut generic : Int32
  mut line_start : Bool
  /// Parentheses and brackets opened on this line.
  mut parens : Int32
  mut brackets : Int32
  /// An Objective-C method declaration line (`- (void)name:(T)x`).
  mut method_line : Bool
  mut selector_seen : Bool
}

///|
fn Cx::settle(self : Cx) -> Unit {
  if self.generic == 0 {
    self.expect = Nothing
  }
}

///|
fn Config::tokenize_line(
  self : Config,
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let stack : Array[Frame] = [Code]
  match state {
    Code => ()
    Comment(depth, doc) => stack.push(Comment(depth, doc))
    Text(quote) => stack.push(Text(quote))
  }
  let cx : Cx = {
    expect: Nothing,
    prev: Start,
    generic: 0,
    line_start: true,
    parens: 0,
    brackets: 0,
    method_line: false,
    selector_seen: false,
  }
  let n = line.length()
  let mut at = 0
  while at < n {
    at = match stack.last() {
      Some(Comment(depth, doc)) =>
        self.comment(line, at, depth, doc, stack, sink)
      Some(Text(quote)) => self.text(line, at, quote, stack, sink)
      _ => self.code(line, at, stack, cx, sink)
    }
  }
  self.end_state(line, stack)
}

///|
fn Config::end_state(
  self : Config,
  line : StringView,
  stack : Array[Frame],
) -> State {
  if stack.last() is Some(Text(quote)) &&
    !quote.multiline &&
    self.continuation &&
    trailing_backslashes(line) % 2 == 1 {
    return Text(quote)
  }
  // A line that ends inside an interpolation resumes the string around it,
  // even inside a comment there: the string is what the next lines need.
  for i = stack.length() - 1; i >= 0; i = i - 1 {
    if stack[i] is Text(quote) && quote.multiline {
      return Text(quote)
    }
  }
  match stack.last() {
    Some(Comment(depth, doc)) => Comment(depth, doc)
    _ => Code
  }
}

///|
/// Opens a bracket; inside an interpolation it is a frame of its own, so the
/// interpolation's own closer and `:` count only outside brackets.
fn nest(stack : Array[Frame]) -> Unit {
  if stack.last() is Some(Interpolated(_) | Nested) {
    stack.push(Nested)
  }
}

///|
/// Closes a bracket opened by `nest`.
fn unnest(stack : Array[Frame]) -> Unit {
  if stack.last() is Some(Nested) {
    ignore(stack.pop())
  }
}

///|
fn trailing_backslashes(line : StringView) -> Int32 {
  let mut count = 0
  let mut i = line.length() - 1
  while i >= 0 && line[i] == '\\' {
    count += 1
    i -= 1
  }
  count
}

///|
fn Config::comment(
  self : Config,
  line : StringView,
  at : Int32,
  depth : Int32,
  doc : Bool,
  stack : Array[Frame],
  sink : @syntax.TokenSink,
) -> Int32 {
  let tag = if doc { doc_comment } else { comment }
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '*' && i + 1 < n && line[i + 1] == '/' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, tag)
        ignore(stack.pop())
        return i
      }
      continue
    }
    if self.nested_comments && line[i] == '/' && i + 1 < n && line[i + 1] == '*' {
      depth += 1
      i += 2
      continue
    }
    i += 1
  }
  sink.push(at, n, tag)
  stack[stack.length() - 1] = Comment(depth, doc)
  n
}

///|
/// The body of a string, up to its end, an escape or an interpolation.
fn Config::text(
  self : Config,
  line : StringView,
  at : Int32,
  quote : Quote,
  stack : Array[Frame],
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  for i = at; i < n; {
    if starts(line, i, quote.close) {
      if quote.escapes is Doubled && i + 1 < n && line[i + 1] == line[i] {
        sink.push(at, i, string)
        sink.push(i, i + 2, escape)
        return i + 2
      }
      let end = i + quote.close.length()
      sink.push(at, end, string)
      ignore(stack.pop())
      return end
    }
    let c = line[i]
    if c == '\\' && quote.escapes is Backslash {
      sink.push(at, i, string)
      let end = escape_end(line, i)
      sink.push(i, end, escape)
      return end
    }
    match quote.interpolation {
      Dollar if c == '$' && i + 1 < n => {
        if self.dialect == Scala && line[i + 1] == '$' {
          // Scala writes a literal `$` as `$$`.
          sink.push(at, i, string)
          sink.push(i, i + 2, escape)
          return i + 2
        }
        if line[i + 1] == '{' {
          sink.push(at, i, string)
          sink.push(i, i + 2, escape)
          stack.push(Interpolated(Dollar))
          return i + 2
        }
        if is_letter(line[i + 1]) {
          sink.push(at, i, string)
          sink.push(i, i + 1, escape)
          let end = word_end(line, i + 1, dollar=false)
          sink.push(i + 1, end, readonly_caps(line[i + 1:end], variable))
          return end
        }
      }
      Brace if c == '{' => {
        sink.push(at, i, string)
        if i + 1 < n && line[i + 1] == '{' {
          sink.push(i, i + 2, escape)
          return i + 2
        }
        sink.push(i, i + 1, escape)
        stack.push(Interpolated(Brace))
        return i + 1
      }
      Brace if c == '}' && i + 1 < n && line[i + 1] == '}' => {
        sink.push(at, i, string)
        sink.push(i, i + 2, escape)
        return i + 2
      }
      Backtick if c == '`' && i + 1 < n && line[i + 1] == '`' => {
        sink.push(at, i, string)
        sink.push(i, i + 2, escape)
        stack.push(Interpolated(Backtick))
        return i + 2
      }
      _ => ()
    }
    continue i + 1
  }
  sink.push(at, n, string)
  n
}

///|
/// The end of the escape sequence whose `\` is at `i`.
fn escape_end(line : StringView, i : Int32) -> Int32 {
  let n = line.length()
  guard i + 1 < n else { return n }
  match line[i + 1] {
    'u' if i + 2 < n && line[i + 2] == '{' => {
      let mut j = i + 3
      while j < n && is_hex(line[j]) {
        j += 1
      }
      if j < n && line[j] == '}' {
        j + 1
      } else {
        j
      }
    }
    'u' => hex_run(line, i + 2, 4)
    'U' => hex_run(line, i + 2, 8)
    'x' => hex_run(line, i + 2, 8)
    '0'..<='7' => {
      let mut j = i + 2
      while j < n && j < i + 4 && line[j] is ('0'..<='7') {
        j += 1
      }
      j
    }
    c if c.is_leading_surrogate() && i + 2 < n => i + 3
    _ => i + 2
  }
}

///|
fn hex_run(line : StringView, from : Int32, most : Int32) -> Int32 {
  let mut j = from
  while j < line.length() && j < from + most && is_hex(line[j]) {
    j += 1
  }
  j
}

///|
fn is_hex(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
fn is_letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn is_word_start(c : UInt16, dollar~ : Bool) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0xa1 || (dollar && c == '$')
}

///|
fn is_word_part(c : UInt16, dollar~ : Bool) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '0'..<='9') ||
  c >= 0xa1 ||
  (dollar && c == '$')
}

///|
fn word_end(line : StringView, from : Int32, dollar~ : Bool) -> Int32 {
  let mut i = from
  while i < line.length() && is_word_part(line[i], dollar~) {
    i += 1
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
fn starts(line : StringView, at : Int32, text : String) -> Bool {
  let len = text.length()
  if at < 0 || at + len > line.length() {
    return false
  }
  for k in 0..<len {
    if line[at + k] != text[k] {
      return false
    }
  }
  true
}

///|
/// Whether `rest`, after spaces, opens a call: `(`.
fn is_call(rest : StringView) -> Bool {
  let i = skip_spaces(rest, 0)
  i < rest.length() && rest[i] == '('
}

///|
/// A call, or in Kotlin and Scala a call with a trailing lambda: `run {`.
fn Config::is_call(self : Config, rest : StringView) -> Bool {
  let i = skip_spaces(rest, 0)
  i < rest.length() &&
  (rest[i] == '(' || (self.trailing_lambdas && rest[i] == '{'))
}

///|
/// After a `<` at `from - 1`, the index just past its matching `>` when the
/// text between can only be type arguments: names, `::`, `.`, `,`, `?`,
/// `*`, `&`, `[]`, nested `<>` and default arguments. `i < n;` and
/// `a < b && c > d` are comparisons.
fn generic_end(line : StringView, from : Int32) -> Int32? {
  let n = line.length()
  let mut depth = 1
  for i = from; i < n; i = i + 1 {
    match line[i] {
      '<' => depth += 1
      '>' => {
        depth -= 1
        if depth == 0 {
          return Some(i + 1)
        }
      }
      'a'..<='z'
      | 'A'..<='Z'
      | '0'..<='9'
      | '_'
      | '$'
      | ' '
      | '\t'
      | ','
      | '.'
      | ':'
      | '*'
      | '?'
      | '['
      | ']' => ()
      '&' | '=' if i + 1 < n && line[i + 1] != line[i] => ()
      _ => return None
    }
  }
  None
}

///|
/// `FOO` and `MAX_SIZE` are constants by convention.
fn is_all_caps(word : StringView) -> Bool {
  let mut letters = 0
  for c in word {
    match c {
      'A'..<='Z' => letters += 1
      '0'..<='9' | '_' => ()
      _ => return false
    }
  }
  letters >= 2
}

///|
fn readonly_caps(word : StringView, tag : @syntax.Tag) -> @syntax.Tag {
  if is_all_caps(word) {
    tag.add(Readonly)
  } else {
    tag
  }
}

///|
/// `Name` and `T`, but not `NAME`.
fn is_pascal(word : StringView) -> Bool {
  guard word.length() > 0 && word[0] is ('A'..<='Z') else { return false }
  if word.length() == 1 {
    return true
  }
  for c in word {
    if c is ('a'..<='z') {
      return true
    }
  }
  false
}

///|
fn Config::is_type_name(self : Config, word : StringView) -> Bool {
  (self.upper_types && word[0] is ('A'..<='Z')) ||
  (self.pascal_types && is_pascal(word)) ||
  (self.c_types && word.length() > 2 && word.has_suffix("_t"))
}

///|
/// One token of code at `at`, which is not a space. Returns its end.
fn Config::code(
  self : Config,
  line : StringView,
  at : Int32,
  stack : Array[Frame],
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let c = line[at]
  if c is (' ' | '\t' | '\u{0B}' | '\u{0C}') {
    return skip_spaces(line, at + 1)
  }
  let line_start = cx.line_start
  cx.line_start = false
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  // Comments.
  if c == '/' && next == '/' {
    let doc = (starts(line, at, "///") && !starts(line, at, "////")) ||
      starts(line, at, "//!")
    sink.push(at, n, if doc { doc_comment } else { comment })
    return n
  }
  if c == '/' && next == '*' {
    let doc = starts(line, at, "/**") &&
      !(at + 3 < n && line[at + 3] is ('/' | '*'))
    sink.push(at, at + 2, if doc { doc_comment } else { comment })
    stack.push(Comment(1, doc))
    return at + 2
  }
  if c == '#' {
    if self.hash_comments {
      sink.push(at, n, comment)
      return n
    }
    if self.preprocessor && line_start {
      return directive(line, at, cx, sink)
    }
  }
  // Strings and characters.
  if self.string_start(line, at) is Some((length, quote)) {
    sink.push(at, at + length, string)
    stack.push(Text(quote))
    cx.settle()
    cx.prev = Other
    return at + length
  }
  if self.character(line, at, sink) is Some(end) {
    cx.settle()
    cx.prev = Other
    return end
  }
  // Interpolations close.
  match stack.last() {
    Some(Interpolated(Brace)) if c == ':' && next != ':' => {
      // A C# format specifier: `{x:D2}`. A `:` inside brackets in the
      // interpolation is code, and the frame on top is then `Nested`.
      let mut j = at + 1
      while j < n && !(line[j] is ('}' | '"')) {
        j += 1
      }
      sink.push(at, j, string)
      return j
    }
    Some(Interpolated(Dollar | Brace)) if c == '}' => {
      sink.push(at, at + 1, escape)
      ignore(stack.pop())
      cx.prev = Other
      return at + 1
    }
    Some(Interpolated(Backtick)) if c == '`' && next == '`' => {
      sink.push(at, at + 2, escape)
      ignore(stack.pop())
      cx.prev = Other
      return at + 2
    }
    _ => ()
  }
  if c == '@' {
    return self.at_sign(line, at, cx, sink)
  }
  // Numbers.
  if c is ('0'..<='9') ||
    (c == '.' && next is ('0'..<='9')) ||
    (self.dialect == Ceylon && c is ('#' | '$') && is_hex(next)) {
    let end = self.number_end(line, at)
    sink.push(at, end, number)
    cx.settle()
    cx.prev = Other
    return end
  }
  if is_word_start(c, dollar=self.dollar_names) {
    let end = word_end(line, at + 1, dollar=self.dollar_names)
    return self.word(line, at, end, cx, sink)
  }
  self.symbol(line, at, line_start, stack, cx, sink)
}

///|
/// A preprocessor directive: `#name` is meta, an `#include <path>` is a
/// string, and the text after most directives is code.
fn directive(
  line : StringView,
  at : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let start = skip_spaces(line, at + 1)
  let end = word_end(line, start, dollar=false)
  sink.push(at, end, meta)
  cx.prev = Start
  match line[start:end] {
    "include" | "import" | "include_next" => {
      let i = skip_spaces(line, end)
      if i < n && line[i] == '<' {
        let mut j = i + 1
        while j < n && line[j] != '>' {
          j += 1
        }
        let close = if j < n { j + 1 } else { n }
        sink.push(i, close, string)
        return close
      }
    }
    "define" => cx.expect = MacroName
    "region" | "endregion" => {
      let i = skip_spaces(line, end)
      sink.push(i, n, meta)
      return n
    }
    "pragma"
    | "error"
    | "warning"
    | "line"
    | "nullable"
    | "version"
    | "extension" => {
      // The rest is meta up to a comment, which may span lines.
      let i = skip_spaces(line, end)
      let mut j = i
      while j < n && !starts(line, j, "/*") && !starts(line, j, "//") {
        j += 1
      }
      let mut k = j
      while k > i && line[k - 1] is (' ' | '\t') {
        k -= 1
      }
      sink.push(i, k, meta)
      return j
    }
    _ => ()
  }
  end
}

///|
/// `@`: an annotation, an Objective-C keyword or literal, or a C# verbatim
/// name.
fn Config::at_sign(
  self : Config,
  line : StringView,
  at : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  if is_letter(next) {
    let end = word_end(line, at + 1, dollar=false)
    if self.words.get(line[at:end].to_owned()) is Some(word) {
      return self.keyword(line, at, end, word, cx, sink)
    }
    match self.at {
      Annotation => {
        let mut end = end
        while end + 1 < n && line[end] == '.' && is_letter(line[end + 1]) {
          end = word_end(line, end + 1, dollar=false)
        }
        sink.push(at, end, meta)
        cx.prev = Start
        return end
      }
      VerbatimName => {
        sink.push(at, end, variable)
        cx.settle()
        cx.prev = Ident
        return end
      }
      ObjectiveC | Plain => ()
    }
  }
  if self.at is ObjectiveC && next is ('0'..<='9') {
    let end = self.number_end(line, at + 1)
    sink.push(at, end, number)
    cx.prev = Other
    return end
  }
  sink.push(at, at + 1, punctuation)
  cx.prev = Other
  at + 1
}

///|
fn Config::number_end(self : Config, line : StringView, at : Int32) -> Int32 {
  let view = line[at:]
  let length = lexmatch view with longest {
    (
      re"^(?:0[xX][0-9a-fA-F_']*(?:\.[0-9a-fA-F_']*)?(?:[pP][+\-]?[0-9_]+)?|0[bB][01_']*|[0-9][0-9_']*(?:\.[0-9][0-9_']*)?(?:[eE][+\-]?[0-9][0-9_]*)?|\.[0-9][0-9_']*(?:[eE][+\-]?[0-9][0-9_]*)?)[a-zA-Z0-9_]*" as s,
      after=_,
    ) => s.length()
    (re"^[#$][0-9a-fA-F_]+[a-zA-Z]?" as s, after=_) => s.length()
    _ => 1
  }
  // Only C++ separates digits with `'`.
  if !self.digit_quotes {
    for i in 0..<length {
      if view[i] == '\'' {
        return at + i
      }
    }
  }
  at + length
}

///|
/// A name: a keyword, a declaration, a call, a member, a type or a
/// variable.
fn Config::word(
  self : Config,
  line : StringView,
  at : Int32,
  end : Int32,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let word = line[at:end]
  let rest = line[end:]
  // An Objective-C message: `[receiver selector]`.
  if self.at is ObjectiveC &&
    cx.brackets > 0 &&
    cx.prev is (Ident | TypeLike | Close) &&
    !is_call(rest) {
    sink.push(at, end, function)
    cx.prev = Other
    return end
  }
  if !(cx.prev is Dot) && self.words.get(word.to_owned()) is Some(kind) {
    return self.keyword(line, at, end, kind, cx, sink)
  }
  // `ns::` and `Type::` qualifiers leave the context as it was.
  if self.namespaces && starts(rest, 0, "::") {
    sink.push(at, end, if self.is_type_name(word) { type_ } else { meta })
    return end
  }
  let tag = self.classify(word, rest, cx)
  sink.push(at, end, tag)
  cx.prev = match tag.token_type() {
    Type => TypeLike
    Variable if !tag.has(Declaration) => Ident
    // `<` right after a function's name opens its type arguments:
    // `Swap<T>(`, `make_unique<T>(`.
    Function if rest is ['<', ..] => Ident
    _ => Other
  }
  end
}

///|
fn Config::classify(
  self : Config,
  word : StringView,
  rest : StringView,
  cx : Cx,
) -> @syntax.Tag {
  let after_dot = cx.prev is (Dot | Arrow)
  if cx.generic > 0 {
    return if self.is_call(rest) && !self.is_type_name(word) {
      function
    } else {
      type_
    }
  }
  match cx.expect {
    Path => return meta
    TypeName => {
      cx.expect = Nothing
      return type_.add(Declaration)
    }
    FunctionName => {
      // `fun Type.name` and `fun List<T>.name` declare an extension.
      let receiver = rest is ['.', ..] ||
        (
          rest is ['<', ..] &&
          generic_end(rest, 1) is Some(close) &&
          close < rest.length() &&
          rest[close] == '.'
        )
      if receiver {
        return type_
      }
      cx.expect = Nothing
      return function.add(Declaration)
    }
    BindingName => {
      cx.expect = Nothing
      return readonly_caps(word, variable.add(Declaration))
    }
    MacroName => {
      cx.expect = Nothing
      return if rest is ['(', ..] {
        function.add(Declaration)
      } else {
        variable.add(Declaration).add(Readonly)
      }
    }
    AttributeName => {
      cx.expect = Nothing
      return meta
    }
    Nothing => ()
  }
  // Objective-C selectors: `name:` in a message or a method declaration,
  // and the first part of a message without arguments.
  if self.at is ObjectiveC && (cx.method_line || cx.brackets > 0) {
    let selector = rest is [':', ..] && !(rest is [':', ':', ..])
    if cx.method_line && cx.parens == 0 {
      if selector || !cx.selector_seen {
        cx.selector_seen = true
        return function.add(Declaration)
      }
      if cx.prev is Close {
        return variable.add(Declaration)
      }
    }
    if selector {
      return function
    }
  }
  if self.type_first && !after_dot && cx.prev is (TypeLike | Ident) {
    let i = skip_spaces(rest, 0)
    // `template <typename T> T twice(`: a name before a name is a type.
    if i > 0 &&
      i < rest.length() &&
      is_word_start(rest[i], dollar=self.dollar_names) &&
      !self.words.contains(
        rest[i:word_end(rest, i, dollar=self.dollar_names)].to_owned(),
      ) {
      return type_
    }
    // `T twice(` and `void Swap<T>(` declare a function.
    if i < rest.length() &&
      (
        rest[i] == '(' ||
        (
          rest[i] == '<' &&
          generic_end(rest, i + 1) is Some(close) &&
          is_call(rest[close:])
        )
      ) {
      return function.add(Declaration)
    }
    if self.dialect == CSharp &&
      i < rest.length() &&
      (rest[i] == '{' || starts(rest, i, "=>")) {
      return property.add(Declaration)
    }
    return readonly_caps(word, variable.add(Declaration))
  }
  let type_name = self.is_type_name(word)
  if cx.prev is Modifier && type_name && is_call(rest) {
    return function.add(Declaration)
  }
  let generic_call = rest is ['<', ..] &&
    generic_end(rest, 1) is Some(close) &&
    self.is_call(rest[close:])
  if self.is_call(rest) || generic_call {
    if after_dot {
      return function
    }
    if cx.prev is New || (self.constructor_calls && type_name) {
      return type_
    }
    return function
  }
  if after_dot {
    return readonly_caps(word, property)
  }
  if type_name ||
    (
      rest is ['<', ..] &&
      !(cx.prev is (Dot | Arrow)) &&
      generic_end(rest, 1) is Some(_)
    ) {
    return type_
  }
  if self.c_types &&
    word.length() >= 2 &&
    word[0] == '_' &&
    word[1] is ('_' | 'A'..<='Z') {
    return builtin_variable
  }
  readonly_caps(word, variable)
}

///|
fn Config::keyword(
  _self : Config,
  line : StringView,
  at : Int32,
  end : Int32,
  kind : Word,
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let word = line[at:end]
  match kind {
    Keyword(next) => {
      sink.push(at, end, keyword)
      if cx.generic == 0 {
        match (cx.expect, next) {
          (Path, Nothing) if word == "static" => ()
          (BindingName | TypeName, Nothing) => ()
          _ => cx.expect = next
        }
      }
      cx.prev = Keyword
    }
    Modifier => {
      sink.push(at, end, keyword)
      cx.prev = Modifier
    }
    New => {
      sink.push(at, end, keyword)
      cx.settle()
      cx.prev = New
    }
    TypeKeyword => {
      sink.push(at, end, keyword)
      cx.prev = TypeLike
    }
    BuiltinType => {
      sink.push(at, end, builtin_type)
      if !(cx.expect is (BindingName | FunctionName)) {
        cx.settle()
      }
      cx.prev = TypeLike
    }
    Literal => {
      sink.push(at, end, keyword)
      cx.settle()
      cx.prev = Other
    }
    Constant => {
      sink.push(at, end, constant)
      cx.settle()
      cx.prev = Other
    }
    BuiltinVariable => {
      sink.push(at, end, builtin_variable)
      cx.settle()
      cx.prev = Other
    }
    BuiltinFunction => {
      sink.push(at, end, builtin_function)
      cx.settle()
      cx.prev = Other
    }
    SelfName => {
      sink.push(at, end, builtin_variable)
      cx.settle()
      cx.prev = Ident
    }
  }
  end
}

///|
/// Operators and punctuation.
fn Config::symbol(
  self : Config,
  line : StringView,
  at : Int32,
  line_start : Bool,
  stack : Array[Frame],
  cx : Cx,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  let c = line[at]
  let next = if at + 1 < n { line[at + 1] } else { 0 }
  fn punct(end : Int32, prev : Prev) {
    sink.push(at, end, punctuation)
    cx.prev = prev
    end
  }

  fn op(end : Int32, prev : Prev) {
    sink.push(at, end, operator)
    cx.prev = prev
    end
  }

  match c {
    '(' => {
      nest(stack)
      cx.parens += 1
      cx.settle()
      punct(at + 1, Other)
    }
    ')' => {
      unnest(stack)
      cx.parens -= 1
      cx.settle()
      punct(at + 1, Close)
    }
    '[' => {
      nest(stack)
      cx.brackets += 1
      let typed = cx.prev is TypeLike
      cx.settle()
      if self.dialect == CSharp && line_start {
        cx.expect = AttributeName
      }
      punct(at + 1, Open(typed))
    }
    ']' => {
      unnest(stack)
      cx.brackets -= 1
      cx.settle()
      punct(at + 1, if cx.prev is Open(true) { TypeLike } else { Close })
    }
    '{' => {
      nest(stack)
      cx.expect = Nothing
      punct(at + 1, Start)
    }
    '}' => {
      unnest(stack)
      cx.expect = Nothing
      punct(at + 1, Start)
    }
    ';' => {
      cx.expect = Nothing
      cx.generic = 0
      punct(at + 1, Start)
    }
    ',' => {
      if !(cx.expect is Path) {
        cx.settle()
      }
      punct(at + 1, Other)
    }
    ':' if next == ':' => punct(at + 2, cx.prev)
    ':' => {
      cx.settle()
      punct(at + 1, Start)
    }
    '.' if starts(line, at, "...") =>
      punct(at + 3, if cx.prev is TypeLike { TypeLike } else { Other })
    '.' if next == '.' => {
      let end = if at + 2 < n && line[at + 2] is ('<' | '=') {
        at + 3
      } else {
        at + 2
      }
      cx.settle()
      op(end, if self.dialect == Dart { Dot } else { Other })
    }
    '.' => {
      if !(cx.expect is (Path | FunctionName)) {
        cx.settle()
      }
      punct(at + 1, Dot)
    }
    '<' if cx.generic > 0 ||
      (
        (
          cx.prev is (TypeLike | Keyword | Modifier) ||
          (
            cx.prev is Ident &&
            at > 0 &&
            is_word_part(line[at - 1], dollar=true)
          )
        ) &&
        generic_end(line, at + 1) is Some(_)
      ) => {
      cx.generic += 1
      punct(at + 1, Other)
    }
    '>' if cx.generic > 0 => {
      cx.generic -= 1
      punct(at + 1, if cx.generic == 0 { TypeLike } else { Other })
    }
    '-' if next == '>' => {
      cx.settle()
      op(at + 2, if self.arrow_member { Arrow } else { Other })
    }
    '-' | '+' if line_start &&
      self.at is ObjectiveC &&
      skip_spaces(line, at + 1) < n &&
      line[skip_spaces(line, at + 1)] == '(' => {
      cx.method_line = true
      op(at + 1, Start)
    }
    '*' | '&' if self.pointers && cx.prev is TypeLike => op(at + 1, TypeLike)
    '*' if cx.expect is Path => op(at + 1, Other)
    '?' if next == ':' => {
      cx.settle()
      op(at + 2, Other)
    }
    '?' if next == '.' => {
      sink.push(at, at + 1, operator)
      sink.push(at + 1, at + 2, punctuation)
      cx.settle()
      cx.prev = Dot
      at + 2
    }
    '?' if self.nullable && cx.prev is TypeLike && next != '?' && next != ':' =>
      op(at + 1, TypeLike)
    '`' => {
      // A quoted name: `name`.
      let mut j = at + 1
      while j < n && line[j] != '`' {
        j += 1
      }
      if j < n && j > at + 1 {
        sink.push(at, j + 1, variable)
        cx.settle()
        cx.prev = Ident
        return j + 1
      }
      cx.settle()
      punct(at + 1, Other)
    }
    '+'
    | '-'
    | '*'
    | '/'
    | '%'
    | '='
    | '<'
    | '>'
    | '!'
    | '&'
    | '|'
    | '^'
    | '~'
    | '?' => {
      cx.settle()
      op(at + 1, Other)
    }
    '#' if self.dialect == Scala => {
      cx.settle()
      op(at + 1, Other)
    }
    _ => {
      cx.settle()
      let end = if c.is_leading_surrogate() && at + 1 < n {
        at + 2
      } else {
        at + 1
      }
      punct(end, Other)
    }
  }
}

///|
/// A character literal at `at`, written to `sink`; returns its end.
fn Config::character(
  self : Config,
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  guard self.characters else { return None }
  let n = line.length()
  let mut q = at
  if self.c_strings {
    if starts(line, q, "u8'") {
      q += 2
    } else if line[q] is ('L' | 'u' | 'U') && q + 1 < n && line[q + 1] == '\'' {
      q += 1
    }
  }
  guard q < n && line[q] == '\'' && q + 1 < n else { return None }
  let body = q + 1
  if line[body] == '\\' {
    let end = escape_end(line, body)
    if end < n && line[end] == '\'' {
      sink.push(at, body, string)
      sink.push(body, end, escape)
      sink.push(end, end + 1, string)
      return Some(end + 1)
    }
  } else if line[body] != '\'' {
    let close = if line[body].is_leading_surrogate() {
      body + 2
    } else {
      body + 1
    }
    if close < n && line[close] == '\'' {
      sink.push(at, close + 1, string)
      return Some(close + 1)
    }
  }
  // Scala's symbols: 'name.
  if self.dialect == Scala && is_letter(line[body]) {
    let end = word_end(line, body, dollar=false)
    sink.push(at, end, string)
    return Some(end)
  }
  None
}

///|
/// The opening of a string at `at`: its length, prefix included, and how
/// the string goes on.
fn Config::string_start(
  self : Config,
  line : StringView,
  at : Int32,
) -> (Int32, Quote)? {
  let n = line.length()
  let backslash = quote("\"", Backslash, NoInterpolation, false)
  match self.dialect {
    C | Cpp | ObjectiveC | ObjectiveCpp | Glsl | NesC => {
      if line[at] == '@' && self.at is ObjectiveC && starts(line, at + 1, "\"") {
        return Some((2, backslash))
      }
      let mut p = at
      if starts(line, p, "u8") {
        p += 2
      } else if line[p] is ('u' | 'U' | 'L') {
        p += 1
      }
      if self.digit_quotes && starts(line, p, "R\"") {
        // R"delim( ... )delim"
        let mut j = p + 2
        while j < n &&
              j < p + 18 &&
              !(line[j] is ('(' | ')' | '\\' | ' ' | '"')) {
          j += 1
        }
        if j < n && line[j] == '(' {
          let close = ")" + line[p + 2:j].to_owned() + "\""
          return Some(
            (j + 1 - at, quote(close, NoEscapes, NoInterpolation, true)),
          )
        }
      }
      if p < n && line[p] == '"' {
        return Some((p + 1 - at, backslash))
      }
      None
    }
    Java =>
      if starts(line, at, "\"\"\"") {
        Some((3, quote("\"\"\"", Backslash, NoInterpolation, true)))
      } else if line[at] == '"' {
        Some((1, backslash))
      } else {
        None
      }
    CSharp => {
      let mut p = at
      let mut dollar = false
      let mut verbatim = false
      while p < n && line[p] is ('$' | '@') {
        if line[p] == '$' {
          dollar = true
        } else {
          verbatim = true
        }
        p += 1
      }
      guard p < n && line[p] == '"' else { return None }
      let interpolation = if dollar { Brace } else { NoInterpolation }
      if starts(line, p, "\"\"\"") {
        Some((p + 3 - at, quote("\"\"\"", NoEscapes, interpolation, true)))
      } else if verbatim {
        Some((p + 1 - at, quote("\"", Doubled, interpolation, true)))
      } else {
        Some((p + 1 - at, quote("\"", Backslash, interpolation, false)))
      }
    }
    Kotlin =>
      if starts(line, at, "\"\"\"") {
        Some((3, quote("\"\"\"", NoEscapes, Dollar, true)))
      } else if line[at] == '"' {
        Some((1, quote("\"", Backslash, Dollar, false)))
      } else {
        None
      }
    Scala => {
      // An interpolator is any name right before the quote: s"", f"".
      let p = if is_letter(line[at]) {
        word_end(line, at, dollar=false)
      } else {
        at
      }
      guard p < n && line[p] == '"' else { return None }
      let prefixed = p > at
      let interpolation = if prefixed { Dollar } else { NoInterpolation }
      if starts(line, p, "\"\"\"") {
        Some((p + 3 - at, quote("\"\"\"", NoEscapes, interpolation, true)))
      } else {
        let escapes = if line[at:p] == "raw" { NoEscapes } else { Backslash }
        Some((p + 1 - at, quote("\"", escapes, interpolation, false)))
      }
    }
    Dart => {
      let raw = line[at] == 'r'
      let p = if raw { at + 1 } else { at }
      guard p < n && line[p] is ('"' | '\'') else { return None }
      let escapes = if raw { NoEscapes } else { Backslash }
      let interpolation = if raw { NoInterpolation } else { Dollar }
      let q = line[p:p + 1].to_owned()
      let triple = q + q + q
      if starts(line, p, triple) {
        Some((p + 3 - at, quote(triple, escapes, interpolation, true)))
      } else {
        Some((p + 1 - at, quote(q, escapes, interpolation, false)))
      }
    }
    Ceylon =>
      if starts(line, at, "\"\"\"") {
        Some((3, quote("\"\"\"", NoEscapes, NoInterpolation, true)))
      } else if line[at] == '"' {
        Some((1, quote("\"", Backslash, Backtick, true)))
      } else {
        None
      }
    Squirrel =>
      if starts(line, at, "@\"") {
        Some((2, quote("\"", Doubled, NoInterpolation, true)))
      } else if line[at] == '"' {
        Some((1, backslash))
      } else {
        None
      }
  }
}
