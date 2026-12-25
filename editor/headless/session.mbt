// A document with syntax highlighting, for hosts without a browser: a
// terminal editor, a server, or tests. It runs CodeMirror's document model and
// highlighter unchanged; editing goes through the document itself.
//
// The host owns the schedule. It calls `highlight_to` with a line budget when
// it has time (for example, each frame for the lines it is about to show) and
// renders `line_spans` for lines that are ready. On native and Wasm-GC it also
// calls `@model.run_deferred_tasks()` after handling each input, which delivers
// the events the document deferred; on JavaScript a timer does that. A mode is
// available once its package (for example `bobzhang/codemirror/modes/go`) is
// linked into the program.

///|
pub struct Session {
  doc : @model.Doc
  mut spec : @mode.ModeSpec
  mut config : @mode.ModeConfig
  mut mode_gen : Int32
}

///|
/// A session over `text`, highlighted with the mode `mode` names (a mode name
/// or MIME type; unknown names give plain text).
#alias(new, pending_deprecated="Use `Session(...)` instead")
pub fn Session::Session(
  text : String,
  mode~ : @mode.ModeSpec = @mode.ModeSpec::new("null"),
  config~ : @mode.ModeConfig = @mode.ModeConfig::new(),
) -> Session {
  let session = {
    doc: @model.Doc::new(text, mode~),
    spec: mode,
    config: with_tab_fallback(config),
    mode_gen: 0,
  }
  session.install_mode()
  session
}

///|
/// The document, for editing, undo and redo, selections, marks and events.
pub fn Session::doc(self : Session) -> @model.Doc {
  self.doc
}

///|
/// Highlight with another mode, or with another configuration (indent unit,
/// tab size). Cached highlighting is discarded.
pub fn Session::set_mode(
  self : Session,
  spec : @mode.ModeSpec,
  config? : @mode.ModeConfig,
) -> Unit {
  self.spec = spec
  match config {
    Some(c) => self.config = with_tab_fallback(c)
    None => ()
  }
  self.install_mode()
}

///|
fn Session::install_mode(self : Session) -> Unit {
  self.doc.set_mode_option(self.spec)
  self.doc.set_mode(@mode.get_mode(self.config, self.spec))
  self.doc.reset_highlighting()
  self.mode_gen += 1
}

///|
/// The highlighter's inputs, with the browser editor's defaults. Every line is
/// styled, so a host can show any of them.
fn Session::highlight_config(self : Session) -> @model.HighlightConfig {
  {
    tab_size: self.config.tab_size,
    flatten_spans: true,
    add_mode_class: false,
    max_highlight_length: 10000,
    mode_gen: self.mode_gen,
    overlays: [],
    view_from: self.doc.first,
    view_to: self.doc.first + self.doc.size(),
  }
}

///|
/// Highlight towards line `to` (exclusive), at most `max_lines` lines in this
/// call, continuing where the previous call stopped. Returns the lines whose
/// styles changed. Edits move the highlighted range back to the first changed
/// line.
pub fn Session::highlight_to(
  self : Session,
  to : Int32,
  max_lines~ : Int32 = 2147483647,
) -> Array[Int32] {
  let doc = self.doc
  let end = to.min(doc.first + doc.size())
  if max_lines <= 0 || doc.highlight_frontier >= end {
    return []
  }
  let mut done = 0
  let gen = self.mode_gen
  let changed = @model.highlight_slice(doc, self.highlight_config(), end, () => {
    done += 1
    done >= max_lines || self.mode_gen != gen
  })
  if self.mode_gen != gen {
    // A tokenizer switched the mode during the slice, which then went on
    // with the old mode: discard what it did.
    doc.reset_highlighting()
    return []
  }
  changed
}

///|
/// The first line that is not highlighted yet.
pub fn Session::highlighted_to(self : Session) -> Int32 {
  self.doc.highlight_frontier
}

///|
/// The styled spans of a highlighted line: half-open UTF-16 offsets, with
/// `None` for unstyled text. A blank line has none. `None` when the line does
/// not exist or is not highlighted yet.
pub fn Session::line_spans(
  self : Session,
  line : Int32,
) -> Array[@tokenizer.Span]? {
  let doc = self.doc
  guard line >= doc.first && line < doc.highlight_frontier else { return None }
  guard doc.get_line_handle(line) is Some(handle) else { return None }
  guard handle.styles is Some(styles) && styles.mode_gen == self.mode_gen else {
    return None
  }
  let spans : Array[@tokenizer.Span] = []
  let mut start = 0
  for i, end in styles.ends {
    spans.push({ start, end, style: styles.styles[i], })
    start = end
  }
  Some(spans)
}

///|
/// Release the document (see `@model.Doc::dispose`). It must not be linked to
/// other documents, and its pending events must have been delivered first:
/// on native and Wasm-GC, run `@model.run_deferred_tasks()` before disposing;
/// on JavaScript, where they run on a zero-delay timer, dispose from a later
/// timer callback, not right after an edit.
pub fn Session::dispose(self : Session) -> Unit {
  self.doc.dispose()
}

///|
/// The configuration with a tab width that is not positive read as 8, as
/// `StringStream` reads 0: highlighting, modes and the layout then agree.
fn with_tab_fallback(config : @mode.ModeConfig) -> @mode.ModeConfig {
  if config.tab_size > 0 {
    config
  } else {
    { ..config, tab_size: 8, }
  }
}
