///|
/// TeX and LaTeX as a `Mode[State]`.
///
/// Text holds commands, comments, escapes and braces. Math starts at `$`,
/// `$$`, `\(` or `\[`, or at `\begin{}` of a math environment such as
/// `equation` or `align`, and ends at the matching delimiter or `\end{}`;
/// a blank line also ends math opened by a delimiter, as TeX would refuse
/// it. In math, letters are variables, `^` and `_` are operators, and the
/// argument of `\text{}` and its kin is text again. The body of
/// `verbatim`-like environments is a string, of `comment` a comment, and of
/// `minted` or `lstlisting` the language named in their arguments, when
/// `resolve` knows it.
///
/// The arguments of a few commands carry meaning: an environment name is a
/// type, a `\label` or `\bibitem` key a declaration, a `\ref` or `\cite`
/// key a variable, and a package or file name a string. They are read on
/// the command's own line only.
///
/// With `math=true` the whole document is math that never closes, for
/// embedding TeX math in another language.
///
/// The mode declares one line of lookahead so that a language it embeds
/// may read ahead as it would on its own; TeX itself never does.
pub fn mode(
  math~ : Bool = false,
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new(
    if math {
      "stex-math"
    } else {
      "stex"
    },
    initial=if math { Math(Open) } else { Text },
    // Embedded languages may read one line ahead, as Markdown and rst do.
    lookahead=1,
    tokenize_line=(line, state, sink) => {
      Lexer::{ line, sink, languages, }.run(state)
    },
  )
}

///|
/// The LaTeX mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// TeX math that never closes, with its state erased.
pub let math_tokenizer : @syntax.Tokenizer = mode(math=true).tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Text
  /// Math opened by a delimiter.
  Math(Delimiter)
  /// Inside a math environment: its name.
  MathEnvironment(String)
  /// Inside an environment whose body TeX does not read: its name.
  Raw(String, Body)
}

///|
#derive(Eq, Hash, Debug)
priv enum Delimiter {
  Dollar
  Dollars
  Paren
  Bracket
  /// Math that never closes.
  Open
}

///|
/// How the body of a raw environment is styled.
#derive(Eq, Hash, Debug)
priv enum Body {
  Verbatim
  Comment
  /// Code in a resolved language: its index and state.
  Code(Int32, @syntax.TokenizerState)
}

///|
/// Languages resolved so far, so a state only stores a small index.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  let index = match (self.resolve)(name) {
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
let command : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let declaration : @syntax.Tag = variable.add(Declaration)

///|
fn is_letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn is_digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t')
}

///|
fn is_math_environment(name : StringView) -> Bool {
  let base = if name.has_suffix("*") { name[:name.length() - 1] } else { name }
  base
  is ("equation"
  | "align"
  | "alignat"
  | "flalign"
  | "gather"
  | "multline"
  | "eqnarray"
  | "displaymath"
  | "math"
  | "dmath")
}

///|
/// How a raw environment's body is styled, or `None` for one TeX reads.
fn raw_environment(name : StringView) -> Body? {
  match name {
    "verbatim"
    | "verbatim*"
    | "Verbatim"
    | "BVerbatim"
    | "alltt"
    | "lstlisting"
    | "minted"
    | "filecontents"
    | "filecontents*" => Some(Verbatim)
    "comment" => Some(Comment)
    _ => None
  }
}

///|
/// What a command's mandatory argument means, if anything.
priv enum Argument {
  Declaration
  Reference
  File
}

///|
fn command_argument(name : StringView) -> Argument? {
  match name {
    "label" | "bibitem" | "Bibitem" | "RBibitem" => Some(Declaration)
    "ref"
    | "eqref"
    | "pageref"
    | "autoref"
    | "cref"
    | "Cref"
    | "nameref"
    | "vref"
    | "cite"
    | "citep"
    | "citet"
    | "citealp"
    | "citeauthor"
    | "citeyear"
    | "nocite"
    | "parencite"
    | "textcite"
    | "autocite" => Some(Reference)
    "usepackage"
    | "RequirePackage"
    | "documentclass"
    | "LoadClass"
    | "input"
    | "include"
    | "includeonly"
    | "includegraphics"
    | "bibliography"
    | "bibliographystyle"
    | "addbibresource" => Some(File)
    _ => None
  }
}

///|
/// A command in math whose braced argument is text.
fn is_text_command(name : StringView) -> Bool {
  name
  is ("text"
  | "textrm"
  | "textit"
  | "textbf"
  | "textsf"
  | "texttt"
  | "textup"
  | "textnormal"
  | "mbox"
  | "hbox"
  | "intertext"
  | "shortintertext")
}

///|
priv struct Lexer {
  line : StringView
  sink : @syntax.TokenSink
  languages : Languages
}

///|
fn Lexer::skip_spaces(self : Lexer, from : Int32) -> Int32 {
  let mut i = from
  while i < self.line.length() && is_space(self.line[i]) {
    i += 1
  }
  i
}

///|
/// The end of the `open ... close` group at `at` on this line, or `None`.
fn Lexer::group_end(
  self : Lexer,
  at : Int32,
  open : UInt16,
  close : UInt16,
) -> Int32? {
  guard at < self.line.length() && self.line[at] == open else { return None }
  let mut depth = 0
  let mut i = at
  while i < self.line.length() {
    let c = self.line[i]
    if c == '\\' {
      i += 2
      continue
    }
    if c == open {
      depth += 1
    } else if c == close {
      depth -= 1
      if depth == 0 {
        return Some(i + 1)
      }
    }
    i += 1
  }
  None
}

///|
/// Push `{argument}` at `at` with its contents tagged `tag`. Returns the
/// end, or `at` when there is no argument on this line.
fn Lexer::argument(self : Lexer, at : Int32, tag : @syntax.Tag) -> Int32 {
  guard self.group_end(at, '{', '}') is Some(end) else { return at }
  self.sink.push(at, at + 1, punctuation)
  self.sink.push(at + 1, end - 1, tag)
  self.sink.push(end - 1, end, punctuation)
  end
}

///|
/// The end of the command name after the backslash at `at`: letters and
/// `@`, then an optional `*`.
fn Lexer::command_end(self : Lexer, at : Int32) -> Int32 {
  let line = self.line
  let mut end = at + 1
  while end < line.length() && (is_letter(line[end]) || line[end] == '@') {
    end += 1
  }
  if end > at + 1 && end < line.length() && line[end] == '*' {
    end += 1
  }
  end
}

///|
/// `\begin{name}` or `\end{name}` at `at`, whose command ends at `end`.
/// Returns the end of the argument and the environment name.
fn Lexer::environment(
  self : Lexer,
  at : Int32,
  end : Int32,
) -> (Int32, String?) {
  self.sink.push(at, end, keyword)
  let open = self.skip_spaces(end)
  guard self.group_end(open, '{', '}') is Some(close) else {
    return (end, None)
  }
  ignore(self.argument(open, type_))
  (close, Some(self.line[open + 1:close - 1].to_owned()))
}

///|
/// Tokenize the line from the start in `state`.
fn Lexer::run(self : Lexer, state : State) -> State {
  let line = self.line
  // A blank line ends math opened by a delimiter.
  if self.skip_spaces(0) == line.length() {
    return match state {
      Math(Open) => state
      Math(_) => Text
      // Embedded code sees its blank lines too.
      Raw(name, Code(_) as body) => self.raw(0, name, body).1
      _ => state
    }
  }
  let mut state = state
  let mut at = 0
  while at < line.length() {
    let (next, after) = match state {
      Text => self.text(at)
      Math(_) | MathEnvironment(_) => self.math(at, state)
      Raw(name, body) => self.raw(at, name, body)
    }
    at = next
    state = after
  }
  state
}

///|
/// One token of text at `at`. Returns its end and the state after it.
fn Lexer::text(self : Lexer, at : Int32) -> (Int32, State) {
  let line = self.line
  let n = line.length()
  let sink = self.sink
  match line[at] {
    '%' => {
      sink.push(at, n, comment)
      (n, Text)
    }
    '$' =>
      if at + 1 < n && line[at + 1] == '$' {
        sink.push(at, at + 2, keyword)
        (at + 2, Math(Dollars))
      } else {
        sink.push(at, at + 1, keyword)
        (at + 1, Math(Dollar))
      }
    '{' | '}' | '[' | ']' | '&' => {
      sink.push(at, at + 1, punctuation)
      (at + 1, Text)
    }
    '\\' => {
      let end = self.command_end(at)
      if end > at + 1 {
        return self.text_command(at, end)
      }
      match line.get(at + 1) {
        Some('(') => {
          sink.push(at, at + 2, keyword)
          (at + 2, Math(Paren))
        }
        Some('[') => {
          sink.push(at, at + 2, keyword)
          (at + 2, Math(Bracket))
        }
        Some(_) => {
          sink.push(at, at + 2, escape)
          (at + 2, Text)
        }
        None => {
          sink.push(at, at + 1, escape)
          (at + 1, Text)
        }
      }
    }
    _ => {
      let mut end = at + 1
      while end < n &&
            !(line[end] is ('%' | '$' | '{' | '}' | '[' | ']' | '&' | '\\')) {
        end += 1
      }
      (end, Text)
    }
  }
}

///|
/// A command in text, from its backslash at `at` to the end of its name.
fn Lexer::text_command(self : Lexer, at : Int32, end : Int32) -> (Int32, State) {
  let line = self.line
  let sink = self.sink
  let name = line[at + 1:end]
  match name {
    "begin" => {
      let (after, environment) = self.environment(at, end)
      guard environment is Some(environment) else { return (after, Text) }
      if is_math_environment(environment) {
        return (after, MathEnvironment(environment))
      }
      guard raw_environment(environment) is Some(body) else {
        return (after, Text)
      }
      // Only `minted` and `lstlisting` take arguments; `verbatim` text
      // starts right after its `\begin{}`.
      let (after, language) = if environment is ("minted" | "lstlisting") {
        self.raw_arguments(after, environment)
      } else {
        (after, -1)
      }
      let body = if language >= 0 {
        Code(language, self.languages.tokenizers[language].initial)
      } else {
        body
      }
      (after, Raw(environment, body))
    }
    "end" => (self.environment(at, end).0, Text)
    "verb" | "verb*" if end < line.length() => {
      sink.push(at, end, command)
      let delimiter = line[end]
      let mut close = end + 1
      while close < line.length() && line[close] != delimiter {
        close += 1
      }
      close = if close < line.length() { close + 1 } else { close }
      sink.push(end, close, string)
      (close, Text)
    }
    _ => {
      sink.push(at, end, command)
      guard command_argument(name) is Some(kind) else { return (end, Text) }
      let mut next = self.skip_spaces(end)
      // Where text resumes when there is no argument on this line.
      let mut consumed = end
      if self.group_end(next, '[', ']') is Some(close) {
        let options = if kind is File { Some(attribute) } else { None }
        sink.push(next, next + 1, punctuation)
        if options is Some(tag) {
          sink.push(next + 1, close - 1, tag)
        }
        sink.push(close - 1, close, punctuation)
        consumed = close
        next = self.skip_spaces(close)
      }
      let tag = match kind {
        Declaration => declaration
        Reference => variable
        File => string
      }
      let after = self.argument(next, tag)
      if after == next {
        (consumed, Text)
      } else {
        (after, Text)
      }
    }
  }
}

///|
/// The optional and language arguments after `\begin{minted}` or
/// `\begin{lstlisting}`. Returns their end and the resolved language index.
fn Lexer::raw_arguments(
  self : Lexer,
  at : Int32,
  environment : String,
) -> (Int32, Int32) {
  let line = self.line
  let sink = self.sink
  let mut next = at
  let mut language = None
  if self.group_end(next, '[', ']') is Some(close) {
    sink.push(next, next + 1, punctuation)
    sink.push(next + 1, close - 1, attribute)
    sink.push(close - 1, close, punctuation)
    let options = line[next + 1:close - 1]
    if options.find("language=") is Some(i) {
      let start = i + "language=".length()
      let mut end = start
      while end < options.length() && !(options[end] is (',' | ' ' | ']')) {
        end += 1
      }
      language = Some(options[start:end].to_lower().to_owned())
    }
    next = close
  }
  if environment == "minted" && self.group_end(next, '{', '}') is Some(close) {
    language = Some(line[next + 1:close - 1].to_lower().to_owned())
    next = self.argument(next, string)
  }
  let index = match language {
    Some(name) if name != "" => self.languages.index(name)
    _ => -1
  }
  (next, index)
}

///|
/// The end of `\end{name}` starting at `at`, or `None`.
fn Lexer::closes(self : Lexer, at : Int32, name : String) -> Bool {
  let rest = self.line[at:]
  guard rest.has_prefix("\\end") else { return false }
  let open = self.skip_spaces(at + 4)
  match self.group_end(open, '{', '}') {
    Some(close) => self.line[open + 1:close - 1] == name
    None => false
  }
}

///|
/// The body of a raw environment from `at` to its `\end{}` or the line end.
fn Lexer::raw(
  self : Lexer,
  at : Int32,
  name : String,
  body : Body,
) -> (Int32, State) {
  let line = self.line
  let mut stop = at
  while stop < line.length() && !(line[stop] == '\\' && self.closes(stop, name)) {
    stop += 1
  }
  let next_body = match body {
    Verbatim => {
      self.sink.push(at, stop, string)
      body
    }
    Comment => {
      self.sink.push(at, stop, comment)
      body
    }
    Code(language, inner) => {
      let tokenizer = self.languages.tokenizers[language]
      let next = if stop > at || stop == line.length() {
        self.sink.embed(at, tokenizer, line[at:stop], inner)
      } else {
        inner
      }
      Code(language, next)
    }
  }
  if stop < line.length() {
    let (end, _) = self.environment(stop, stop + 4)
    (end, Text)
  } else {
    (stop, Raw(name, next_body))
  }
}

///|
/// One token of math at `at`.
fn Lexer::math(self : Lexer, at : Int32, state : State) -> (Int32, State) {
  let line = self.line
  let n = line.length()
  let sink = self.sink
  let c = line[at]
  // The closing delimiter.
  match (state, line[at:]) {
    (Math(Dollars), ['$', '$', ..]) => {
      sink.push(at, at + 2, keyword)
      return (at + 2, Text)
    }
    (Math(Dollar), ['$', ..]) => {
      sink.push(at, at + 1, keyword)
      return (at + 1, Text)
    }
    (Math(Paren), ['\\', ')', ..]) | (Math(Bracket), ['\\', ']', ..]) => {
      sink.push(at, at + 2, keyword)
      return (at + 2, Text)
    }
    (MathEnvironment(name), ['\\', 'e', 'n', 'd', ..]) if self.closes(at, name) => {
      let (end, _) = self.environment(at, at + 4)
      return (end, Text)
    }
    _ => ()
  }
  match c {
    '%' => {
      sink.push(at, n, comment)
      (n, state)
    }
    '\\' => {
      let end = self.command_end(at)
      if end == at + 1 {
        let stop = if at + 1 < n { at + 2 } else { at + 1 }
        sink.push(at, stop, escape)
        return (stop, state)
      }
      let name = line[at + 1:end]
      if name is ("begin" | "end") {
        return (self.environment(at, end).0, state)
      }
      sink.push(at, end, command)
      if is_text_command(name) {
        let open = self.skip_spaces(end)
        if self.group_end(open, '{', '}') is Some(close) {
          sink.push(open, open + 1, punctuation)
          self.math_text(open + 1, close - 1)
          sink.push(close - 1, close, punctuation)
          return (close, state)
        }
      }
      (end, state)
    }
    'a'..<='z' | 'A'..<='Z' => {
      let mut end = at + 1
      while end < n && is_letter(line[end]) {
        end += 1
      }
      sink.push(at, end, variable)
      (end, state)
    }
    '0'..<='9' | '.' if c != '.' || (at + 1 < n && is_digit(line[at + 1])) => {
      let mut end = at
      while end < n && is_digit(line[end]) {
        end += 1
      }
      if end < n && line[end] == '.' && end + 1 < n && is_digit(line[end + 1]) {
        end += 1
        while end < n && is_digit(line[end]) {
          end += 1
        }
      }
      sink.push(at, end, number)
      (end, state)
    }
    '^' | '_' | '+' | '-' | '*' | '/' | '=' | '<' | '>' | '|' | '!' | '\'' => {
      sink.push(at, at + 1, operator)
      (at + 1, state)
    }
    '{' | '}' | '[' | ']' | '(' | ')' | ',' | ';' | ':' | '&' | '.' => {
      sink.push(at, at + 1, punctuation)
      (at + 1, state)
    }
    _ => (at + 1, state)
  }
}

///|
/// Text inside a math `\text{}` argument over `from..to`: commands and
/// escapes only.
fn Lexer::math_text(self : Lexer, from : Int32, to : Int32) -> Unit {
  let line = self.line
  let mut i = from
  while i < to {
    match line[i] {
      '\\' => {
        let end = self.command_end(i)
        if end > i + 1 {
          self.sink.push(i, end, command)
          i = end
        } else {
          let stop = if i + 1 < to { i + 2 } else { i + 1 }
          self.sink.push(i, stop, escape)
          i = stop
        }
      }
      '{' | '}' => {
        self.sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
}
