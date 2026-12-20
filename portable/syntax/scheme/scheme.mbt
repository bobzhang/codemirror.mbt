///|
/// Scheme as a `Mode[State]`. A string, a nested `#| |#` comment and a
/// datum commented out with `#;` can span lines; the state says which is
/// open and how deep.
///
/// Within a line: the symbol after `(` is a call, styled as a keyword for
/// special forms and standard macros and as a function otherwise; the
/// name `define` and its kin bind is a declaration; standard procedures
/// are built in. A quoted symbol is a read-only variable; `#t` and `#f`
/// are keywords and `#\c` is a character.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("scheme", initial=Code, tokenize_line~).with_folding([
    Brackets("(){}[]"),
    BlockComments("#|", "|#", nested=true),
    LineComments(";", docs=None),
  ])
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a string.
  Text
  /// Inside a `#| |#` comment, this many levels deep.
  Block(Int32)
  /// Inside a datum commented out with `#;`, this many brackets deep; at
  /// depth 0 the next datum is commented out. `quote` is the `"` or `|` of
  /// a string or symbol open inside it.
  Datum(depth~ : Int32, quote~ : UInt16?)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
/// Scan a string from `at` to its closing quote. Returns where the code
/// resumes and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let end = if i + 1 < n { i + 2 } else { n }
      sink.push(i, end, escape)
      i = end
      continue
    }
    sink.push(i, i + 1, string)
    i += 1
    if line[i - 1] == '"' {
      return (i, true)
    }
  }
  (n, false)
}

///|
/// Scan a `#| |#` comment from `at`, `depth` levels deep.
fn block(
  line : StringView,
  at : Int32,
  depth : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  while i < n {
    if line[i] == '#' && i + 1 < n && line[i + 1] == '|' {
      depth += 1
      i += 2
    } else if line[i] == '|' && i + 1 < n && line[i + 1] == '#' {
      depth -= 1
      i += 2
      if depth == 0 {
        sink.push(at, i, comment)
        return (i, Code)
      }
    } else {
      i += 1
    }
  }
  sink.push(at, n, comment)
  (n, Block(depth))
}

///|
/// Where a string or `|symbol|` that starts at `at` closes, or the end of
/// the line, and whether it closed there.
fn skip_quoted(line : StringView, at : Int32, quote : UInt16) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      i += 2
    } else if line[i] == quote {
      return (i + 1, true)
    } else {
      i += 1
    }
  }
  (n, false)
}

///|
fn is_delimiter(c : UInt16) -> Bool {
  c is (' ' | '\t' | '(' | ')' | '[' | ']' | '"' | ';')
}

///|
/// Whether `c` may continue a symbol, as in `1+` or `2d-vec`.
fn is_symbol_char(c : Char) -> Bool {
  !(c is (' ' | '\t' | '(' | ')' | '[' | ']' | '"' | ';' | '\'' | '`' | ','))
}

///|
/// Whether `token` is only datum prefixes, such as `'` or `#`, which belong
/// to the datum after them.
fn is_prefix(token : StringView) -> Bool {
  token is ("#u8" | "#U8") ||
  token.iter().all(c => c is ('#' | '\'' | '`' | ',' | '@'))
}

///|
/// Scan a commented-out datum from `at`, `depth` brackets deep, inside the
/// string or `|symbol|` that `quote` opened if any.
fn datum(
  line : StringView,
  at : Int32,
  depth : Int32,
  quote : UInt16?,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let n = line.length()
  let mut depth = depth
  let mut i = at
  if quote is Some(q) {
    let (end, closed) = skip_quoted(line, at, q)
    if !closed {
      sink.push(at, n, comment)
      return (n, Datum(depth~, quote~))
    }
    i = end
    if depth == 0 {
      sink.push(at, i, comment)
      return (i, Code)
    }
  }
  while i < n {
    match line[i] {
      ' ' | '\t' if depth == 0 => i += 1
      '(' | '[' => {
        depth += 1
        i += 1
      }
      ')' | ']' => {
        if depth == 0 {
          sink.push(at, i, comment)
          return (i, Code)
        }
        depth -= 1
        i += 1
        if depth == 0 {
          sink.push(at, i, comment)
          return (i, Code)
        }
      }
      '"' | '|' as q => {
        let (end, closed) = skip_quoted(line, i + 1, q)
        if !closed {
          sink.push(at, n, comment)
          return (n, Datum(depth~, quote=Some(q)))
        }
        i = end
        if depth == 0 {
          sink.push(at, i, comment)
          return (i, Code)
        }
      }
      ';' => {
        sink.push(at, n, comment)
        return (n, Datum(depth~, quote=None))
      }
      // A character such as `#\(` or `#\"`.
      '#' if depth > 0 && i + 1 < n && line[i + 1] == '\\' => i += 3
      _ =>
        if depth == 0 {
          // An atom, or the prefix of a datum such as `'` or `#`.
          let start = i
          i = if line[i] == '#' && i + 1 < n && line[i + 1] == '\\' {
            (i + 3).min(n)
          } else {
            i + 1
          }
          while i < n && !is_delimiter(line[i]) && line[i] != '|' {
            i += 1
          }
          if i < n && is_prefix(line[start:i]) {
            continue
          }
          sink.push(at, i, comment)
          return (i, Code)
        } else {
          i += 1
        }
    }
  }
  sink.push(at, n, comment)
  (n, Datum(depth~, quote=None))
}

///|
/// The list a form opens next.
priv enum Binds {
  Nothing
  /// A `lambda`'s parameters.
  Parameters
  /// A `let`'s bindings.
  Bindings
}

///|
fn binds(word : StringView) -> Binds {
  binding_forms.get(word).unwrap_or(Nothing)
}

///|
let binding_forms : @syntax.WordMap[Binds] = @syntax.WordMap::new([
  (["lambda", "λ", "opt-lambda", "named-lambda"], Parameters),
  (
    [
      "let", "let*", "letrec", "letrec*", "let-values", "let*-values", "let-syntax",
      "letrec-syntax", "fluid-let", "parameterize", "do",
    ],
    Bindings,
  ),
])

///|
/// What a definition form binds.
fn declares(word : StringView) -> @syntax.Tag? {
  match word {
    "define" | "define-values" | "define-record-type" =>
      Some(variable.add(Declaration))
    "define-syntax" | "define-macro" | "defmacro" =>
      Some(function.add(Declaration))
    _ => None
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Text =>
      match quoted(line, 0, sink) {
        (end, true) => end
        _ => return Text
      }
    Block(depth) =>
      match block(line, 0, depth, sink) {
        (end, Code) => end
        (_, next) => return next
      }
    Datum(depth~, quote~) =>
      match datum(line, 0, depth, quote, sink) {
        (end, Code) => end
        (_, next) => return next
      }
  }
  // The token before was an opening bracket: the next symbol is called.
  let mut head = false
  // What the definition form before binds; `(define (f x) ...)` binds a
  // function.
  let mut declaring : @syntax.Tag? = None
  // The token before was a quote: the next symbol is data.
  let mut quote = false
  // Brackets open on this line, counted from its start.
  let mut depth = 0
  // A `lambda` or `let` form waits for its parameter or binding list.
  let mut pending : Binds = Nothing
  // The depth of the open parameter list or `let` binding list.
  let mut bindings : Int32? = None
  // The depth of a quoted list: inside it, symbols are data.
  let mut data : Int32? = None
  for at = start, view = line[start:] {
    let called = head
    head = false
    let defining = declaring
    declaring = None
    let quoted_symbol = quote
    quote = false
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => {
        head = called
        declaring = defining
        continue at + s.length(), rest
      }
      (re"^;.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^#\|", after=_) => {
        let (end, next) = block(line, at, 0, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^#;", after=_) => {
        sink.push(at, at + 2, comment)
        let (end, next) = datum(line, at + 2, 0, None, sink)
        guard next is Code else { return next }
        continue end, line[end:]
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let (end, closed) = quoted(line, at + 1, sink)
        guard closed else { return Text }
        continue end, line[end:]
      }
      (re"^[(\[]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        if quoted_symbol && data is None {
          data = Some(depth)
        }
        head = data is None
        // `(define (f x) ...)`: the name inside is a function, and its
        // parameters follow it.
        if defining is Some(_) {
          declaring = Some(function.add(Declaration))
          pending = Parameters
        }
        match pending {
          Parameters | Bindings if defining is None => {
            head = false
            bindings = Some(depth)
            pending = Nothing
          }
          Parameters | Bindings => {
            bindings = Some(depth)
            pending = Nothing
          }
          Nothing =>
            // Each binding of a `let`, or a parameter with a default,
            // starts with the name it binds.
            if bindings is Some(b) && depth == b + 1 {
              head = false
              declaring = Some(variable.add(Declaration))
            }
        }
        continue at + 1, rest
      }
      (re"^#(?:[uU]8)?[(]" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end - 1, meta)
        sink.push(end - 1, end, punctuation)
        // A vector is a literal: its elements are data.
        depth += 1
        if data is None {
          data = Some(depth)
        }
        continue end, rest
      }
      (re"^[)\]]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth -= 1
        if bindings is Some(b) && depth < b {
          bindings = None
        }
        if data is Some(d) && depth < d {
          data = None
        }
        pending = Nothing
        continue at + 1, rest
      }
      (re"^(?:,@|[',`])" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        quote = s == "'"
        continue end, rest
      }
      (re"^#(?:true|false|[tTfF])", after=rest) => {
        let end = at + view.length() - rest.length()
        sink.push(at, end, keyword)
        continue end, rest
      }
      (
        re"^#\\(?:x[0-9a-fA-F]+|alarm|backspace|delete|escape|newline|null|return|space|tab|.)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, string)
        continue end, rest
      }
      (
        re"^(?:#[eEiI])?#[xX](?:#[eEiI])?[+\-]?[0-9a-fA-F]+(?:/[0-9a-fA-F]+)?" as s,
        after=rest,
      ) =>
        // `1+` and `2d-vec` are symbols.
        if !(rest is [c, ..] && is_symbol_char(c)) {
          let end = at + s.length()
          sink.push(at, end, number)
          continue end, rest
        }
      (
        re"^(?:#[eEiI])?(?:#[bBoOdD])?(?:#[eEiI])?[+\-]?(?:[0-9]+(?:/[0-9]+|\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?" as s,
        after=rest,
      ) =>
        // `1+` and `2d-vec` are symbols.
        if !(rest is [c, ..] && is_symbol_char(c)) {
          let end = at + s.length()
          sink.push(at, end, number)
          continue end, rest
        }
      (re"^\|[^|]*\|" as s, after=rest) => {
        let end = at + s.length()
        let tag = if quoted_symbol || data is Some(_) {
          variable.add(Readonly)
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      _ => ()
    }
    // A symbol.
    lexmatch view with longest {
      (re"^[a-zA-Z0-9!$%&*+\-./:<=>?@\^_~\u{a1}-\u{10ffff}]+" as s, after=rest) => {
        let end = at + s.length()
        let tag = if quoted_symbol || data is Some(_) {
          variable.add(Readonly)
        } else if defining is Some(tag) {
          tag
        } else if called && keyword_word(s) {
          declaring = declares(s)
          pending = binds(s)
          keyword
        } else if pending is Bindings {
          // A named `let`.
          function.add(Declaration)
        } else if bindings is Some(b) && depth == b {
          variable.add(Declaration)
        } else if called && builtin_word(s) {
          function.add(Builtin)
        } else if called {
          function
        } else if builtin_word(s) {
          variable.add(Builtin)
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
      _ => break
    }
  }
  Code
}
