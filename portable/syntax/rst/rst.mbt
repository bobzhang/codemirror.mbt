///|
/// reStructuredText as a `Mode[State]` with one line of lookahead.
///
/// A section title is known only from the adornment line under it, which
/// the mode reads through the declared lookahead; adornment lines are
/// headings too. Explicit markup (`.. `) starts a directive, a hyperlink
/// target, a footnote, a citation, a substitution definition or a comment.
/// The indented body of `code-block`, `code` and `sourcecode` directives,
/// and the code of `>>>` doctest blocks, is the named language when
/// `resolve` knows it and a string until then; the body of `math` and the
/// `:math:` role are TeX math. A paragraph ending in `::` introduces an
/// indented literal block, a string.
///
/// Inline markup is read within a line: `**strong**`, `*emphasis*`,
/// ``` ``literal`` ```, interpreted text with or without a role,
/// `|substitutions|`, `[footnote]_` and `name_` references, and bare URIs.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new("rst", initial=Flow, lookahead=1, tokenize_line=(
    line,
    state,
    sink,
  ) => Line::{ text: line, sink, languages, }.tokenize(state))
}

///|
/// The rst mode with its state erased. Code blocks stay strings; use
/// `@languages.tokenizer("rst")` to highlight them.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The block a line continues.
#derive(Eq, Hash, Debug)
enum State {
  /// Ordinary text.
  Flow
  /// After a paragraph ending in `::`, indented deeper than this column:
  /// the literal block has not started yet.
  LiteralNext(Int32)
  /// In a literal block under a paragraph at this column.
  Literal(Int32)
  /// In a comment whose `..` is at this column.
  Comment(Int32)
  /// In the body of a directive whose `..` is at `indent`. `content` is
  /// the column of the body's first line, or -1 before it. `language` is
  /// the body's tokenizer index, or -1 for a string, and `inner` its state.
  Code(
    indent~ : Int32,
    content~ : Int32,
    language~ : Int32,
    inner~ : @syntax.TokenizerState?,
  )
  /// In a `>>>` doctest block: the Python tokenizer index, or -1, and its
  /// state.
  Doctest(language~ : Int32, inner~ : @syntax.TokenizerState?)
}

///|
/// Languages resolved so far, so a state only stores a small index.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The key under which TeX math resolves: not a name `resolve` sees.
let math_key = "\u{0}math"

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  let found = if name == math_key {
    Some(@stex.math_tokenizer)
  } else {
    (self.resolve)(name)
  }
  let index = match found {
    Some(tokenizer) => {
      self.tokenizers.push(tokenizer)
      self.tokenizers.length() - 1
    }
    None => -1
  }
  self.names[name] = index
  index
}

///|
fn Languages::initial(
  self : Languages,
  index : Int32,
) -> @syntax.TokenizerState? {
  if index >= 0 {
    Some(self.tokenizers[index].initial)
  } else {
    None
  }
}

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let strong : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_alnum(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9') || c >= 0x80
}

///|
fn trimmed_end(text : StringView) -> Int32 {
  let mut end = text.length()
  while end > 0 && is_space(text[end - 1]) {
    end -= 1
  }
  end
}

///|
fn indentation(text : StringView) -> Int32 {
  let mut i = 0
  while i < text.length() && is_space(text[i]) {
    i += 1
  }
  i
}

///|
/// A section adornment: one punctuation character four or more times, and
/// nothing else.
fn is_adornment(text : StringView) -> Bool {
  let end = trimmed_end(text)
  guard end >= 4 else { return false }
  let c = text[0]
  guard c is ('!'..<='/' | ':'..<='@' | '['..<='`' | '{'..<='~') else {
    return false
  }
  for i in 1..<end {
    if text[i] != c {
      return false
    }
  }
  true
}

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  languages : Languages
}

///|
fn Line::tokenize(self : Line, state : State) -> State {
  let text = self.text
  let blank = trimmed_end(text) == 0
  let column = indentation(text)
  match state {
    Flow => ()
    LiteralNext(indent) => {
      if blank {
        return state
      }
      if column > indent {
        self.sink.push(column, text.length(), string)
        return Literal(indent)
      }
    }
    Literal(indent) => {
      if blank {
        return state
      }
      if column > indent {
        self.sink.push(column, text.length(), string)
        return state
      }
    }
    Comment(indent) => {
      if blank {
        return state
      }
      if column > indent {
        self.sink.push(column, trimmed_end(text), comment)
        return state
      }
    }
    Code(indent~, content~, language~, inner~) =>
      if blank || column > indent {
        return self.code_line(indent, content, language, inner, blank, column)
      }
    Doctest(language~, inner~) => {
      if blank {
        return Flow
      }
      return self.doctest_line(column, language, inner)
    }
  }
  if blank {
    return Flow
  }
  self.flow(column)
}

///|
/// A line of a directive body.
fn Line::code_line(
  self : Line,
  indent : Int32,
  content : Int32,
  language : Int32,
  inner : @syntax.TokenizerState?,
  blank : Bool,
  column : Int32,
) -> State {
  let text = self.text
  // Options come first, before the content: `:linenos:`.
  if content < 0 && !blank && text[column:] is [':', ..] {
    match text[column + 1:].find(":") {
      Some(close) if close > 0 => {
        let end = column + 1 + close + 1
        self.sink.push(column, end, attribute)
        return Code(indent~, content~, language~, inner~)
      }
      _ => ()
    }
  }
  let content = if content < 0 && !blank { column } else { content }
  // Content lines lose the body's indentation.
  let strip = if content < 0 { column } else { @cmp.minimum(column, content) }
  match inner {
    Some(state) => {
      let tokenizer = self.languages.tokenizers[language]
      let next = self.embed_block(
        strip,
        content,
        tokenizer,
        text[strip:],
        state,
      )
      Code(indent~, content~, language~, inner=Some(next))
    }
    None => {
      self.sink.push(strip, trimmed_end(text), string)
      Code(indent~, content~, language~, inner~)
    }
  }
}

///|
/// Run `tokenizer` over `line`, this line from `at` on. The lines it reads
/// ahead lose up to `content` columns of indentation too, so the embedded
/// language sees its block as a document of its own; `TokenSink::embed`
/// would hand it the following lines with the block's indentation.
fn Line::embed_block(
  self : Line,
  at : Int32,
  content : Int32,
  tokenizer : @syntax.Tokenizer,
  line : StringView,
  state : @syntax.TokenizerState,
) -> @syntax.TokenizerState {
  let host = self.sink
  let inner = @syntax.TokenSink::new(next_line=n => {
    match host.next_line(n) {
      Some(next) => {
        let column = indentation(next)
        let cut = if content < 0 {
          column
        } else {
          @cmp.minimum(column, content)
        }
        Some(next[cut:])
      }
      None => None
    }
  })
  let after = tokenizer.tokenize_line(line, state, inner)
  for token in inner.tokens() {
    host.push(at + token.start, at + token.end, token.tag)
  }
  after
}

///|
/// A line of a doctest block: `>>>` and `...` lines are code, others are
/// the expected output.
fn Line::doctest_line(
  self : Line,
  column : Int32,
  language : Int32,
  inner : @syntax.TokenizerState?,
) -> State {
  let text = self.text
  let rest = text[column:]
  guard rest
    is (['>', '>', '>']
    | ['>', '>', '>', ' ' | '\t', ..]
    | ['.', '.', '.']
    | ['.', '.', '.', ' ' | '\t', ..]) else {
    return Doctest(language~, inner~)
  }
  self.sink.push(column, column + 3, meta)
  let start = @cmp.minimum(column + 4, text.length())
  match inner {
    Some(state) => {
      let tokenizer = self.languages.tokenizers[language]
      let next = self.sink.embed(start, tokenizer, text[start:], state)
      Doctest(language~, inner=Some(next))
    }
    None => {
      self.sink.push(start, trimmed_end(text), string)
      Doctest(language~, inner~)
    }
  }
}

///|
/// A non-blank line of ordinary text, indented by `column`.
fn Line::flow(self : Line, column : Int32) -> State {
  let text = self.text
  let end = trimmed_end(text)
  if is_adornment(text) {
    self.sink.push(0, end, heading)
    return Flow
  }
  // A title: the next line is its underline.
  if self.sink.next_line(1) is Some(next) && is_adornment(next) {
    self.sink.push(column, end, heading)
    return Flow
  }
  let rest = text[column:end]
  if rest is (['.', '.'] | ['.', '.', ' ' | '\t', ..]) {
    return self.explicit(column)
  }
  if rest is (['>', '>', '>'] | ['>', '>', '>', ' ' | '\t', ..]) {
    let language = self.languages.index("python")
    return self.doctest_line(column, language, self.languages.initial(language))
  }
  let start = self.list_marker(column)
  // A paragraph ending in `::` introduces a literal block.
  if end - start >= 2 && text[end - 2:end] == "::" {
    self.inline(start, end - 2)
    self.sink.push(end - 2, end, meta)
    return LiteralNext(column)
  }
  self.inline(start, text.length())
  Flow
}

///|
/// A bullet or enumerated list marker at `column`, styled. Returns where
/// the item's text starts.
fn Line::list_marker(self : Line, column : Int32) -> Int32 {
  let text = self.text
  let n = text.length()
  let marker_end = match text[column] {
    '-' | '*' | '+' | '\u{2022}' => column + 1
    '(' => {
      let mut i = column + 1
      while i < n && is_alnum(text[i]) {
        i += 1
      }
      if i > column + 1 && i < n && text[i] == ')' {
        i + 1
      } else {
        return column
      }
    }
    '#' | '0'..<='9' | 'a'..<='z' | 'A'..<='Z' => {
      let mut i = column + 1
      if text[column] is ('0'..<='9') {
        while i < n && text[i] is ('0'..<='9') {
          i += 1
        }
      }
      if i < n && text[i] is ('.' | ')') {
        i + 1
      } else {
        return column
      }
    }
    _ => return column
  }
  guard marker_end < n && is_space(text[marker_end]) else { return column }
  self.sink.push(column, marker_end, punctuation)
  marker_end
}

///|
/// The end of a reference name at `from`: word characters, with single
/// `-`, `_`, `.`, `+` or `:` between them.
fn name_end(text : StringView, from : Int32, to : Int32) -> Int32 {
  let mut end = from
  while end < to {
    if is_alnum(text[end]) {
      end += 1
    } else if text[end] is ('-' | '_' | '.' | '+' | ':') &&
      end > from &&
      end + 1 < to &&
      is_alnum(text[end + 1]) {
      end += 1
    } else {
      break
    }
  }
  end
}

///|
/// Explicit markup at `column`: `.. ` and what follows it.
fn Line::explicit(self : Line, column : Int32) -> State {
  let text = self.text
  let sink = self.sink
  let end = trimmed_end(text)
  let mut at = column + 2
  while at < end && is_space(text[at]) {
    at += 1
  }
  sink.push(column, at, meta)
  if at == end {
    // An empty comment, whose body may follow.
    return Comment(column)
  }
  match text[at] {
    // `.. _name: target`
    '_' => {
      let colon = match text[at:end].find(": ") {
        Some(i) => at + i
        None if text[end - 1] == ':' => end - 1
        None => return self.comment(column, at)
      }
      sink.push(at, colon, link)
      sink.push(colon, colon + 1, meta)
      let mut target = colon + 1
      while target < end && is_space(text[target]) {
        target += 1
      }
      sink.push(target, end, link)
      return Flow
    }
    // `.. [label] text`
    '[' =>
      match text[at:end].find("]") {
        Some(close) if close > 1 => {
          sink.push(at, at + close + 1, link)
          self.inline(at + close + 1, text.length())
          return Flow
        }
        _ => return self.comment(column, at)
      }
    // `.. |name| directive:: args`
    '|' =>
      match text[at + 1:end].find("|") {
        Some(close) if close > 0 => {
          let after = at + 1 + close + 1
          sink.push(at, after, variable)
          let mut name = after
          while name < end && is_space(text[name]) {
            name += 1
          }
          return self.directive(column, name)
        }
        _ => return self.comment(column, at)
      }
    _ => self.directive(column, at)
  }
}

///|
/// A comment starting at `at`, whose `..` is at `column`.
fn Line::comment(self : Line, column : Int32, at : Int32) -> State {
  self.sink.push(at, trimmed_end(self.text), comment)
  Comment(column)
}

///|
/// `name:: arguments` at `at`, or a comment if there is no `::`.
fn Line::directive(self : Line, column : Int32, at : Int32) -> State {
  let text = self.text
  let end = trimmed_end(text)
  let name_stop = name_end(text, at, end)
  guard name_stop > at &&
    text[name_stop:end] is ([':', ':'] | [':', ':', ' ' | '\t', ..]) else {
    return self.comment(column, at)
  }
  let sink = self.sink
  let name = text[at:name_stop]
  sink.push(at, name_stop, keyword)
  sink.push(name_stop, name_stop + 2, meta)
  let mut args = name_stop + 2
  while args < end && is_space(text[args]) {
    args += 1
  }
  let language = match name {
    "math" => self.languages.index(math_key)
    "code" | "code-block" | "sourcecode" => {
      let mut word = args
      while word < end && !is_space(text[word]) {
        word += 1
      }
      if word > args {
        self.languages.index(text[args:word].to_lower().to_owned())
      } else {
        -1
      }
    }
    "raw" | "highlight" => -1
    _ => return Flow
  }
  Code(
    indent=column,
    content=-1,
    language~,
    inner=self.languages.initial(language),
  )
}

///|
/// Inline markup may start after these characters.
fn opens_after(c : UInt16) -> Bool {
  is_space(c) || c is ('-' | ':' | '/' | '\'' | '"' | '<' | '(' | '[' | '{')
}

///|
/// Inline markup may end before these characters.
fn closes_before(c : UInt16) -> Bool {
  is_space(c) ||
  c
  is ('-'
  | '.'
  | ','
  | ':'
  | ';'
  | '!'
  | '?'
  | '\\'
  | '/'
  | '\''
  | '"'
  | ')'
  | ']'
  | '}'
  | '>'
  | '_')
}

///|
/// The position of the end-string `delimiter` that closes markup whose
/// content starts at `from`, before `to`, or `None`.
fn find_close(
  text : StringView,
  from : Int32,
  to : Int32,
  delimiter : String,
) -> Int32? {
  let size = delimiter.length()
  let mut j = from + 1
  while j + size <= to {
    if text[j:j + size] == delimiter &&
      !is_space(text[j - 1]) &&
      (j + size == to || closes_before(text[j + size])) {
      return Some(j)
    }
    j += 1
  }
  None
}

///|
/// The length of a reference suffix `_` or `__` at `at`, or 0.
fn underscores(text : StringView, at : Int32, to : Int32) -> Int32 {
  let n = if at + 1 < to && text[at:at + 2] == "__" {
    2
  } else if at < to && text[at] == '_' {
    1
  } else {
    0
  }
  if n > 0 && (at + n == to || closes_before(text[at + n])) {
    n
  } else {
    0
  }
}

///|
/// The end of a bare URI at `at`, or `None`.
fn uri_end(text : StringView, at : Int32, to : Int32) -> Int32? {
  let rest = text[at:to]
  guard rest.has_prefix("http://") ||
    rest.has_prefix("https://") ||
    rest.has_prefix("ftp://") ||
    rest.has_prefix("mailto:") ||
    rest.has_prefix("file://") else {
    return None
  }
  let mut end = at
  while end < to && !is_space(text[end]) && !(text[end] is ('<' | '>')) {
    end += 1
  }
  while end > at &&
        text[end - 1] is ('.' | ',' | ';' | ':' | '!' | '?' | ')' | '\'' | '"') {
    end -= 1
  }
  Some(end)
}

///|
/// Inline markup over `from..to`.
fn Line::inline(self : Line, from : Int32, to : Int32) -> Unit {
  let text = self.text
  let sink = self.sink
  let mut i = from
  while i < to {
    let c = text[i]
    if c == '\\' && i + 1 < to {
      sink.push(i, i + 2, escape)
      i += 2
      continue
    }
    let opens = (i == from || opens_after(text[i - 1])) &&
      i + 1 < to &&
      !is_space(text[i + 1])
    if opens {
      let end = match c {
        '*' => self.emphasis(i, to)
        '`' => self.interpreted(i, to, None)
        '|' => self.substitution(i, to)
        '[' => self.footnote_reference(i, to)
        ':' => self.role(i, to)
        '_' if text[i + 1] == '`' =>
          match find_close(text, i + 2, to, "`") {
            Some(close) => {
              sink.push(i, close + 1, link)
              Some(close + 1)
            }
            None => None
          }
        _ => None
      }
      if end is Some(end) {
        i = end
        continue
      }
    }
    if is_alnum(c) && (i == from || !is_alnum(text[i - 1])) {
      if uri_end(text, i, to) is Some(end) {
        sink.push(i, end, link)
        i = end
        continue
      }
      // `name_` and `name__`.
      let word = name_end(text, i, to)
      let n = underscores(text, word, to)
      if n > 0 && (i == from || opens_after(text[i - 1])) {
        sink.push(i, word + n, link)
        i = word + n
        continue
      }
      i = word
      continue
    }
    i += 1
  }
}

///|
/// `**strong**` or `*emphasis*` at `at`.
fn Line::emphasis(self : Line, at : Int32, to : Int32) -> Int32? {
  let text = self.text
  if at + 2 < to && text[at + 1] == '*' && !is_space(text[at + 2]) {
    guard find_close(text, at + 2, to, "**") is Some(close) else { return None }
    self.sink.push(at, close + 2, strong)
    return Some(close + 2)
  }
  guard find_close(text, at + 1, to, "*") is Some(close) else { return None }
  self.sink.push(at, close + 1, emphasis)
  Some(close + 1)
}

///|
/// ``` ``literal`` ``` or interpreted text at `at`, with the role named
/// before it, if any.
fn Line::interpreted(
  self : Line,
  at : Int32,
  to : Int32,
  role : StringView?,
) -> Int32? {
  let text = self.text
  let sink = self.sink
  if role is None && at + 2 < to && text[at + 1] == '`' {
    guard find_close(text, at + 2, to, "``") is Some(close) else { return None }
    sink.push(at, close + 2, string)
    return Some(close + 2)
  }
  guard find_close(text, at + 1, to, "`") is Some(close) else { return None }
  let after = close + 1
  if role is None {
    let n = underscores(text, after, to)
    if n > 0 {
      sink.push(at, after + n, link)
      return Some(after + n)
    }
  }
  // A role after the text: `` `text`:role: ``.
  let suffix = if role is None && after + 1 < to && text[after] == ':' {
    let stop = name_end(text, after + 1, to)
    if stop > after + 1 && stop < to && text[stop] == ':' {
      Some(stop)
    } else {
      None
    }
  } else {
    None
  }
  let is_math = role is Some("math") ||
    (suffix is Some(stop) && text[after + 1:stop] == "math")
  sink.push(at, at + 1, meta)
  if is_math && at + 1 < close {
    let math = @stex.math_tokenizer
    ignore(sink.embed(at + 1, math, text[at + 1:close], math.initial))
  } else {
    sink.push(at + 1, close, string)
  }
  sink.push(close, after, meta)
  if suffix is Some(stop) {
    sink.push(after, after + 1, meta)
    sink.push(after + 1, stop, keyword)
    sink.push(stop, stop + 1, meta)
    return Some(stop + 1)
  }
  Some(after)
}

///|
/// `:role:` followed by interpreted text, at `at`.
fn Line::role(self : Line, at : Int32, to : Int32) -> Int32? {
  let text = self.text
  let mut stop = at + 1
  while stop < to &&
        (is_alnum(text[stop]) || text[stop] is ('-' | '_' | '.' | '+')) {
    stop += 1
  }
  guard stop > at + 1 &&
    stop + 1 < to &&
    text[stop] == ':' &&
    text[stop + 1] == '`' &&
    find_close(text, stop + 2, to, "`") is Some(_) else {
    return None
  }
  self.sink.push(at, at + 1, meta)
  self.sink.push(at + 1, stop, keyword)
  self.sink.push(stop, stop + 1, meta)
  self.interpreted(stop + 1, to, Some(text[at + 1:stop]))
}

///|
/// `|substitution|` with an optional reference suffix, at `at`.
fn Line::substitution(self : Line, at : Int32, to : Int32) -> Int32? {
  guard find_close(self.text, at + 1, to, "|") is Some(close) else {
    return None
  }
  self.sink.push(at, close + 1, variable)
  let n = underscores(self.text, close + 1, to)
  self.sink.push(close + 1, close + 1 + n, link)
  Some(close + 1 + n)
}

///|
/// `[label]_` at `at`: a footnote or citation reference.
fn Line::footnote_reference(self : Line, at : Int32, to : Int32) -> Int32? {
  let text = self.text
  guard text[at + 1:to].find("]") is Some(offset) else { return None }
  let close = at + 1 + offset
  guard close > at + 1 else { return None }
  let label = text[at + 1:close]
  let valid = label == "*" ||
    label == "#" ||
    (label[0] == '#' && name_end(label, 1, label.length()) == label.length()) ||
    name_end(label, 0, label.length()) == label.length()
  guard valid else { return None }
  let n = underscores(text, close + 1, to)
  guard n == 1 else { return None }
  self.sink.push(at, close + 2, link)
  Some(close + 2)
}
