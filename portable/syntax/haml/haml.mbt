///|
/// Haml as a `Mode[State]`, following CodeMirror's `haml` mode.
///
/// At the start of a line, `!!!` is a doctype, `%name` a tag, `#id` and
/// `.class` attributes, `/` a comment, and `-` or `=` start Ruby that runs
/// to the end of the line (and on to the next line after a trailing `,`).
/// `-#` is a silent comment. Lines indented under a comment are comments.
/// After a tag or attribute, `{...}` and `(...)` are Ruby up to the first
/// closing bracket outside a string. Everything else is `htmlmixed`.
///
/// `resolve` finds `ruby`, and `htmlmixed`'s JavaScript and CSS, by name
/// when they are first needed; without them those parts are plain.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let html = @htmlmixed.mode(resolve~).tokenizer()
  let ruby = Ruby::{ resolve, tokenizer: None, }
  @syntax.Mode::new(
    "haml",
    initial={ html: html.initial, ruby: None, region: Html, previous: Other, },
    tokenize_line=(text, state, sink) => {
      let line = Line::{
        text,
        sink,
        html,
        ruby,
        indented: @syntax.leading_whitespace(text).0,
        line_start: true,
        pos: 0,
        state,
      }
      line.run()
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// The HTML's state, kept while Haml and Ruby interrupt it.
  html : @syntax.TokenizerState
  /// Ruby's state, shared by every Ruby part as in CodeMirror; `None` for
  /// its initial state.
  ruby : @syntax.TokenizerState?
  region : Region
  previous : Previous
}

///|
/// Who reads the next text.
#derive(Eq, Hash, Debug)
priv enum Region {
  Html
  /// Ruby to the end of the line.
  Code
  /// Ruby attributes up to `close` outside a string. `quote` is the open
  /// string's quote, or 0, and `depth` the open `#{` in it.
  Attributes(close~ : UInt16, quote~ : UInt16, depth~ : Int32)
}

///|
/// What the last highlighted token was, as far as Haml cares.
#derive(Eq, Hash, Debug)
priv enum Previous {
  Other
  /// A Haml comment, on a line indented this far.
  Comment(Int32)
  Tag
  Attribute
  /// The bracket that closed Ruby attributes.
  Close
}

///|
/// Ruby, resolved when it is first needed.
priv struct Ruby {
  resolve : (String) -> @syntax.Tokenizer?
  mut tokenizer : @syntax.Tokenizer?
}

///|
fn Ruby::get(self : Ruby) -> @syntax.Tokenizer? {
  if self.tokenizer is None {
    // When nothing resolves it, the next Ruby part tries again.
    self.tokenizer = (self.resolve)("ruby")
  }
  self.tokenizer
}

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  html : @syntax.Tokenizer
  ruby : Ruby
  /// The line's indentation in columns.
  indented : Int32
  /// No token has been read on this line yet.
  mut line_start : Bool
  mut pos : Int32
  mut state : State
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\u{b}' | '\u{c}' | 0xa0)
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// The end of the run of `ok` characters from `from`.
fn Line::run_of(self : Line, from : Int32, ok : (UInt16) -> Bool) -> Int32 {
  let mut end = from
  while end < self.text.length() && ok(self.text[end]) {
    end += 1
  }
  end
}

///|
fn Line::set_region(self : Line, region : Region) -> Unit {
  self.state = { ..self.state, region, }
}

///|
fn Line::set_previous(self : Line, previous : Previous) -> Unit {
  self.state = { ..self.state, previous, }
}

///|
fn Line::run(self : Line) -> State {
  let n = self.text.length()
  while self.pos < n {
    if is_space(self.text[self.pos]) {
      self.pos = self.run_of(self.pos, is_space)
      continue
    }
    match self.state.region {
      Html => self.html_token()
      Code | Attributes(..) => self.ruby_token()
    }
    self.line_start = false
  }
  // Ruby code continues on the next line only after a trailing `,`. (Not
  // copied from CodeMirror: trailing spaces do not keep it going.)
  if self.state.region is Code {
    let mut last = n - 1
    while last >= 0 && is_space(self.text[last]) {
      last -= 1
    }
    if last >= 0 && self.text[last] != ',' {
      self.set_region(Html)
    }
  }
  self.state
}

///|
fn Line::html_token(self : Line) -> Unit {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  if self.state.previous is Comment(indented) && self.indented > indented {
    // Indented under a comment: a comment too, which keeps measuring from
    // the comment's own indentation.
    self.sink.push(pos, n, comment)
    self.pos = n
    return
  }
  let c = text[pos]
  if self.line_start {
    if text[pos:].has_prefix("!!") {
      self.sink.push(pos, n, tag)
      self.pos = n
      self.set_previous(Other)
      return
    }
    if c == '%' {
      let name = self.run_of(pos + 1, c => is_word(c) || c == ':')
      let full = self.run_of(name, c => is_word(c) || c is (':' | '#' | '.'))
      if full > pos + 1 && full < n && text[full] == '=' {
        self.sink.push(pos, full + 1, tag)
        self.pos = full + 1
        self.set_previous(Tag)
        self.set_region(Code)
        return
      }
      if name > pos + 1 {
        self.sink.push(pos, name, tag)
        self.pos = name
        self.set_previous(Tag)
        return
      }
    }
    if c == '/' {
      self.sink.push(pos, n, comment)
      self.pos = n
      self.set_previous(Comment(self.indented))
      return
    }
  }
  if (self.line_start || self.state.previous is Tag) && c is ('#' | '.') {
    let end = self.run_of(pos + 1, c => is_word(c) || c is ('-' | '#' | '.'))
    self.sink.push(pos, end, attribute)
    self.pos = end
    self.set_previous(Attribute)
    return
  }
  if self.line_start && c is ('=' | '-') && !text[pos:].has_prefix("-->") {
    self.set_region(Code)
    self.ruby_token()
    return
  }
  if self.state.previous is (Tag | Close | Attribute) {
    if c == '(' {
      self.set_region(Attributes(close=')', quote=0, depth=0))
      self.ruby_token()
      return
    }
    if c == '{' {
      if text[pos:].has_prefix("{%") {
        // CodeMirror skips the rest of the line, unstyled.
        self.pos = n
        return
      }
      self.set_region(Attributes(close='}', quote=0, depth=0))
      self.ruby_token()
      return
    }
  }
  if self.embed(self.html, n, self.state.html) is Some(html) {
    self.state = { ..self.state, html, }
  }
}

///|
/// Run `tokenizer` from `pos` to `end` in `state`. Returns its new state,
/// and makes the text the previous token when it highlighted any of it.
fn Line::embed(
  self : Line,
  tokenizer : @syntax.Tokenizer,
  end : Int32,
  state : @syntax.TokenizerState,
) -> @syntax.TokenizerState? {
  let tokens = self.sink.tokens()
  let count = tokens.length()
  let last = if count > 0 { Some(tokens[count - 1]) } else { None }
  let next = self.sink.embed(
    self.pos,
    tokenizer,
    self.text[self.pos:end],
    state,
  )
  self.pos = end
  let tokens = self.sink.tokens()
  let now = tokens.length()
  if now != count || (now > 0 && Some(tokens[now - 1]) != last) {
    self.set_previous(Other)
  }
  Some(next)
}

///|
fn Line::ruby_token(self : Line) -> Unit {
  let text = self.text
  let n = text.length()
  let pos = self.pos
  if self.state.region is Attributes(close~, quote=0, depth=0) &&
    text[pos] == close {
    self.pos = pos + 1
    self.set_region(Html)
    self.set_previous(Close)
    return
  }
  if text[pos:].has_prefix("-#") {
    self.sink.push(pos, n, comment)
    self.pos = n
    self.set_previous(Comment(self.indented))
    return
  }
  let end = match self.state.region {
    Attributes(close~, quote~, depth~) => {
      let (end, quote, depth) = scan(text, pos, close, quote, depth)
      self.set_region(Attributes(close~, quote~, depth~))
      end
    }
    _ => n
  }
  match self.ruby.get() {
    Some(ruby) => {
      let state = self.state.ruby.unwrap_or(ruby.initial)
      if self.embed(ruby, end, state) is Some(next) {
        let next = if next == ruby.initial { None } else { Some(next) }
        self.state = { ..self.state, ruby: next, }
      }
    }
    None => self.pos = end
  }
}

///|
/// Where Ruby attributes reach `close` outside a string, from `from` with
/// `quote` and `depth` open, or the line's end; and what is open there.
/// Strings are `'...'` and `"..."` with backslash escapes, and `#{...}` in
/// double quotes.
fn scan(
  text : StringView,
  from : Int32,
  close : UInt16,
  quote : UInt16,
  depth : Int32,
) -> (Int32, UInt16, Int32) {
  let n = text.length()
  let mut quote = quote
  let mut depth = depth
  let mut i = from
  while i < n {
    let c = text[i]
    if depth > 0 {
      if c == '{' {
        depth += 1
      } else if c == '}' {
        depth -= 1
      }
    } else if quote != 0 {
      if c == '\\' {
        i += 1
      } else if c == quote {
        quote = 0
      } else if quote == '"' && c == '#' && i + 1 < n && text[i + 1] == '{' {
        depth = 1
        i += 1
      }
    } else if c == close {
      return (i, 0, 0)
    } else if c is ('"' | '\'') {
      quote = c
    }
    i += 1
  }
  (n, quote, depth)
}
