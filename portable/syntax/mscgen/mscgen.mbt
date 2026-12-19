///|
/// Mscgen message sequence charts and their Xù and MsGenny dialects as a
/// `Mode[State]`. The dialect is fixed when the mode is built.
///
/// Block comments, strings and an attribute list (`[label="x", ...]`) may
/// span lines; the state records which is open. Arcs (`->`, `=>>`, `---`,
/// `...`) are operators, box kinds and inline expressions are keywords, chart
/// options (`hscale`, `arcgradient`) are properties, attributes are
/// attributes and entity names are variables. MsGenny has no attribute
/// lists; its `: label` text up to `,` or `;` is a string.
pub fn mode(dialect~ : Dialect = Mscgen) -> @syntax.Mode[State] {
  let name = match dialect {
    Mscgen => "mscgen"
    Xu => "xu"
    Msgenny => "msgenny"
  }
  @syntax.Mode::new(name, initial=Normal(false), tokenize_line=(
    line,
    state,
    sink,
  ) => tokenize_line(dialect, line, state, sink))
}

///|
/// Mscgen with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Mscgen, or one of the languages built on it.
#derive(Eq, Debug)
pub(all) enum Dialect {
  Mscgen
  /// Mscgen with inline expressions (`alt`, `loop`) and more attributes.
  Xu
  /// Xù with a terser syntax: no `msc`, no attribute lists, `: labels`.
  Msgenny
}

///|
/// Where a line starts. Each case says whether an attribute list is open.
#derive(Eq, Hash, Debug)
enum State {
  Normal(Bool)
  BlockComment(Bool)
  Quoted(Bool)
}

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
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// The tag of a word, matched in lowercase.
fn word_tag(
  dialect : Dialect,
  word : String,
  in_attributes : Bool,
) -> @syntax.Tag {
  match word {
    "msc" if dialect != Msgenny => keyword
    "xu" if dialect == Xu => keyword
    "note" | "abox" | "rbox" | "box" => keyword
    "alt"
    | "else"
    | "opt"
    | "break"
    | "par"
    | "seq"
    | "strict"
    | "neg"
    | "critical"
    | "ignore"
    | "consider"
    | "assert"
    | "loop"
    | "ref"
    | "exc" if dialect != Mscgen => keyword
    "hscale" | "width" | "arcgradient" | "wordwraparcs" => property
    "wordwrapentities" | "watermark" if dialect != Mscgen => property
    "true" | "false" | "on" | "off" => constant
    "auto" if dialect != Mscgen => constant
    "label"
    | "idurl"
    | "id"
    | "url"
    | "linecolor"
    | "linecolour"
    | "textcolor"
    | "textcolour"
    | "textbgcolor"
    | "textbgcolour"
    | "arclinecolor"
    | "arclinecolour"
    | "arctextcolor"
    | "arctextcolour"
    | "arctextbgcolor"
    | "arctextbgcolour"
    | "arcskip" if in_attributes => attribute
    "title" | "deactivate" | "activate" | "activation" if in_attributes &&
      dialect == Xu => attribute
    _ => variable
  }
}

///|
/// Arcs, longest first so that `<<=>>` wins over `<<`.
let arcs : ReadOnlyArray[String] = [
  "<<=>>", "|||", "...", "---", "<->", "<<>>", "<=>", "<:>", "=>>", "<<=", "--",
  "==", "..", "::", "->", "=>", ">>", ":>", "<-", "<=", "<<", "<:", "-x",
]

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// The rest of a string from `start`, after its opening quote, with `\"`
/// escapes. Returns its end, or `None` when it is still open.
fn quoted(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Int32? {
  let n = line.length()
  let mut i = start
  let mut run = start
  while i < n {
    match line[i] {
      '\\' if i + 1 < n => {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
      }
      '"' => {
        sink.push(run, i + 1, string)
        return Some(i + 1)
      }
      _ => i += 1
    }
  }
  sink.push(run, n, string)
  None
}

///|
fn tokenize_line(
  dialect : Dialect,
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = 0
  let mut attributes = match state {
    Normal(a) => a
    BlockComment(a) =>
      match line.find("*/") {
        Some(end) => {
          sink.push(0, end + 2, comment)
          i = end + 2
          a
        }
        None => {
          sink.push(0, n, comment)
          return state
        }
      }
    Quoted(a) =>
      match quoted(line, 0, sink) {
        Some(end) => {
          i = end
          a
        }
        None => return state
      }
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '#' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '/' => {
        sink.push(i, n, comment)
        break
      }
      '/' if i + 1 < n && line[i + 1] == '*' =>
        match line[i + 2:].find("*/") {
          Some(end) => {
            sink.push(i, i + end + 4, comment)
            i += end + 4
          }
          None => {
            sink.push(i, n, comment)
            return BlockComment(attributes)
          }
        }
      '"' => {
        sink.push(i, i + 1, string)
        match quoted(line, i + 1, sink) {
          Some(end) => i = end
          None => return Quoted(attributes)
        }
      }
      ':' if dialect == Msgenny && !(line[i:] is [':', ':' | '>', ..]) => {
        // An unquoted MsGenny label runs to `,`, `;`, a comment or the line
        // end.
        sink.push(i, i + 1, punctuation)
        let mut j = skip_spaces(line, i + 1)
        if j < n && line[j] == '"' {
          i = j
          continue
        }
        let start = j
        while j < n &&
              !(line[j] is (',' | ';' | '{' | '}' | '#')) &&
              !(line[j:] is ['/', '/' | '*', ..]) {
          j += 1
        }
        let mut end = j
        while end > start && line[end - 1] is (' ' | '\t') {
          end -= 1
        }
        sink.push(start, end, string)
        i = j
      }
      '0'..<='9' => {
        let mut j = i
        while j < n && line[j] is ('0'..<='9' | '.') {
          j += 1
        }
        sink.push(i, j, number)
        i = j
      }
      'x' | 'X' if i + 1 < n &&
        line[i + 1] == '-' &&
        !(i + 2 < n && line[i + 2] == '>') => {
        // `a x- b`: a lost message.
        sink.push(i, i + 2, operator)
        i += 2
      }
      'a'..<='z' | 'A'..<='Z' | '_' => {
        let mut j = i + 1
        while j < n && is_word(line[j]) {
          j += 1
        }
        let word = line[i:j].to_lower().to_owned()
        sink.push(i, j, word_tag(dialect, word, attributes))
        i = j
      }
      '[' if dialect != Msgenny => {
        sink.push(i, i + 1, punctuation)
        attributes = true
        i += 1
      }
      ']' if dialect != Msgenny => {
        sink.push(i, i + 1, punctuation)
        attributes = false
        i += 1
      }
      _ => {
        let arc = arcs.iter().find_first(arc => line[i:].has_prefix(arc[:]))
        match arc {
          Some(arc) if arc != "-x" || !(i + 2 < n && is_word(line[i + 2])) => {
            sink.push(i, i + arc.length(), operator)
            i += arc.length()
          }
          _ =>
            match c {
              '=' | '*' | '-' | '>' | '<' | ':' | '|' | '.' => {
                sink.push(i, i + 1, operator)
                i += 1
              }
              '{' | '}' | ',' | ';' | '[' | ']' => {
                sink.push(i, i + 1, punctuation)
                i += 1
              }
              _ => i += 1
            }
        }
      }
    }
  }
  Normal(attributes)
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}
