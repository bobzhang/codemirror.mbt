///|
/// XML, or HTML with `html=true`, as a `Mode[State]`.
///
/// Tags, attributes, entities, comments, CDATA sections, processing
/// instructions and doctypes are recognized, and all of them may span lines.
/// HTML differs in three ways: attribute values may be unquoted, names are
/// case-insensitive, and the content of `script`, `style`, `textarea` and
/// `title` is raw text that ends only at its closing tag. Raw text is not
/// highlighted yet: script and style are not embedded.
///
/// With `match_tags=true` the state also holds the stack of open elements,
/// and an end tag that closes no open element is invalid. HTML's void
/// elements and implied end tags (`<li>` closes an open `li`, a block closes
/// an open `p`) follow CodeMirror's XML mode. The stack makes the state
/// unbounded and changes it at every tag, so an edit that opens or closes an
/// element changes the state of every line after it. Without it, which is
/// the default, the state is the lexical context alone.
///
/// `content` highlights the content of some elements as other languages,
/// as `htmlmixed` does for `script` and `style`: see `Content`. The mode
/// then reads one line ahead, for the languages it embeds.
pub fn mode(
  html~ : Bool = false,
  match_tags~ : Bool = false,
  content? : Content,
) -> @syntax.Mode[State] {
  let config = Config::{
    html,
    match_tags,
    content: content.map(content => Embedding::{
      content,
      names: Map([]),
      tokenizers: [],
    }),
  }
  @syntax.Mode::new(
    if html {
      "html"
    } else {
      "xml"
    },
    initial={ lex: Text, open: @list.List([]), pending: None, },
    lookahead=if content is Some(_) { 1 } else { 0 },
    tokenize_line=(line, state, sink) => {
      let line = Line::{
        text: line,
        sink,
        config,
        pos: 0,
        lex: state.lex,
        open: state.open,
        pending: state.pending,
        pending_from: 0,
      }
      line.run()
    },
  )
}

///|
/// The elements whose content other languages highlight, for
/// `mode(content=...)`.
///
/// After the start tag of one of `tags` (lowercase names), `language` gets
/// the element's name and the text of its start tag after the name, with
/// each line break read as a space, and names the content's language, or
/// `None` for plain text. `resolve` finds the language by that name; a name
/// it does not know leaves the content plain. Names are resolved when a
/// tag needs them, and remembered per name by each tokenizer.
///
/// The content ends at the first `</name>` (spaces allowed inside, case
/// ignored), even inside a string or comment of the embedded language, and
/// the embedded language reads ahead only to the line that has it. A start
/// tag closed by `/>` has plain content up to `</name>` too, as in
/// CodeMirror.
pub struct Content {
  tags : ReadOnlyArray[String]
  language : (String, String) -> String?
  resolve : (String) -> @syntax.Tokenizer?
}

///|
/// The content of `tags` in the languages that `language` names, found
/// with `resolve`.
#alias(new, pending_deprecated="Use `Content(...)` instead")
pub fn Content::Content(
  tags~ : ReadOnlyArray[String],
  language~ : (String, String) -> String?,
  resolve~ : (String) -> @syntax.Tokenizer?,
) -> Content {
  { tags, language, resolve, }
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  lex : Lex
  /// The open elements, innermost first, when tags are matched.
  open : @list.List[String]
  /// In a start tag whose element has embedded content: the tag's text
  /// after its name on the lines before this one.
  pending : String?
}

///|
/// Where a line starts, lexically.
#derive(Eq, Hash, Debug)
priv enum Lex {
  Text
  /// Inside a start tag (or an end tag, when `closing`) after its name.
  /// `name` is the element's name when it matters: when tags are matched,
  /// or for an HTML raw-text element. Otherwise it is empty.
  InTag(name~ : String, closing~ : Bool)
  /// Inside a quoted attribute value of a start tag.
  Value(quote~ : UInt16, name~ : String)
  Comment
  CData
  /// `<? ... ?>`.
  Instruction
  /// `<!DOCTYPE ...>` and other declarations, inside `[...]` when `subset`.
  Declaration(subset~ : Bool)
  /// The content of an HTML raw-text element, until `</name`.
  RawText(String)
  /// The content of an element in `Content::tags`, until `</name>`: in the
  /// language at index `language` of the mode's embedding, in state
  /// `inner`, or plain when `language` is -1 and `inner` is `None`.
  Embedded(name~ : String, language~ : Int32, inner~ : @syntax.TokenizerState?)
}

///|
priv struct Config {
  html : Bool
  match_tags : Bool
  content : Embedding?
}

///|
/// `Content` and the languages resolved for it so far. Resolution is
/// memoized here, per exact name, so a state stores only a small index.
priv struct Embedding {
  content : Content
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
/// Names that resolve to nothing are not remembered.
fn Embedding::index(self : Embedding, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  guard (self.content.resolve)(name) is Some(tokenizer) else { return -1 }
  self.tokenizers.push(tokenizer)
  let index = self.tokenizers.length() - 1
  self.names[name] = index
  index
}

///|
/// Whether the content of element `name` is embedded.
fn Config::embeds(self : Config, name : String) -> Bool {
  self.content is Some(embedding) && embedding.content.tags.contains(name)
}

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  config : Config
  mut pos : Int32
  mut lex : Lex
  mut open : @list.List[String]
  /// See `State::pending`.
  mut pending : String?
  /// Where this line's part of the pending start tag text begins.
  mut pending_from : Int32
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\n' | '\r' | '\u{c}')
}

///|
/// A character that may start a tag name.
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | ':') || c >= 0x80
}

///|
/// A character that may continue a tag or attribute name.
fn is_name(c : UInt16) -> Bool {
  !(is_space(c) || c is ('/' | '>' | '<' | '=' | '"' | '\''))
}

///|
fn Line::at_end(self : Line) -> Bool {
  self.pos >= self.text.length()
}

///|
fn Line::looking_at(self : Line, s : String) -> Bool {
  self.text[self.pos:].has_prefix(s)
}

///|
fn Line::push(self : Line, start : Int32, end : Int32, t : @syntax.Tag) -> Unit {
  self.sink.push(start, end, t)
  self.pos = end
}

///|
/// Find `close` from `pos`. Pushes `tag` up to and including it and returns
/// true, or to the line end and returns false.
fn Line::until(self : Line, close : String, t : @syntax.Tag) -> Bool {
  let start = self.pos
  match self.text[start:].find(close) {
    Some(offset) => {
      self.push(start, start + offset + close.length(), t)
      true
    }
    None => {
      self.push(start, self.text.length(), t)
      false
    }
  }
}

///|
fn Line::run(self : Line) -> State {
  while !self.at_end() {
    match self.lex {
      Text => self.text_run()
      InTag(name~, closing~) => self.in_tag(name, closing)
      Value(quote~, name~) =>
        if self.value(quote) {
          self.lex = InTag(name~, closing=false)
        }
      Comment => if self.until("-->", comment) { self.lex = Text }
      CData => {
        let start = self.pos
        match self.text[start:].find("]]>") {
          Some(offset) => {
            self.push(start, start + offset, string)
            self.push(self.pos, self.pos + 3, meta)
            self.lex = Text
          }
          None => self.push(start, self.text.length(), string)
        }
      }
      Instruction => if self.until("?>", meta) { self.lex = Text }
      Declaration(subset~) => self.declaration(subset)
      RawText(name) => self.raw_text(name)
      Embedded(name~, language~, inner~) => self.embedded(name, language, inner)
    }
  }
  // Embedded content sees its blank lines too.
  if self.text.length() == 0 && self.lex is Embedded(name~, language~, inner~) {
    self.embedded(name, language, inner)
  }
  let pending = match self.pending {
    // CodeMirror adds a space at the end of each line that has text of the
    // tag after its name.
    Some(before) => {
      let n = self.text.length()
      if self.pending_from < n && before.length() < pending_limit {
        let text = before + self.text[self.pending_from:].to_owned() + " "
        if text.length() > pending_limit {
          Some(text[:pending_limit].to_owned())
        } else {
          Some(text)
        }
      } else {
        Some(before)
      }
    }
    None => None
  }
  { lex: self.lex, open: self.open, pending, }
}

///|
/// Text up to the next markup, with its entities.
fn Line::text_run(self : Line) -> Unit {
  let text = self.text
  let n = text.length()
  while self.pos < n {
    match text[self.pos] {
      '<' => {
        self.markup()
        return
      }
      '&' => self.entity()
      _ => self.pos += 1
    }
  }
}

///|
/// `&name;`, `&#123;` or `&#x1F;`. A lone `&` is left plain.
fn Line::entity(self : Line) -> Unit {
  let length = entity_length(self.text[self.pos:])
  if length > 0 {
    self.push(self.pos, self.pos + length, escape)
  } else {
    self.pos += 1
  }
}

///|
/// The length of the entity reference at the start of `text`, or 0.
fn entity_length(text : StringView) -> Int32 {
  lexmatch text with longest {
    (
      re"^&(?:#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z_:][A-Za-z0-9_:.\-]*);" as e,
      after=_,
    ) => e.length()
    _ => 0
  }
}

///|
/// Markup at `<`: a tag, a comment, CDATA, a declaration or an
/// instruction. A `<` that starts none of them is plain text.
fn Line::markup(self : Line) -> Unit {
  let start = self.pos
  if self.looking_at("<!--") {
    self.pos = start + 4
    self.sink.push(start, start + 4, comment)
    self.lex = Comment
  } else if self.looking_at("<![CDATA[") {
    self.push(start, start + 9, meta)
    self.lex = CData
  } else if self.looking_at("<!") {
    self.push(start, start + 2, meta)
    self.lex = Declaration(subset=false)
  } else if self.looking_at("<?") {
    self.push(start, start + 2, meta)
    self.lex = Instruction
  } else {
    let closing = self.looking_at("</")
    let name_start = if closing { start + 2 } else { start + 1 }
    let n = self.text.length()
    if name_start >= n || !is_name_start(self.text[name_start]) {
      // `<` before a space, a digit or punctuation: not a tag.
      self.pos = start + 1
      return
    }
    let mut end = name_start + 1
    while end < n && is_name(self.text[end]) {
      end += 1
    }
    self.push(start, name_start, punctuation)
    let name = self.text[name_start:end].to_owned()
    let name = if self.config.html { name.to_lower() } else { name }
    self.push(name_start, end, if closing { self.close_tag(name) } else { tag })
    if !closing && self.config.match_tags {
      self.implied_ends(name)
    }
    if !closing && self.config.embeds(name) {
      self.pending = Some("")
      self.pending_from = end
    }
    self.lex = InTag(name=self.remembered(name), closing~)
  }
}

///|
/// The name kept in the state while inside a tag: only when it matters.
fn Line::remembered(self : Line, name : String) -> String {
  if self.config.match_tags ||
    (self.config.html && is_raw_text(name)) ||
    self.config.embeds(name) {
    name
  } else {
    ""
  }
}

///|
/// Inside a tag: attributes up to `>` or `/>`.
fn Line::in_tag(self : Line, name : String, closing : Bool) -> Unit {
  let text = self.text
  let n = text.length()
  while self.pos < n {
    let start = self.pos
    match text[start] {
      c if is_space(c) => self.pos += 1
      '>' => {
        self.push(start, start + 1, punctuation)
        self.end_tag(name, closing, false, start)
        return
      }
      '/' if start + 1 < n && text[start + 1] == '>' => {
        self.push(start, start + 2, punctuation)
        self.end_tag(name, closing, true, start)
        return
      }
      '<' => {
        // An unclosed tag: the next one starts here.
        self.lex = Text
        self.pending = None
        return
      }
      '=' => {
        self.push(start, start + 1, operator)
        while self.pos < n && is_space(text[self.pos]) {
          self.pos += 1
        }
        guard self.pos < n else { return }
        match text[self.pos] {
          '"' | '\'' as quote => {
            self.sink.push(self.pos, self.pos + 1, string)
            self.pos += 1
            if !self.value(quote) {
              self.lex = Value(quote~, name~)
              return
            }
          }
          '>' => ()
          _ => {
            // An unquoted value, which only HTML allows.
            let value_start = self.pos
            while self.pos < n &&
                  !is_space(text[self.pos]) &&
                  text[self.pos] != '>' {
              self.pos += 1
            }
            self.sink.push(
              value_start,
              self.pos,
              if self.config.html {
                string
              } else {
                invalid
              },
            )
          }
        }
      }
      '"' | '\'' as quote => {
        // A value without a name.
        self.sink.push(start, start + 1, invalid)
        self.pos += 1
        if !self.value(quote) {
          self.lex = Value(quote~, name~)
          return
        }
      }
      _ => {
        let mut end = start + 1
        while end < n && is_name(text[end]) {
          end += 1
        }
        self.push(start, end, attribute)
      }
    }
  }
}

///|
/// A quoted attribute value from `pos` to its closing quote, with its
/// entities. Returns whether it closed.
fn Line::value(self : Line, quote : UInt16) -> Bool {
  let text = self.text
  let n = text.length()
  let mut run = self.pos
  while self.pos < n {
    let c = text[self.pos]
    if c == quote {
      self.push(run, self.pos + 1, string)
      return true
    }
    let length = if c == '&' { entity_length(text[self.pos:]) } else { 0 }
    if length > 0 {
      self.sink.push(run, self.pos, string)
      self.push(self.pos, self.pos + length, escape)
      run = self.pos
      continue
    }
    self.pos += 1
  }
  self.sink.push(run, n, string)
  false
}

///|
/// After `>` or `/>`, which starts at `at`: open the element, or enter raw
/// text or embedded content.
fn Line::end_tag(
  self : Line,
  name : String,
  closing : Bool,
  self_closing : Bool,
  at : Int32,
) -> Unit {
  self.lex = Text
  if self.pending is Some(before) {
    self.pending = None
    if !closing && self.config.content is Some(embedding) {
      let attributes = before + self.text[self.pending_from:at].to_owned()
      let language = if self_closing {
        -1
      } else {
        match (embedding.content.language)(name, attributes) {
          Some(language) => embedding.index(language)
          None => -1
        }
      }
      let inner = if language >= 0 {
        Some(embedding.tokenizers[language].initial)
      } else {
        None
      }
      if self.config.match_tags &&
        !self_closing &&
        !(self.config.html && is_void(name)) {
        self.open = self.open.prepend(name)
      }
      self.lex = Embedded(name~, language~, inner~)
      return
    }
  }
  guard !closing && !self_closing else { return }
  if self.config.match_tags && !(self.config.html && is_void(name)) {
    self.open = self.open.prepend(name)
  }
  if self.config.html && is_raw_text(name) {
    // Raw text ends at `</name`, which then closes the element as usual.
    self.lex = RawText(name)
  }
}

///|
/// The tag for the name of an end tag, popping the element it closes.
fn Line::close_tag(self : Line, name : String) -> @syntax.Tag {
  guard self.config.match_tags else { return tag }
  if self.config.html &&
    self.open is More(top, tail~) &&
    top != name &&
    is_implicitly_closed(top) {
    self.open = tail
  }
  match self.open {
    More(top, tail~) if top == name => {
      self.open = tail
      tag
    }
    _ => invalid
  }
}

///|
/// Close the open elements that a new `name` element ends in HTML.
fn Line::implied_ends(self : Line, name : String) -> Unit {
  guard self.config.html else { return }
  while self.open is More(top, tail~) && grabs(top, name) {
    self.open = tail
  }
}

///|
/// `<!DOCTYPE ...>`, with an internal subset in brackets.
fn Line::declaration(self : Line, subset : Bool) -> Unit {
  let text = self.text
  let n = text.length()
  let start = self.pos
  let mut subset = subset
  let mut i = start
  while i < n {
    match text[i] {
      '[' => subset = true
      ']' => subset = false
      '>' if !subset => {
        self.push(start, i + 1, meta)
        self.lex = Text
        return
      }
      _ => ()
    }
    i += 1
  }
  self.push(start, n, meta)
  self.lex = Declaration(subset~)
}

///|
/// Raw text up to `</name`, which starts an end tag.
fn Line::raw_text(self : Line, name : String) -> Unit {
  let text = self.text
  let n = text.length()
  let mut i = self.pos
  while i + 1 < n {
    if text[i] == '<' && text[i + 1] == '/' {
      let end = i + 2 + name.length()
      if end <= n &&
        text[i + 2:end].to_lower() == name &&
        (end == n || !is_name(text[end])) {
        self.pos = i
        self.lex = Text
        return
      }
    }
    i += 1
  }
  self.pos = n
}

///|

///|
/// How much of a start tag's text over several lines the state keeps for
/// choosing its content's language: a tag over thousands of lines would
/// otherwise copy a growing text at every line.
const PENDING_LIMIT : Int32 = 4096

///|
let pending_limit : Int32 = PENDING_LIMIT

///|
/// Embedded content up to `</name>`, which then starts an end tag.
fn Line::embedded(
  self : Line,
  name : String,
  language : Int32,
  inner : @syntax.TokenizerState?,
) -> Unit {
  let text = self.text
  let start = self.pos
  let close = find_close(text, start, name)
  let end = close.unwrap_or(text.length())
  if self.config.content is Some(embedding) &&
    inner is Some(state) &&
    (close is None || end > start) {
    let next = self.sink.embed(
      start,
      embedding.tokenizers[language],
      text[start:end],
      state,
      // The mode reads one line ahead, so this sees only the next line:
      // nothing if the content ends on this one, and only the content before
      // the end tag on the line that holds it.
      following=line => {
        if close is Some(_) {
          None
        } else {
          match find_close(line, 0, name) {
            Some(0) => None
            Some(at) => Some(line[:at])
            None => Some(line)
          }
        }
      },
    )
    if close is None {
      self.lex = Embedded(name~, language~, inner=Some(next))
    }
  }
  self.pos = end
  if close is Some(_) {
    self.lex = Text
  }
}

///|
/// Where the first `</name>` at or after `from` starts, allowing spaces
/// after `</` and before `>` and ignoring ASCII case.
fn find_close(text : StringView, from : Int32, name : String) -> Int32? {
  let n = text.length()
  let mut i = from
  while i + 1 < n {
    if text[i] == '<' && text[i + 1] == '/' {
      let mut j = i + 2
      while j < n && is_space(text[j]) {
        j += 1
      }
      let end = j + name.length()
      if end <= n && text[j:end].to_lower() == name {
        let mut k = end
        while k < n && is_space(text[k]) {
          k += 1
        }
        if k < n && text[k] == '>' {
          return Some(i)
        }
      }
    }
    i += 1
  }
  None
}

///|
/// HTML elements whose content is raw text.
fn is_raw_text(name : String) -> Bool {
  name is ("script" | "style" | "textarea" | "title")
}

///|
/// HTML elements that never have content or an end tag.
fn is_void(name : String) -> Bool {
  name
  is ("area"
  | "base"
  | "br"
  | "col"
  | "command"
  | "embed"
  | "frame"
  | "hr"
  | "img"
  | "input"
  | "keygen"
  | "link"
  | "meta"
  | "param"
  | "source"
  | "track"
  | "wbr"
  | "menuitem")
}

///|
/// HTML elements whose end tag may be left out.
fn is_implicitly_closed(name : String) -> Bool {
  name
  is ("dd"
  | "li"
  | "optgroup"
  | "option"
  | "p"
  | "rp"
  | "rt"
  | "tbody"
  | "td"
  | "tfoot"
  | "th"
  | "tr")
}

///|
/// Whether an open `parent` element ends when a `next` element starts.
fn grabs(parent : String, next : String) -> Bool {
  match parent {
    "dd" | "dt" => next is ("dd" | "dt")
    "li" => next == "li"
    "option" => next is ("option" | "optgroup")
    "optgroup" => next == "optgroup"
    "rp" | "rt" => next is ("rp" | "rt")
    "tbody" => next is ("tbody" | "tfoot")
    "td" | "th" => next is ("td" | "th")
    "tfoot" => next == "tbody"
    "thead" => next is ("tbody" | "tfoot")
    "tr" => next == "tr"
    "p" =>
      next
      is ("address"
      | "article"
      | "aside"
      | "blockquote"
      | "dir"
      | "div"
      | "dl"
      | "fieldset"
      | "footer"
      | "form"
      | "h1"
      | "h2"
      | "h3"
      | "h4"
      | "h5"
      | "h6"
      | "header"
      | "hgroup"
      | "hr"
      | "menu"
      | "nav"
      | "ol"
      | "p"
      | "pre"
      | "section"
      | "table"
      | "ul")
    _ => false
  }
}
