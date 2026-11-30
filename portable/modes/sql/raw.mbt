///|
/// CodeMirror editor copies share pending alignment decisions in the context chain.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Prepare the scanner using CodeMirror SQL options. Foreign dictionaries and
/// character rules may supply live host lookups.
pub fn State::from_options(
  options : Map[String, Json],
  indent_unit~ : Int32,
  foreign_words~ : (Json) -> ((String) -> Bool)? = _ => None,
  foreign_rule~ : (Json) -> ((String, Int32) -> Bool)? = _ => None,
) -> State {
  let conf = make_conf(
    options,
    indent_unit,
    foreign_words=j => foreign_words(j).map(lookup => { lookup, }),
    foreign_rule~,
  )
  { conf, tokenize: Base, context: None, }
}

///|
/// The line comment delimiter chosen by this dialect.
pub fn State::line_comment(self : State) -> String {
  if self.conf.support.has("commentSlashSlash") {
    "//"
  } else if self.conf.support.has("commentHash") {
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
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
  column~ : () -> Int32,
  indentation~ : () -> Int32,
  lowercase~ : (Int32, Int32) -> String,
  hook? : (Int32, Int32, Int32) -> HookResult?,
) -> (Int32, Int32, String?) {
  let cursor : Cursor = {
    line,
    start,
    pos,
    line_start,
    column,
    indentation,
    lowercase,
    foreign_hook: hook.map(call => {
      (c, key) => {
        guard call(key, c.start, c.pos) is Some(update) else { return None }
        c.reset(update.line, update.start, update.pos)
        update.style
      }
    }),
  }
  let style = self.read(cursor)
  (cursor.start, cursor.pos, style)
}
