///|
/// TiddlyWiki Classic markup as a `Mode[State]`.
///
/// Block rules apply at the start of a line: `!` headings, `*` and `#` list
/// markers, `;` and `:` definitions, `>` quotes, `|` tables, `----`, `<<<`
/// quote blocks, `{{{` code blocks, and the plugin code-section markers
/// (`/***`, `//{{{`). Inline markup is formatting (`''bold''`,
/// `//italic//`, `__underline__`, `--strike--`), `{{{code}}}`,
/// `/% comments %/`, links (`[[link]]`, URLs, WikiWords, `@space`) and
/// macros (`<<name args>>`). Code blocks, unclosed code, comments,
/// formatting and macros continue on the next line, as in TiddlyWiki.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("tiddlywiki", initial=Text, tokenize_line~)
}

///|
/// The TiddlyWiki mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
enum State {
  Text
  /// Between a `{{{` line and a `}}}` line.
  CodeBlock
  /// In `{{{` code not closed on its line.
  Code
  /// In a `/% ... %/` comment.
  Comment
  /// In formatting closed by its own delimiter.
  Format(Format)
  /// In a `<<macro ...>>` call.
  Macro
}

///|
#derive(Eq, Hash, Debug)
priv enum Format {
  Bold
  Italic
  Underline
  Strike
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let quote : @syntax.Tag = @syntax.Tag::new(Quote)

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
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
fn Format::delimiter(self : Format) -> String {
  match self {
    Bold => "''"
    Italic => "//"
    Underline => "__"
    Strike => "--"
  }
}

///|
fn Format::tag(self : Format) -> @syntax.Tag {
  match self {
    Bold => strong
    Italic | Underline => emphasis
    Strike => deleted
  }
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// Push `tag` from `start` to the end of `close` searched from `from`;
/// returns the end, or `None` when `close` is not on the line.
fn closed_by(
  line : StringView,
  start : Int32,
  from : Int32,
  close : String,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Int32? {
  match line[from:].find(close) {
    Some(j) => {
      let end = from + j + close.length()
      sink.push(start, end, tag)
      Some(end)
    }
    None => {
      sink.push(start, line.length(), tag)
      None
    }
  }
}

///|
/// The rest of a macro call from `start`: its arguments and `>>`. Returns
/// the end, or `None` when the call continues on the next line.
fn macro_args(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  let n = line.length()
  let mut i = start
  while i < n {
    match line[i] {
      '>' if i + 1 < n && line[i + 1] == '>' => {
        sink.push(i, i + 2, punctuation)
        return Some(i + 2)
      }
      '"' | '\'' as q => {
        let mut j = i + 1
        while j < n && line[j] != q {
          j += 1
        }
        let end = if j < n { j + 1 } else { n }
        sink.push(i, end, string)
        i = end
      }
      '[' if i + 1 < n && line[i + 1] == '[' => {
        let end = match line[i:].find("]]") {
          Some(j) => i + j + 2
          None => n
        }
        sink.push(i, end, string)
        i = end
      }
      _ => i += 1
    }
  }
  None
}

///|
/// Whether `line` is exactly one of the whole-line markers.
fn whole_line_comment(line : StringView) -> Bool {
  line is ("/***" | "***/" | "//{{{" | "//}}}" | "<!--{{{-->" | "<!--}}}-->")
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = 0
  match state {
    Text => ()
    CodeBlock => {
      if line == "}}}" {
        sink.push(0, 3, meta)
        return Text
      }
      sink.push(0, n, string)
      return state
    }
    Code =>
      match closed_by(line, 0, 0, "}}}", string, sink) {
        Some(end) => i = end
        None => return state
      }
    Comment =>
      match closed_by(line, 0, 0, "%/", comment, sink) {
        Some(end) => i = end
        None => return state
      }
    Format(format) =>
      match closed_by(line, 0, 0, format.delimiter(), format.tag(), sink) {
        Some(end) => i = end
        None => return state
      }
    Macro =>
      match macro_args(line, 0, sink) {
        Some(end) => i = end
        None => return state
      }
  }
  // Block rules at the start of a line.
  if i == 0 && n > 0 {
    if line == "{{{" {
      sink.push(0, 3, meta)
      return CodeBlock
    }
    if line == "<<<" {
      sink.push(0, 3, quote)
      return Text
    }
    if whole_line_comment(line) {
      sink.push(0, n, comment)
      return Text
    }
    if n >= 4 && line.iter().all(c => c == '-') {
      sink.push(0, n, punctuation)
      return Text
    }
    match line[0] {
      '!' => {
        sink.push(0, n, heading)
        return Text
      }
      '>' => {
        sink.push(0, n, quote)
        return Text
      }
      '*' | '#' | ';' | ':' => {
        while i < n && line[i] is ('*' | '#' | ';' | ':') {
          i += 1
        }
        sink.push(0, i, punctuation)
      }
      _ => ()
    }
  }
  let table = n > 0 && line[0] == '|'
  while i < n {
    let c = line[i]
    let rest = line[i:]
    match c {
      '|' if table => {
        sink.push(i, i + 1, punctuation)
        i += 1
        if i < n && line[i] == '!' {
          // A header cell runs to the next `|`.
          let mut j = i
          while j < n && line[j] != '|' {
            j += 1
          }
          sink.push(i, j, heading)
          i = j
        }
      }
      '{' if rest is ['{', '{', '{', ..] =>
        match closed_by(line, i, i + 3, "}}}", string, sink) {
          Some(end) => i = end
          None => return Code
        }
      '/' if rest is ['/', '%', ..] =>
        match closed_by(line, i, i + 2, "%/", comment, sink) {
          Some(end) => i = end
          None => return Comment
        }
      '<' if rest is ['<', '<', ..] => {
        sink.push(i, i + 2, punctuation)
        let mut j = i + 2
        while j < n && is_word(line[j]) {
          j += 1
        }
        sink.push(i + 2, j, function)
        match macro_args(line, j, sink) {
          Some(end) => i = end
          None => return Macro
        }
      }
      '[' if rest is ['[', '[', ..] || rest.has_prefix("[img[") => {
        let end = match rest.find("]]") {
          Some(j) => i + j + 2
          None => n
        }
        sink.push(i, end, link)
        i = end
      }
      '&' => {
        let end = lexmatch rest {
          (re"^&(#[0-9]+|#x[0-9a-fA-F]+|[a-zA-Z]+);" as s, after=_) =>
            s.length()
          _ => 1
        }
        if end > 1 {
          sink.push(i, i + end, escape)
        }
        i += end
      }
      'h' | 'f' | 'm' if i == 0 || !is_word(line[i - 1]) => {
        let end = lexmatch rest {
          (
            re"^(https?|ftp|file)://[^ \t\"'<>]*[^ \t\"'<>.,;:!?)]" as s,
            after=_,
          ) => s.length()
          (re"^mailto:[^ \t\"'<>]*[^ \t\"'<>.,;:!?)]" as s, after=_) =>
            s.length()
          _ => 0
        }
        if end > 0 {
          sink.push(i, i + end, link)
          i += end
        } else {
          i = word_end(line, i)
        }
      }
      '@' if i + 1 < n &&
        line[i + 1] is ('a'..<='z' | 'A'..<='Z') &&
        (i == 0 || !is_word(line[i - 1])) => {
        let mut j = i + 1
        while j < n && (is_word(line[j]) || line[j] == '-') {
          j += 1
        }
        sink.push(i, j, link)
        i = j
      }
      '~' if i + 1 < n && line[i + 1] is ('A'..<='Z') => {
        // `~WikiWord` is not a link.
        sink.push(i, i + 1, escape)
        i = word_end(line, i + 1)
      }
      'A'..<='Z' if i == 0 || !is_word(line[i - 1]) => {
        let end = lexmatch rest {
          (re"^[A-Z]+[a-z0-9_]+[A-Z][A-Za-z0-9_]*" as s, after=_) => s.length()
          (re"^[A-Z][A-Z]+[a-z0-9_]+[A-Za-z0-9_]*" as s, after=_) => s.length()
          _ => 0
        }
        if end > 0 {
          sink.push(i, i + end, link)
          i += end
        } else {
          i = word_end(line, i)
        }
      }
      '\'' | '/' | '_' | '-' if i + 1 < n && line[i + 1] == c => {
        let format = match c {
          '\'' => Bold
          '/' => Italic
          '_' => Underline
          _ => Strike
        }
        // `--` before a space, another dash or the line end is a dash,
        // not strikethrough.
        if format is Strike && (i + 2 >= n || line[i + 2] is (' ' | '\t' | '-')) {
          while i < n && line[i] == '-' {
            i += 1
          }
          continue
        }
        match
          closed_by(line, i, i + 2, format.delimiter(), format.tag(), sink) {
          Some(end) => i = end
          None => return Format(format)
        }
      }
      _ if is_word(c) => i = word_end(line, i)
      _ => i += 1
    }
  }
  Text
}

///|
fn word_end(line : StringView, start : Int32) -> Int32 {
  let mut i = start
  while i < line.length() && is_word(line[i]) {
    i += 1
  }
  i
}
