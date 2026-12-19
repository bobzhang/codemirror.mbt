///|
/// Tiki wiki markup as a `Mode[State]`.
///
/// Block rules apply at the start of a line: `!` headings, `*`, `#` and `+`
/// list markers, `---` rules. Inline markup is formatting (`__bold__`,
/// `''italic''`, `===underline===`, `--deleted--`, `-=title=-`,
/// `-+monospace+-`), links (`((Wiki Page))`, `[url|label]`), tables
/// (`||a|b||`), centered text (`::text::`), boxes (`^text^`), no-parse and
/// preformatted sections (`~np~`, `~pp~`) and plugins
/// (`{NAME(param="v")}body{NAME}`). Tables, centered text, boxes, raw
/// sections and plugin calls continue on the next line.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "tiki",
    initial={ table: false, centered: false, boxed: false, inside: Markup, },
    tokenize_line~,
  )
}

///|
/// The Tiki mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts: which spanning constructs are open, and what the
/// text is inside.
#derive(Eq, Hash, Debug)
struct State {
  table : Bool
  centered : Bool
  boxed : Bool
  inside : Inside
}

///|
#derive(Eq, Hash, Debug)
priv enum Inside {
  Markup
  /// `~np~ ... ~/np~`: text that is not parsed.
  NoParse
  /// `~pp~ ... ~/pp~`: preformatted text.
  Preformatted
  /// A plugin's parameters, up to its `}`.
  Plugin
  /// A quoted parameter value opened by this quote.
  Quoted(Char)
}

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let strong : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
let deleted : @syntax.Tag = @syntax.Tag::new(Deleted)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
/// Inline pairs closed on the same line: opener, closer, tag.
let pairs : ReadOnlyArray[(String, String, @syntax.Tag)] = [
  ("__", "__", strong),
  ("''", "''", emphasis),
  ("===", "===", emphasis),
  ("-=", "=-", heading),
  ("-+", "+-", string),
  ("--", "--", deleted),
  ("((", "))", link),
]

///|
/// The rest of a raw section from `start`, through its `close`. Returns the
/// end, or `None` when the section continues.
fn raw(
  line : StringView,
  start : Int32,
  close : String,
  body : @syntax.Tag?,
  sink : @syntax.TokenSink,
) -> Int32? {
  match line[start:].find(close) {
    Some(j) => {
      if body is Some(t) {
        sink.push(start, start + j, t)
      }
      sink.push(start + j, start + j + close.length(), meta)
      Some(start + j + close.length())
    }
    None => {
      if body is Some(t) {
        sink.push(start, line.length(), t)
      }
      None
    }
  }
}

///|
/// A quoted parameter value from `start`, after its quote.
fn quoted(
  line : StringView,
  start : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> Int32? {
  let q = quote.to_int().to_uint16()
  let mut i = start
  while i < line.length() && line[i] != q {
    i += 1
  }
  if i < line.length() {
    sink.push(start, i + 1, string)
    Some(i + 1)
  } else {
    sink.push(start, line.length(), string)
    None
  }
}

///|
/// A plugin's parameters from `start`. Returns the end of its `}` and
/// `Markup`, or the line end and what continues.
fn plugin(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Inside) {
  let n = line.length()
  let mut i = start
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '}' => {
        sink.push(i, i + 1, tag)
        return (i + 1, Markup)
      }
      '(' | ')' | ',' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      '"' | '\'' => {
        let q = c.to_int().unsafe_to_char()
        sink.push(i, i + 1, string)
        match quoted(line, i + 1, q, sink) {
          Some(end) => i = end
          None => return (n, Quoted(q))
        }
      }
      '=' => {
        let end = if i + 1 < n && line[i + 1] == '>' { i + 2 } else { i + 1 }
        sink.push(i, end, operator)
        // An unquoted value runs to a space, `,`, `)` or `}`.
        let mut j = end
        while j < n && !(line[j] is (' ' | '\t' | ',' | ')' | '}' | '"' | '\'')) {
          j += 1
        }
        sink.push(end, j, string)
        i = j
      }
      _ => {
        let mut j = i
        while j < n &&
              !(line[j]
              is (' ' | '\t' | '=' | '(' | ')' | ',' | '}' | '"' | '\'')) {
          j += 1
        }
        sink.push(i, j, attribute)
        i = j
      }
    }
  }
  (n, Plugin)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut table = state.table
  let mut centered = state.centered
  let mut boxed = state.boxed
  let mut i = 0
  fn stay(inside : Inside) -> State {
    { table, centered, boxed, inside, }
  }

  match state.inside {
    Markup => ()
    NoParse =>
      match raw(line, 0, "~/np~", None, sink) {
        Some(end) => i = end
        None => return state
      }
    Preformatted =>
      match raw(line, 0, "~/pp~", Some(string), sink) {
        Some(end) => i = end
        None => return state
      }
    Plugin => {
      let (end, inside) = plugin(line, 0, sink)
      if !(inside is Markup) {
        return stay(inside)
      }
      i = end
    }
    Quoted(q) => {
      let end = match quoted(line, 0, q, sink) {
        Some(end) => end
        None => return state
      }
      let (end, inside) = plugin(line, end, sink)
      if !(inside is Markup) {
        return stay(inside)
      }
      i = end
    }
  }
  if i == 0 && n > 0 && state.inside is Markup {
    match line[0] {
      '!' => {
        sink.push(0, n, heading)
        return stay(Markup)
      }
      '*' | '#' | '+' => {
        while i < n && line[i] is ('*' | '#' | '+') {
          i += 1
        }
        sink.push(0, i, punctuation)
      }
      '-' if line.has_prefix("---") && line.iter().all(c => c == '-') => {
        sink.push(0, n, punctuation)
        return stay(Markup)
      }
      _ => ()
    }
  }
  while i < n {
    let c = line[i]
    let rest = line[i:]
    if c is ('~' | '{' | '|' | ':' | '^' | '[' | '%') {
      if rest.has_prefix("~np~") {
        sink.push(i, i + 4, meta)
        match raw(line, i + 4, "~/np~", None, sink) {
          Some(end) => i = end
          None => return stay(NoParse)
        }
        continue
      }
      if rest.has_prefix("~pp~") {
        sink.push(i, i + 4, meta)
        match raw(line, i + 4, "~/pp~", Some(string), sink) {
          Some(end) => i = end
          None => return stay(Preformatted)
        }
        continue
      }
      if c == '{' {
        // `{NAME(`, `{img `, `{NAME}` or `{/div}`.
        let mut j = i + 1
        if j < n && line[j] == '/' {
          j += 1
        }
        while j < n && !(line[j] is (' ' | '\t' | '(' | '}' | '=' | '"' | '\'')) {
          j += 1
        }
        if j > i + 1 {
          sink.push(i, j, tag)
          let (end, inside) = plugin(line, j, sink)
          if !(inside is Markup) {
            return stay(inside)
          }
          i = end
          continue
        }
      }
      if rest.has_prefix("||") {
        sink.push(i, i + 2, punctuation)
        table = !table
        i += 2
        continue
      }
      if c == '|' && table {
        sink.push(i, i + 1, punctuation)
        i += 1
        continue
      }
      if rest.has_prefix("::") {
        sink.push(i, i + 2, punctuation)
        centered = !centered
        i += 2
        continue
      }
      if c == '^' {
        sink.push(i, i + 1, punctuation)
        boxed = !boxed
        i += 1
        continue
      }
      if c == '[' {
        let end = match rest.find("]") {
          Some(j) => i + j + 1
          None => n
        }
        sink.push(i, end, link)
        i = end
        continue
      }
      if rest.has_prefix("%%%") {
        sink.push(i, i + 3, punctuation)
        i += 3
        continue
      }
    }
    let pair = pairs.iter().find_first(p => rest.has_prefix(p.0[:]))
    match pair {
      Some((open, close, t)) => {
        let from = i + open.length()
        let end = match line[from:].find(close) {
          Some(j) => from + j + close.length()
          None => n
        }
        sink.push(i, end, t)
        i = end
      }
      None => i += 1
    }
  }
  stay(Markup)
}
