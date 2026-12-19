///|
/// A CodeMirror mode that highlights with the native tokenizer `tokenizer`
/// instead of a CodeMirror 5 mode.
///
/// Each line is tokenized whole, when CodeMirror asks for its first token,
/// and its tokens are then handed out one by one. A mode that reads ahead
/// sees the lines after the current one through CodeMirror's own lookahead,
/// so the editor re-highlights a line when a line it read changes. A blank
/// line is tokenized without lookahead, because CodeMirror gives
/// `blank_line` no stream.
///
/// The mode does not indent and has no comment syntax of its own: pass
/// `like` to take the comment syntax and properties (such as `fold` and
/// `closeBrackets`) of a CodeMirror mode for the same language.
pub fn mode(
  tokenizer : @syntax.Tokenizer,
  name~ : String = "native",
  like? : @mode.Mode,
) -> @mode.Mode {
  let start_state = _ => {
    (
      { tokenizer, state: tokenizer.initial, tokens: [], next: 0, offset: 0, } :
      LineReader)
    as &@mode.ModeState
  }
  match like {
    None => @mode.Mode::new(name, start_state)
    Some(like) =>
      @mode.Mode::new(
        name,
        start_state,
        line_comment?=like.line_comment,
        block_comment_start?=like.block_comment_start,
        block_comment_end?=like.block_comment_end,
        block_comment_lead?=like.block_comment_lead,
        props=like.props,
      )
  }
}

///|
/// Define the CodeMirror mode `name` (by default `"native"`), which
/// highlights the language its spec's `language` option names, looked up in
/// `registry`: `{ name: "native", language: "moonbit" }`. Each editor gets
/// its own tokenizer. A language the registry does not have is plain text.
///
/// The native mode borrows the comment syntax and properties of the
/// CodeMirror mode or MIME type the spec's `like` option names, or else of
/// the one registered under the language's name, if any, so commenting and
/// folding work as they do there: `{ name: "native", language: "c", like:
/// "text/x-csrc" }`.
pub fn define_mode(
  registry : @syntax.Registry,
  name~ : String = "native",
) -> Unit {
  @mode.define_mode(name, (config, spec) => {
    guard spec.get_string("language") is Some(language) &&
      registry.tokenizer(language) is Some(tokenizer) else {
      return @mode.null_mode()
    }
    let like_name = spec.get_string("like").unwrap_or(language)
    let like = if @mode.has_mode(like_name) ||
      @mode.mime_spec(like_name) is Some(_) {
      Some(@mode.get_mode(config, @mode.ModeSpec::new(like_name)))
    } else {
      None
    }
    mode(tokenizer, name~, like?)
  })
}

///|
/// The tokenizer's state at the start of the line being read, and the
/// tokens of that line once it has been read.
priv struct LineReader {
  tokenizer : @syntax.Tokenizer
  // The state after the last line read.
  mut state : @syntax.TokenizerState
  // The tokens of the line being read. Replaced, never changed, so a copy
  // can share it.
  mut tokens : Array[@syntax.Token]
  // The first token not yet handed out.
  mut next : Int32
  // Where the line starts in the stream's string.
  mut offset : Int32
}

///|
impl @mode.ModeState for LineReader with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for LineReader with fn token(self, stream) {
  if stream.sol() {
    let offset = stream.line_start.clamp(min=0, max=stream.string.length())
    let sink = @syntax.TokenSink::new(Repair, next_line=n => {
      stream.look_ahead(n).map(line => line[:])
    })
    self.state = self.tokenizer.tokenize_line(
      stream.string[offset:],
      self.state,
      sink,
    )
    self.tokens = sink.take()
    self.next = 0
    self.offset = offset
  }
  while self.next < self.tokens.length() &&
        self.offset + self.tokens[self.next].end <= stream.pos {
    self.next += 1
  }
  guard self.next < self.tokens.length() else {
    stream.skip_to_end()
    return None
  }
  let token = self.tokens[self.next]
  let start = self.offset + token.start
  if stream.pos < start {
    // A gap: plain text up to the next token.
    stream.pos = start
    return None
  }
  stream.pos = self.offset + token.end
  self.next += 1
  Some(style(token.tag))
}

///|
impl @mode.ModeState for LineReader with fn blank_line(self) {
  self.state = self.tokenizer.tokenize_line(
    "",
    self.state,
    @syntax.TokenSink::new(Repair),
  )
  self.tokens = []
  self.next = 0
  None
}

///|
impl @mode.ModeState for LineReader with fn get(self, key) {
  match key {
    "state" => Json::string(self.state.to_string())
    "language" => Json::string(self.tokenizer.name)
    _ => Json::null()
  }
}

///|
/// The CodeMirror 5 style classes for `tag`, so CodeMirror's themes color
/// native tokens.
pub fn style(tag : @syntax.Tag) -> String {
  let declaration = tag.has(Declaration)
  let builtin = tag.has(Builtin)
  match tag.token_type() {
    Keyword => "keyword"
    Variable =>
      if declaration {
        "def"
      } else if tag.has(Readonly) {
        "atom"
      } else if builtin {
        "builtin"
      } else {
        "variable"
      }
    Function =>
      if declaration {
        "def"
      } else if builtin {
        "builtin"
      } else {
        "variable-2"
      }
    Type => if builtin { "builtin" } else { "type" }
    Property => "property"
    String => "string"
    Number => "number"
    Comment => "comment"
    Operator => "operator"
    Punctuation => "bracket"
    Tag => "tag"
    Attribute => "attribute"
    Regexp => "string-2"
    Escape => "string-2"
    Meta => "meta"
    Heading => "header"
    Link => "link"
    Emphasis => "em"
    Strong => "strong"
    Quote => "quote"
    Inserted => "positive"
    Deleted => "negative"
    Invalid => "error"
  }
}
