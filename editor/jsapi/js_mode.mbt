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
  #|  if (js.string !== string) { js.string = string; js.lastColumnPos = js.lastColumnValue = 0 }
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
  let js = js_stream_for(stream)
  let r = call_token(self.js_mode, js, self.state)
  sync_stream_out(js, stream)
  opt_str_of(r)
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
/// A mode object's `blankLine` decides on its own, as upstream's
/// `callBlankLine` does when the mode has one.
impl @mode.ModeState for JsModeState with fn blank_line_in(self, stream) {
  // A MoonBit mode's facade, with its own `blankLine`: the MoonBit state
  // decides, with the stream (its handler may not handle the line).
  if own_method(self.js_mode, "blankLine", "__mbblank") &&
    mbstate_of(self.state) is Some(state) {
    return state.blank_line_in(stream)
  }
  if has_method(self.js_mode, "blankLine") {
    Handled(@mode.ModeState::blank_line(self))
  } else {
    Unhandled
  }
}

///|
/// A MoonBit mode handed back from JavaScript (its facade, as
/// `mode_to_js` made it) keeps its richer answer, unless JavaScript has
/// replaced the facade's `indent`.
impl @mode.ModeState for JsModeState with fn indent_decision(
  self,
  text_after,
  line,
  tab_size,
) {
  guard own_method(self.js_mode, "indent", "__mbindent") &&
    mbstate_of(self.state) is Some(state) else {
    return None
  }
  state.indent_decision(text_after, line, tab_size)
}

///|
/// Whether `js_mode` is a MoonBit mode's facade whose method `name` is
/// still the facade's own (kept under `marker`).
fn own_method(js_mode : JsVal, name : String, marker : String) -> Bool {
  let own = js_mode.get(marker)
  !own.is_nullish() && same_value(own, js_mode.get(name))
}

///|
extern "js" fn same_value(a : JsVal, b : JsVal) -> Bool = "(a, b) => a === b"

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
  // A MoonBit mode's facade: smart indentation still needs exact states.
  // (`__mbmode` is replaced by each fresh wrapping; `__mbnative` is not.)
  let exact_indent = own_method(js_mode, "indent", "__mbindent") &&
    ({
      let original : @mode.Mode = js_mode.get("__mbnative").unsafe_cast()
      original.exact_indent
    })
  let m = @mode.Mode::new(
    js_prop_str(js_mode, "name").unwrap_or(""),
    base => {
      let st = if has_start {
        call_method(
          js_mode,
          "startState",
          js_array([if base == 0 { JsVal::undefined() } else { js_int(base) }]),
        )
      } else {
        js_bool(true)
      }
      new_js_state(js_mode, st)
    },
    has_state=has_start,
    has_inner_mode=has_method(js_mode, "innerMode"),
    has_indent=has_method(js_mode, "indent"),
    exact_indent~,
    electric_chars?=js_prop_str(js_mode, "electricChars"),
    electric_input?=if ei.is_regexp() {
      Some(@mode.ElectricInput::from_regexp(@js.RegExp::from_jsval(ei)))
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
        Some(v) => v.to_jsval()
        None => js_of_json(st.get(k))
      }
    },
    (k, v) => {
      if !st.set_foreign(k, @mode.Foreign::from_jsval(v)) {
        st.set(k, json_of(v))
      }
    },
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
  facade.set_hidden("__mbnative", holder)
  if m.has_state {
    facade.set(
      "startState",
      JsVal::wrap(fn(base : JsVal) -> JsVal {
        state_to_js(
          (m.start_state)(if base.is_number() { base.as_int() } else { 0 }),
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
    JsVal::wrap(fn(js : JsVal, st : JsVal) -> JsVal {
      let state = match mbstate_of(st) {
        Some(s) => s
        None => (m.start_state)(0)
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
  let blank_line = JsVal::wrap(fn(st : JsVal) -> JsVal {
    match mbstate_of(st) {
      Some(s) => js_opt_str(s.blank_line())
      None => JsVal::null()
    }
  })
  facade.set("blankLine", blank_line)
  facade.set_hidden("__mbblank", blank_line)
  if m.has_indent {
    let indent = JsVal::wrap(fn(
      st : JsVal,
      text_after : JsVal,
      line : JsVal,
    ) -> JsVal {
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
    })
    facade.set("indent", indent)
    facade.set_hidden("__mbindent", indent)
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
    Some(re) => facade.set("electricInput", re.to_regexp().to_jsval())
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
      JsVal::wrap(fn(js : JsVal, st : JsVal) -> JsVal {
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
    js.set_hidden("__mbstream", JsVal::wrap(s))
    s
  }
  stream.pos = js_get_int(js, "pos")
  // An overlay can rewind pos to start before calling its child mode.
  stream.start = js_get_int(js, "start").max(0)
  stream.line_start = js_get_int(js, "lineStart")
  stream
}
