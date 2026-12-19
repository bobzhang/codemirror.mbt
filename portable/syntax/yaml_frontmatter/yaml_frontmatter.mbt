///|
/// A document in the language `base` names (GFM by default) that may open
/// with a YAML header, as CodeMirror's `yaml-frontmatter` mode.
///
/// The header starts when the first line with text begins with `---`, and
/// ends with the next line that begins with `---` or `...`; YAML highlights
/// both lines and those between. `resolve` finds `yaml` and `base` by name
/// when they are first needed; a name it does not know leaves that part
/// plain.
pub fn mode(
  base~ : String = "gfm",
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let yaml = Lazy::{ name: "yaml", resolve, tokenizer: None, }
  let body = Lazy::{ name: base, resolve, tokenizer: None, }
  @syntax.Mode::new(
    "yaml-frontmatter",
    initial=Start(None),
    // The body reads a line ahead, as Markdown does for its headings.
    lookahead=1,
    tokenize_line=(text, state, sink) => {
      match state {
        Start(inner) =>
          if text.has_prefix("---") {
            Header(run(yaml, text, None, sink))
          } else if text.length() == 0 {
            // CodeMirror decides at the first line with text.
            let next = run(body, text, inner, sink)
            Start(if next == body.initial() { None } else { next })
          } else {
            Body(run(body, text, inner, sink))
          }
        Header(inner) => {
          let next = run(yaml, text, inner, sink)
          if text.has_prefix("---") || text.has_prefix("...") {
            Body(None)
          } else {
            Header(next)
          }
        }
        Body(inner) => Body(run(body, text, inner, sink))
      }
    },
  )
}

///|
/// The state between two lines: where the line is, with the state of the
/// language that highlights it, `None` before its first line or when
/// nothing resolves it.
#derive(Eq, Hash, Debug)
enum State {
  /// Before the first line with text, which may open a header.
  Start(@syntax.TokenizerState?)
  Header(@syntax.TokenizerState?)
  Body(@syntax.TokenizerState?)
}

///|
/// A language resolved when it is first needed.
priv struct Lazy {
  name : String
  resolve : (String) -> @syntax.Tokenizer?
  mut tokenizer : @syntax.Tokenizer?
}

///|
fn Lazy::get(self : Lazy) -> @syntax.Tokenizer? {
  if self.tokenizer is None {
    // A name that resolves to nothing is tried again on the next line.
    self.tokenizer = (self.resolve)(self.name)
  }
  self.tokenizer
}

///|
fn Lazy::initial(self : Lazy) -> @syntax.TokenizerState? {
  self.get().map(t => t.initial)
}

///|
/// Tokenize `text` in `language`, from `state` or its initial state.
fn run(
  language : Lazy,
  text : StringView,
  state : @syntax.TokenizerState?,
  sink : @syntax.TokenSink,
) -> @syntax.TokenizerState? {
  guard language.get() is Some(tokenizer) else { return None }
  let state = state.unwrap_or(tokenizer.initial)
  Some(sink.embed(0, tokenizer, text, state))
}
