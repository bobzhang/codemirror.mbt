///|
priv struct Editor {
  state : State
  hooks : Map[Int32, @js.JsVal]
}

///|
fn foreign_words(j : Json) -> Words? {
  @mode.foreign_value(j).map(v => { lookup: key => v.has(key), })
}

///|
fn foreign_rule(j : Json) -> UnitRule? {
  let re = match j {
    Object({ "$regexp": String(src), "flags"? : flags, .. }) =>
      @js.RegExp::new(
        src,
        flags=match flags {
          Some(String(f)) => f
          _ => ""
        },
      )
    _ =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_regexp() => @js.RegExp::from_jsval(v)
        _ => return None
      }
  }
  Some((line, i) => re.matches(@js.str_char_at(line, i)))
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: { ..self.state, }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    line_start: stream.line_start,
    column: () => stream.column(),
    indentation: () => stream.indentation(),
    lowercase: (a, b) => @js.to_lower(@js.str_slice(stream.string, a, b)),
    foreign_hook: if self.hooks.is_empty() {
      None
    } else {
      Some((c, key) => {
        guard self.hooks.get(key) is Some(f) else { return None }
        stream.pos = c.pos
        stream.start = c.start
        let result = @mode.call_foreign(f, stream, self, [])
        c.pos = stream.pos
        c.start = stream.start
        if result.is_bool() && !result.as_bool() {
          None
        } else if result.is_nullish() {
          Some(None)
        } else {
          Some(Some(result.as_string()))
        }
      })
    },
  }
  let style = self.state.read(cursor)
  stream.pos = cursor.pos
  stream.start = cursor.start
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  self.state.indent(after)
}

///|
pub fn sql_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let conf = make_conf(
    spec.options,
    config.indent_unit,
    foreign_words~,
    foreign_rule~,
  )
  let hooks : Map[Int32, @js.JsVal] = Map([])
  if spec.get("hooks") is Some(j) && @mode.foreign_value(j) is Some(obj) {
    for key in obj.keys() {
      let f = obj.get(key)
      if f.is_function() {
        let id = key_code(key)
        hooks[id] = f
      }
    }
  }
  let line_comment = if conf.support.has("commentSlashSlash") {
    "//"
  } else if conf.support.has("commentHash") {
    "#"
  } else {
    "--"
  }
  @mode.Mode::new(
    "sql",
    _ => {
      let editor : Editor = {
        state: { conf, tokenize: Base, context: None, },
        hooks,
      }
      editor
    },
    has_indent=true,
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment~,
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "config": Json::object(spec.options),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sql", sql_mode)
  for entry in sql_mimes {
    let (mime, text) = entry
    let spec = @json.parse(text) catch { _ => Json::null() }
    @mode.define_mime(mime, @mode.ModeSpec::from_json(spec))
  }
}

///|
fn init {
  register()
}
