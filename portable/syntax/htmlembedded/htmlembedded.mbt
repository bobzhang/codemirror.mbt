///|
/// HTML with server-side blocks, as CodeMirror's `htmlembedded` mode: the
/// text between `<%` and `%>` is in the language named `script` (plain text
/// without one), and `<%--` ... `--%>` is a comment. Everything else is
/// `htmlmixed`, so `script` and `style` elements are JavaScript and CSS.
///
/// As in CodeMirror, a block opens wherever `<%` appears, even inside an
/// HTML attribute or a script, and each side sees its text cut at the next
/// delimiter as if the line ended there. Each block starts its language
/// afresh. `resolve` finds the languages by name when they are first
/// needed; a name it does not know leaves blocks plain.
pub fn mode(
  script? : String,
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let html = @htmlmixed.mode(resolve~).tokenizer()
  let blocks = Blocks::{ name: script, resolve, tokenizer: None, }
  @syntax.Mode::new(
    match script {
      None => "htmlembedded"
      Some(name) => "htmlembedded/\{name}"
    },
    initial={ html: html.initial, region: Html, },
    tokenize_line=(text, state, sink) => {
      Line::{ text, sink, html, blocks, pos: 0, state, }.run()
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  /// The HTML's state, kept while a block interrupts it.
  html : @syntax.TokenizerState
  region : Region
}

///|
#derive(Eq, Hash, Debug)
priv enum Region {
  Html
  /// Between `<%--` and `--%>`.
  Comment
  /// Between `<%` and `%>`, in the block language's state, or plain.
  Block(@syntax.TokenizerState?)
}

///|
/// The block language, resolved when the first block needs it.
priv struct Blocks {
  name : String?
  resolve : (String) -> @syntax.Tokenizer?
  mut tokenizer : @syntax.Tokenizer?
}

///|
fn Blocks::get(self : Blocks) -> @syntax.Tokenizer? {
  if self.tokenizer is Some(_) {
    return self.tokenizer
  }
  // A name that resolves to nothing is tried again by the next block.
  guard self.name is Some(name) else { return None }
  self.tokenizer = (self.resolve)(name)
  self.tokenizer
}

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  html : @syntax.Tokenizer
  blocks : Blocks
  mut pos : Int32
  mut state : State
}

///|
/// Where `s` next occurs at or after `from`.
fn Line::find(self : Line, s : String, from : Int32) -> Int32? {
  self.text[from:].find(s).map(i => from + i)
}

///|
fn Line::run(self : Line) -> State {
  let n = self.text.length()
  if n == 0 {
    self.segment(0)
  }
  while self.pos < n {
    let pos = self.pos
    match self.state.region {
      Html =>
        // The comment's `<%--` also starts with `<%`.
        match self.find("<%", pos) {
          Some(open) if open == pos =>
            if self.text[pos:].has_prefix("<%--") {
              self.sink.push(pos, pos + 4, comment)
              self.pos = pos + 4
              self.state = { ..self.state, region: Comment, }
            } else {
              self.pos = pos + 2
              let inner = self.blocks.get().map(t => t.initial)
              self.state = { ..self.state, region: Block(inner), }
            }
          open => self.segment(open.unwrap_or(n))
        }
      Comment =>
        match self.find("--%>", pos) {
          Some(close) => {
            self.sink.push(pos, close + 4, comment)
            self.pos = close + 4
            self.state = { ..self.state, region: Html, }
          }
          None => {
            self.sink.push(pos, n, comment)
            self.pos = n
          }
        }
      Block(_) =>
        match self.find("%>", pos) {
          Some(close) if close == pos => {
            self.pos = pos + 2
            self.state = { ..self.state, region: Html, }
          }
          close => self.segment(close.unwrap_or(n))
        }
    }
  }
  self.state
}

///|
/// Tokenize the HTML or the block's text up to `end`, as its line.
fn Line::segment(self : Line, end : Int32) -> Unit {
  let pos = self.pos
  let text = self.text[pos:end]
  match self.state.region {
    Html => {
      let html = self.sink.embed(pos, self.html, text, self.state.html)
      self.state = { ..self.state, html, }
    }
    Block(Some(inner)) =>
      if self.blocks.get() is Some(tokenizer) {
        let inner = self.sink.embed(pos, tokenizer, text, inner)
        self.state = { ..self.state, region: Block(Some(inner)), }
      }
    Block(None) | Comment => ()
  }
  self.pos = end
}
