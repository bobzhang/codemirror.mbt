///|
/// SQL editor state with the host’s character rules, dictionaries and raw token hooks.
struct EditorState {
  parser : State
}

///|
pub fn EditorState::indent(self : EditorState, after : String) -> Int32? {
  self.parser.indent(after)
}

///|
/// CodeMirror editor copies share pending alignment decisions in the context chain.
pub fn EditorState::copy_for_editor(self : EditorState) -> EditorState {
  { parser: { ..self.parser, }, }
}

///|
/// Prepare the raw editor scanner with the host's dictionary and RegExp resolvers.
#alias(new, pending_deprecated="Use `EditorState(...)` instead")
pub fn EditorState::EditorState(
  options : Map[String, Json],
  indent_unit~ : Int32,
  foreign_words~ : (Json) -> ((String) -> Bool)?,
  foreign_rule~ : (Json) -> ((String, Int32) -> Bool)?,
) -> EditorState {
  let conf = make_conf(
    options,
    indent_unit,
    foreign_words=j => foreign_words(j).map(lookup => { lookup, }),
    foreign_rule~,
  )
  { parser: { conf, tokenize: Base, context: None, }, }
}

///|
/// The line comment delimiter chosen by this dialect.
pub fn EditorState::line_comment(self : EditorState) -> String {
  if self.parser.conf.support.has("commentSlashSlash") {
    "//"
  } else if self.parser.conf.support.has("commentHash") {
    "#"
  } else {
    "--"
  }
}

///|
/// MIME names and serialized options of all built-in dialects.
pub fn dialect_specs() -> Iter[(String, String)] {
  sql_mimes.iter()
}

///|
/// State returned by a host token hook. A missing style resumes the built-in
/// rules with the changed cursor. Some(None) consumes an unstyled token.
pub(all) struct HookResult {
  line : String
  start : Int32
  pos : Int32
  style : String??
}

///|
/// Read one raw token. A hook may replace the visible line and move its start.
/// The result includes its updated token start and cursor.
pub fn EditorState::read_raw(
  self : EditorState,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  column~ : () -> Int32,
  indentation~ : () -> Int32,
  lowercase~ : (String, Int32, Int32) -> String,
  hook? : (Int32, Int32, Int32) -> HookResult?,
) -> (Int32, Int32, String?) {
  let cursor : Cursor = {
    line,
    start,
    pos,
    line_start,
    column,
    indentation,
    lowercase: (text, from, to) => Some(lowercase(text, from, to)),
    foreign_hook: hook.map(call => {
      (c, key) => {
        guard call(key, c.start, c.pos) is Some(update) else { return None }
        c.reset(update.line, update.start, update.pos)
        update.style
      }
    }),
  }
  let style = self.parser.read(cursor)
  (cursor.start, cursor.pos, style)
}
