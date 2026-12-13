///|
priv struct JsHooks(Map[Int32, @js.JsVal])

///|
fn JsHooks::from_spec(spec : @mode.ModeSpec) -> JsHooks {
  let hooks : Map[Int32, @js.JsVal] = Map([])
  if spec.get("hooks") is Some(j) && @mode.foreign_value(j) is Some(obj) {
    for key in obj.keys() {
      let f = obj.get(key)
      if f.is_function() {
        let id = @shared.hook_key(key)
        hooks[id] = f
      }
    }
  }
  JsHooks(hooks)
}

///|
fn JsHooks::is_empty(self : JsHooks) -> Bool {
  self.0.is_empty()
}

///|
fn JsHooks::call(
  self : JsHooks,
  key : Int32,
  start : Int32,
  pos : Int32,
  stream : @mode.StringStream,
  editor : Editor,
) -> @shared.HookResult? {
  guard self.0.get(key) is Some(f) else { return None }
  stream.pos = pos
  stream.start = start
  let result = @mode.call_foreign(f, stream, editor, [])
  let style = if result.is_bool() && !result.as_bool() {
    None
  } else if result.is_nullish() {
    Some(None)
  } else {
    Some(Some(result.as_string()))
  }
  Some({ line: stream.string, start: stream.start, pos: stream.pos, style, })
}

///|
fn foreign_words(j : Json) -> ((String) -> Bool)? {
  @mode.foreign_value(j).map(v => key => v.has(key))
}

///|
fn foreign_rule(j : Json) -> ((String, Int32) -> Bool)? {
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
