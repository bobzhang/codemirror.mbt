// Bridging modes between JavaScript and MoonBit.

///|
/// The state of a mode defined in JavaScript.
priv struct JsModeState {
  js_mode : JsVal
  state : JsVal
}

///|
extern "js" fn sync_stream_in(
  js : JsVal,
  string : String,
  pos : Int32,
  start : Int32,
  line_start : Int32,
  tab : Int32,
) -> Unit =
  #|(js, string, pos, start, lineStart, tab) => {
  #|  if (js.string !== string || js.tabSize !== tab) js.lastColumnPos = js.lastColumnValue = 0
  #|  js.string = string
  #|  js.pos = pos; js.start = start; js.lineStart = lineStart; js.tabSize = tab
  #|}

///|
extern "js" fn js_get_int(o : JsVal, k : String) -> Int32 = "(o, k) => o[k] | 0"

///|
fn js_stream_for(stream : @mode.StringStream) -> JsVal {
  let holder = JsVal::wrap(stream)
  let cached = holder.get("__jsstream")
  let js = if cached.is_nullish() {
    let oracle = make_oracle(
      n => {
        match stream.look_ahead(n) {
          Some(s) => js_str(s)
          None => JsVal::undefined()
        }
      },
      _ => {
        match stream.base_token() {
          Some((ty, size)) => {
            let o = JsVal::object()
            o.set("type", js_opt_str(ty))
            o.set("size", js_int(size))
            o
          }
          None => JsVal::null()
        }
      },
    )
    let js = j("StringStream").call3(
      js_str(stream.string),
      js_int(stream.tab_size),
      oracle,
    )
    holder.set_hidden("__jsstream", js)
    js.set_hidden("__mbstream", holder)
    js
  } else {
    cached
  }
  sync_stream_in(
    js,
    stream.string,
    stream.pos,
    stream.start,
    stream.line_start,
    stream.tab_size,
  )
  js
}

///|
/// A nested JS wrapper can call a MoonBit child on a different facade for
/// the same underlying stream. A forwarded hook must see that active facade.
extern "js" fn stream_method(call : (JsVal, JsVal) -> JsVal) -> JsVal =
  #|call => (js, state) => {
  #|  const holder = js.__mbstream
  #|  if (!holder || holder.__cmSourceStream === js) return call(js, state)
  #|  const previous = holder.__cmSourceStream
  #|  holder.__cmSourceStream = js
  #|  try { return call(js, state) }
  #|  finally {
  #|    if (previous === undefined) delete holder.__cmSourceStream
  #|    else holder.__cmSourceStream = previous
  #|  }
  #|}

///|
/// A JS hook sees the caller's actual StringStream with the current child
/// window. Nested modes may temporarily shorten that window or rewind it.
/// Restore the caller's fields even if a foreign hook throws.
extern "js" fn with_stream_window(
  holder : JsVal,
  stream : JsVal,
  text : String,
  child_pos : Int32,
  child_start : Int32,
  origin : Int32,
  tab : Int32,
  call : () -> JsVal,
) -> JsVal =
  #|(holder, s, text, childPos, childStart, origin, tab, call) => {
  #|  const {string, pos, start, lineStart, tabSize, lastColumnPos, lastColumnValue} = s
  #|  const same = text === string && origin === lineStart && tab === tabSize
  #|  let memo = holder.__cmChildColumns
  #|  if (!same) {
  #|    const reuse = memo && memo.source === s && memo.origin === origin && memo.tab === tab &&
  #|      memo.pos <= childStart && memo.text === text
  #|    s.lastColumnPos = reuse ? memo.pos : 0
  #|    s.lastColumnValue = reuse ? memo.value : 0
  #|  }
  #|  Object.assign(s, {string: text, pos: childPos, start: childStart, lineStart: origin, tabSize: tab})
  #|  let keep = false
  #|  try {
  #|    const value = call()
  #|    if (s.string === text && s.lineStart === origin && s.tabSize === tab) {
  #|      if (same) keep = true
  #|      else {
  #|        if (!memo) memo = holder.__cmChildColumns
  #|        if (!memo) Object.defineProperty(holder, "__cmChildColumns", {value: memo = {}})
  #|        Object.assign(memo, {source: s, text, origin, tab, pos: s.lastColumnPos, value: s.lastColumnValue})
  #|      }
  #|    }
  #|    return value
  #|  } finally {
  #|    if (!keep) {
  #|      s.lastColumnPos = lastColumnPos
  #|      s.lastColumnValue = lastColumnValue
  #|    }
  #|    Object.assign(s, {string, pos, start, lineStart, tabSize})
  #|  }
  #|}

///|
extern "js" fn with_stream_restore(
  call : () -> JsVal,
  restore : () -> Unit,
) -> JsVal = "(call, restore) => { try { return call() } finally { restore() } }"

///|
fn on_active_stream(
  stream : @mode.StringStream,
  call : (JsVal) -> JsVal,
) -> JsVal {
  fn invoke(js) {
    // A foreign mode can reenter MoonBit on a temporary slice of this stream.
    // The caller will inspect its own token after the foreign call returns.
    let text = stream.string
    let origin = stream.line_start
    let start = stream.start
    let pos = stream.pos
    let column_pos = stream.last_column_pos
    let column_value = stream.last_column_value
    let result = with_stream_restore(() => call(js), () => {
      stream.start = start
      stream.pos = pos
      if stream.string != text || stream.line_start != origin {
        stream.string = text
        stream.line_start = origin
        stream.last_column_pos = column_pos
        stream.last_column_value = column_value
      }
    })
    sync_stream_out(js, stream)
    result
  }
  let holder = JsVal::wrap(stream)
  let source = holder.get("__cmSourceStream")
  if source.is_nullish() {
    return invoke(js_stream_for(stream))
  }
  with_stream_window(
    holder,
    source,
    stream.string,
    stream.pos,
    stream.start,
    stream.line_start,
    stream.tab_size,
    () => invoke(source),
  )
}

///|
extern "js" fn make_oracle(
  look_ahead : (Int32) -> JsVal,
  base_token : (Int32) -> JsVal,
) -> JsVal = "(la, bt) => ({lookAhead: la, baseToken: bt})"

///|
fn sync_stream_out(js : JsVal, stream : @mode.StringStream) -> Unit {
  stream.pos = js_get_int(js, "pos")
  stream.start = js_get_int(js, "start")
}

///|
extern "js" fn call_token(mode : JsVal, stream : JsVal, state : JsVal) -> JsVal = "(m, s, st) => { const r = m.token(s, st); return r == null ? null : String(r) }"

///|
extern "js" fn call_method(mode : JsVal, name : String, args : JsVal) -> JsVal = "(m, n, a) => m[n] ? m[n].apply(m, a) : undefined"

///|
extern "js" fn has_method(mode : JsVal, name : String) -> Bool = "(m, n) => typeof m[n] == 'function'"

///|
impl @mode.ModeState for JsModeState with fn copy(self) {
  let copy = j("CodeMirror").get("copyState").call2(self.js_mode, self.state)
  new_js_state(self.js_mode, copy)
}

///|
impl @mode.ModeState for JsModeState with fn token(self, stream) {
  opt_str_of(
    on_active_stream(stream, js => call_token(self.js_mode, js, self.state)),
  )
}

///|
impl @mode.ModeState for JsModeState with fn blank_line(self) {
  if !has_method(self.js_mode, "blankLine") {
    return None
  }
  let r = call_method(self.js_mode, "blankLine", js_array([self.state]))
  if r.is_string() {
    Some(r.as_string())
  } else {
    None
  }
}

///|
impl @mode.ModeState for JsModeState with fn indent(self, text_after, line) {
  if !has_method(self.js_mode, "indent") {
    return None
  }
  let r = call_method(
    self.js_mode,
    "indent",
    js_array([self.state, js_str(text_after), js_str(line)]),
  )
  if r.is_number() {
    Some(r.as_int())
  } else {
    None
  }
}

///|
impl @mode.ModeState for JsModeState with fn inner_mode(self) {
  if !has_method(self.js_mode, "innerMode") {
    return None
  }
  let info = call_method(self.js_mode, "innerMode", js_array([self.state]))
  if info.is_nullish() {
    return None
  }
  let m = info.get("mode")
  let st = info.get("state")
  Some((mode_of_js(m), state_of_js(m, st)))
}

///|
impl @mode.ModeState for JsModeState with fn get(self, key) {
  if self.state.is_nullish() || self.state.is_bool() {
    Json::null()
  } else {
    json_of(self.state.get(key))
  }
}

///|
// Trait objects may be re-boxed, so key on the underlying value.
extern "js" fn js_state_register(mb : JsVal, js : JsVal) -> Unit = "(mb, js) => { const k = mb && mb.self && mb.method_table ? mb.self : mb; (globalThis.__cmJsStates || (globalThis.__cmJsStates = new WeakMap)).set(k, js) }"

///|
extern "js" fn js_state_lookup(mb : JsVal) -> JsVal = "(mb) => { const m = globalThis.__cmJsStates, k = mb && mb.self && mb.method_table ? mb.self : mb; return m && m.has(k) ? m.get(k) : undefined }"

///|
extern "js" fn is_undefined_raw(v : JsVal) -> Bool = "(v) => v === undefined"

///|
fn JsVal::is_undefined_val(self : JsVal) -> Bool {
  is_undefined_raw(self)
}

///|
fn new_js_state(js_mode : JsVal, state : JsVal) -> &@mode.ModeState {
  let st : JsModeState = { js_mode, state, }
  js_state_register(JsVal::wrap(st), state)
  st
}

///|
/// Convert a JS mode state back to a MoonBit state.
fn state_of_js(js_mode : JsVal, st : JsVal) -> &@mode.ModeState {
  if !st.is_nullish() && !st.is_bool() && !st.get("__mbstate").is_nullish() {
    return st.get("__mbstate").unsafe_cast()
  }
  new_js_state(js_mode, st)
}

///|
fn js_prop_str(o : JsVal, k : String) -> String? {
  let v = o.get(k)
  if v.is_string() {
    Some(v.as_string())
  } else {
    None
  }
}

///|
let mode_prop_skip : Array[String] = [
  "name", "token", "startState", "copyState", "indent", "innerMode", "blankLine",
  "electricChars", "electricInput", "lineComment", "blockCommentStart", "blockCommentEnd",
  "blockCommentLead", "blockCommentContinue", "flattenSpans", "helperType", "__mbmode",
]

///|
/// Wrap a JavaScript mode object as a MoonBit mode (cached on the object).
fn mode_of_js(js_mode : JsVal, fresh~ : Bool = false) -> @mode.Mode {
  let cached = js_mode.get("__mbmode")
  if !fresh && !cached.is_nullish() {
    return cached.unsafe_cast()
  }
  let has_start = has_method(js_mode, "startState")
  let props : Map[String, Json] = Map([])
  for k in js_mode.keys() {
    if mode_prop_skip.contains(k) {
      continue
    }
    let v = js_mode.get(k)
    if v.is_string() || v.is_bool() || v.is_number() || v.is_array() {
      props[k] = json_of(v)
    }
  }
  let ei = js_mode.get("electricInput")
  let fs = js_mode.get("flattenSpans")
  fn start(base : JsVal) -> &@mode.ModeState {
    let st = if has_start {
      call_method(js_mode, "startState", js_array([base]))
    } else {
      js_bool(true)
    }
    new_js_state(js_mode, st)
  }
  let m = @mode.Mode::new(
    js_prop_str(js_mode, "name").unwrap_or(""),
    base => start(js_int(base)),
    has_state=has_start,
    has_inner_mode=has_method(js_mode, "innerMode"),
    has_indent=has_method(js_mode, "indent"),
    electric_chars?=js_prop_str(js_mode, "electricChars"),
    electric_input?=if ei.is_regexp() {
      Some(@js.RegExp::from_jsval(ei))
    } else {
      None
    },
    line_comment?=js_prop_str(js_mode, "lineComment"),
    block_comment_start?=js_prop_str(js_mode, "blockCommentStart"),
    block_comment_end?=js_prop_str(js_mode, "blockCommentEnd"),
    block_comment_lead?=js_prop_str(js_mode, "blockCommentLead"),
    block_comment_continue?=js_prop_str(js_mode, "blockCommentContinue"),
    flatten_spans?=if fs.is_bool() { Some(fs.as_bool()) } else { None },
    helper_type?=js_prop_str(js_mode, "helperType"),
    props~,
  )
  let default_start = () => start(JsVal::undefined())
  JsVal::wrap(m.start_state).set_hidden(
    "__cmStartWithoutBase",
    JsVal::wrap(default_start),
  )
  if has_method(js_mode, "expressionAllowed") {
    m.stream_funcs["expressionAllowed"] = (stream, state) => {
      Json::boolean(
        on_active_stream(stream, js => {
          call_method(
            js_mode,
            "expressionAllowed",
            js_array([js, state_to_js(state)]),
          )
        }).truthy(),
      )
    }
  }
  if has_method(js_mode, "skipExpression") {
    m.funcs["skipExpression"] = state => {
      ignore(
        call_method(js_mode, "skipExpression", js_array([state_to_js(state)])),
      )
      Json::null()
    }
  }
  JsVal::wrap(m).set_hidden("__js", js_mode)
  js_mode.set_hidden("__mbmode", JsVal::wrap(m))
  m
}

///|
extern "js" fn make_state_proxy(
  st : JsVal,
  getter : (String) -> JsVal,
  setter : (String, JsVal) -> Unit,
) -> JsVal =
  #|(st, getter, setter) => new Proxy(Object.defineProperty({}, "__mbstate", {value: st, enumerable: false}), {
  #|  get(t, k) { if (k === "__mbstate") return st; if (typeof k != "string") return undefined; return getter(k) },
  #|  set(t, k, v) { if (typeof k == "string") setter(k, v); return true },
  #|  has(t, k) { return k === "__mbstate" || getter(k) != null }
  #|})

///|
fn state_to_js(st : &@mode.ModeState) -> JsVal {
  // States of JS modes are passed back as-is.
  let raw = JsVal::wrap(st)
  let js = js_state_lookup(raw)
  if !js.is_undefined_val() {
    return js
  }
  make_state_proxy(
    raw,
    k => {
      match st.get_foreign(k) {
        Some(v) => v
        None => js_of_json(st.get(k))
      }
    },
    (k, v) => if !st.set_foreign(k, v) { st.set(k, json_of(v)) },
  )
}

///|
fn mbstate_of(v : JsVal) -> &@mode.ModeState? {
  if v.is_nullish() || v.is_bool() {
    return None
  }
  let s = v.get("__mbstate")
  if s.is_nullish() {
    None
  } else {
    Some(s.unsafe_cast())
  }
}

///|
extern "js" fn new_mb_stream_sync(js : JsVal) -> JsVal = "(js) => js"

///|
/// Expose a MoonBit mode to JavaScript (cached on the mode).
fn mode_to_js(m : @mode.Mode) -> JsVal {
  let holder = JsVal::wrap(m)
  let js_own = holder.get("__js")
  if !js_own.is_nullish() {
    return js_own
  }
  let facade = JsVal::object()
  facade.set("name", js_str(m.name))
  facade.set_hidden("__mbmode", holder)
  if m.has_state {
    facade.set(
      "startState",
      JsVal::wrap(fn(base : JsVal) -> JsVal {
        state_to_js(
          @mode.start_state(
            m,
            base?=if base.is_number() { Some(base.as_int()) } else { None },
          ),
        )
      }),
    )
    facade.set(
      "copyState",
      JsVal::wrap(fn(st : JsVal) -> JsVal {
        match mbstate_of(st) {
          Some(s) => state_to_js(s.copy())
          None => st
        }
      }),
    )
  }
  facade.set(
    "token",
    stream_method(fn(js : JsVal, st : JsVal) -> JsVal {
      let state = match mbstate_of(st) {
        Some(s) => s
        None => @mode.start_state(m)
      }
      let stream = mb_stream_of(js)
      // External modes can pass a cursor before their sliced buffer (JS Slim
      // does this with tabs). Consume one outer code unit without reading it.
      if stream.pos < 0 {
        js.set("pos", js_int(stream.pos + 1))
        return JsVal::null()
      }
      let r = state.token(stream)
      js.set("pos", js_int(stream.pos))
      js_opt_str(r)
    }),
  )
  facade.set(
    "blankLine",
    JsVal::wrap(fn(st : JsVal) -> JsVal {
      match mbstate_of(st) {
        Some(s) => js_opt_str(s.blank_line())
        None => JsVal::null()
      }
    }),
  )
  if m.has_indent {
    facade.set(
      "indent",
      JsVal::wrap(fn(st : JsVal, text_after : JsVal, line : JsVal) -> JsVal {
        match mbstate_of(st) {
          Some(s) =>
            match
              s.indent(
                opt_str_of(text_after).unwrap_or(""),
                opt_str_of(line).unwrap_or(""),
              ) {
              Some(i) => js_int(i)
              None => j("Pass")
            }
          None => j("Pass")
        }
      }),
    )
  }
  if m.has_inner_mode {
    facade.set(
      "innerMode",
      JsVal::wrap(fn(st : JsVal) -> JsVal {
        match mbstate_of(st) {
          Some(s) =>
            match s.inner_mode() {
              Some((im, ist)) => {
                let o = JsVal::object()
                o.set("mode", mode_to_js(im))
                o.set("state", state_to_js(ist))
                o
              }
              None => JsVal::null()
            }
          None => JsVal::null()
        }
      }),
    )
  }
  let set_opt = (k : String, v : String?) => {
    match v {
      Some(s) => facade.set(k, js_str(s))
      None => ()
    }
  }
  set_opt("electricChars", m.electric_chars)
  match m.electric_input {
    Some(re) => facade.set("electricInput", re.to_jsval())
    None => ()
  }
  set_opt("lineComment", m.line_comment)
  set_opt("blockCommentStart", m.block_comment_start)
  set_opt("blockCommentEnd", m.block_comment_end)
  set_opt("blockCommentLead", m.block_comment_lead)
  set_opt("blockCommentContinue", m.block_comment_continue)
  set_opt("helperType", m.helper_type)
  for k, v in m.props {
    facade.set(k, js_of_json(v))
  }
  for name, f in m.funcs {
    facade.set(
      name,
      JsVal::wrap(fn(st : JsVal) -> JsVal {
        match mbstate_of(st) {
          Some(s) => js_of_json(f(s))
          None => JsVal::null()
        }
      }),
    )
  }
  for name, f in m.stream_funcs {
    facade.set(
      name,
      stream_method(fn(js : JsVal, st : JsVal) -> JsVal {
        match mbstate_of(st) {
          Some(s) => {
            let stream = mb_stream_of(js)
            let r = js_of_json(f(stream, s))
            js.set("pos", js_int(stream.pos))
            r
          }
          None => JsVal::null()
        }
      }),
    )
  }
  holder.set_hidden("__js", facade)
  facade
}

///|
/// The ModeConfig for JS-side mode factories.
fn js_options_of_config(config : @mode.ModeConfig) -> JsVal {
  let o = JsVal::object()
  o.set("indentUnit", js_int(config.indent_unit))
  o.set("tabSize", js_int(config.tab_size))
  for k, v in config.extra {
    o.set(k, js_of_json(v))
  }
  o
}

///|
fn define_js_mode(name : String) -> Unit {
  @mode.define_mode(name, (config, spec) => {
    let js_mode = j("callFactory").call3(
      js_str(name),
      js_options_of_config(config),
      js_of_json(spec.to_json()),
    )
    // Factories may return shared objects with updated properties, so build
    // a fresh MoonBit mode each time.
    mode_of_js(js_mode, fresh=true)
  })
}

///|
/// Line oracle for a MoonBit stream wrapping a JS stream.
priv struct JsOracle {
  js : JsVal
}

///|
impl @mode.LineOracle for JsOracle with fn look_ahead(self, n) {
  if !has_method(self.js, "lookAhead") {
    return None
  }
  let args = JsVal::array()
  args.push(js_int(n))
  opt_str_of(self.js.method_call("lookAhead", args))
}

///|
impl @mode.LineOracle for JsOracle with fn base_token(self, pos) {
  if !has_method(self.js, "baseToken") {
    return None
  }
  let saved = self.js.get("pos")
  self.js.set("pos", js_int(pos))
  let r = call_method(self.js, "baseToken", JsVal::array())
  self.js.set("pos", saved)
  if r.is_nullish() {
    None
  } else {
    Some((opt_str_of(r.get("type")), js_get_int(r, "size")))
  }
}

///|
/// The MoonBit stream for a JS stream. It is the same object for every call
/// on the same JS stream (modes like Markdown detect new lines by stream
/// identity), with its position synced from the JS side.
fn mb_stream_of(js : JsVal) -> @mode.StringStream {
  let cached = js.get("__mbstream")
  let string = js.get("string").as_string()
  let prev : @mode.StringStream? = if cached.is_nullish() {
    None
  } else {
    Some(cached.unsafe_cast())
  }
  let stream = if prev is Some(p) {
    // Multiplexing modes may temporarily shorten the line.
    p.string = string
    p
  } else {
    let s = @mode.StringStream::new(
      string,
      tab_size=js_get_int(js, "tabSize"),
      oracle=JsOracle::{ js, },
    )
    let holder = JsVal::wrap(s)
    js.set_hidden("__mbstream", holder)
    holder.set_hidden("__cmSourceStream", js)
    s
  }
  stream.pos = js_get_int(js, "pos")
  // An overlay can rewind pos to start before calling its child mode.
  stream.start = js_get_int(js, "start").max(0)
  stream.line_start = js_get_int(js, "lineStart")
  stream
}
