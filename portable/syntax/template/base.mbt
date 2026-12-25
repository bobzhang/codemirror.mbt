///|
/// The language a template highlights the text between its tags in,
/// resolved lazily by name.
///
/// A template mode keeps the base language's `TokenizerState` in its own
/// state and runs the base over each stretch of text between two template
/// tags, as CodeMirror's multiplexing modes do: the base never sees the
/// template syntax, and its state carries from one stretch to the next and
/// across lines. Whatever the base cannot know across a tag, such as a
/// JavaScript line comment that a tag interrupts, ends at the tag.
///
/// The names are tried in order the first time the base is needed, from a
/// mode's line function, never while the registry is building. The result
/// is remembered, a missing base included: a registry never changes.
struct Base {
  resolve : (String) -> @syntax.Tokenizer?
  names : ReadOnlyArray[String]
  mut resolved : Bool
  mut tokenizer : @syntax.Tokenizer?
}

///|
/// A base language: the first of `names` that `resolve` knows, or plain
/// text when it knows none.
#alias(new, pending_deprecated="Use `Base(...)` instead")
pub fn Base::Base(
  resolve : (String) -> @syntax.Tokenizer?,
  names : ReadOnlyArray[String],
) -> Base {
  { resolve, names, resolved: false, tokenizer: None, }
}

///|
/// HTML as a template's base: `htmlmixed` when the registry has it, so
/// scripts and styles highlight too, else `html`, else plain text.
pub fn Base::html(resolve : (String) -> @syntax.Tokenizer?) -> Base {
  Base::new(resolve, ["htmlmixed", "html"])
}

///|
fn Base::get(self : Base) -> @syntax.Tokenizer? {
  if !self.resolved {
    self.resolved = true
    for name in self.names {
      if (self.resolve)(name) is Some(tokenizer) {
        self.tokenizer = Some(tokenizer)
        break
      }
    }
  }
  self.tokenizer
}

///|
/// Run the base over `line[start:end]` from `state`, and return the state
/// after it. `None` stands for the base's initial state, so a template
/// state does not depend on whether the base has been resolved yet; a base
/// that returns to its initial state gives `None` again. Without a base the
/// text stays plain and the state stays `None`.
pub fn Base::embed(
  self : Base,
  sink : @syntax.TokenSink,
  line : StringView,
  start : Int32,
  end : Int32,
  state : @syntax.TokenizerState?,
) -> @syntax.TokenizerState? {
  guard self.get() is Some(tokenizer) else { return None }
  let from = state.unwrap_or(tokenizer.initial)
  // The base sees no line past this one: the next line holds template
  // syntax it must not read.
  let next = sink.embed(start, tokenizer, line[start:end], from, following=_ => {
    None
  })
  if next == tokenizer.initial {
    None
  } else {
    Some(next)
  }
}
