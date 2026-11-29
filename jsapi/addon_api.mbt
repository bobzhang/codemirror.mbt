// The surface native addons use to expose themselves to JavaScript with the
// same API as CodeMirror 5's addon/ scripts.

///|
/// The MoonBit object behind a JS wrapper (editor, doc, marker, line).
fn unwrap(v : JsVal) -> JsVal {
  let mb = v.get("__mb")
  if mb.is_nullish() {
    v
  } else {
    mb
  }
}

///|
pub fn editor_to_js(cm : @core.Editor) -> JsVal {
  ed_to(cm)
}

///|
pub fn editor_of_js(v : JsVal) -> @core.Editor {
  ed_of(unwrap(v))
}

///|
/// Whether a JS value is a CodeMirror editor (created by this port).
pub fn is_js_editor(v : JsVal) -> Bool {
  !v.is_nullish() && !v.get("__mb").is_nullish()
}

///|
pub fn pos_to_js(p : @core.Pos) -> JsVal {
  pos_to(p)
}

///|
pub fn pos_of_js(v : JsVal) -> @core.Pos {
  pos_of(v)
}

///|
pub fn range_to_js(r : @core.Range) -> JsVal {
  range_to(r)
}

///|
pub fn coords_to_js(c : @core.Coords) -> JsVal {
  coords_to(c)
}

///|
pub fn line_to_js(l : @core.Line) -> JsVal {
  line_to(l)
}

///|
pub fn line_of_js(v : JsVal) -> @core.Line {
  line_of(unwrap(v))
}

///|
pub fn doc_to_js(d : @core.Doc) -> JsVal {
  doc_to(d)
}

///|
pub fn doc_of_js(v : JsVal) -> @core.Doc {
  doc_of(unwrap(v))
}

///|
pub fn marker_to_js(m : @core.TextMarker) -> JsVal {
  marker_to(m)
}

///|
pub fn marker_of_js(v : JsVal) -> @core.TextMarker {
  marker_of(unwrap(v))
}

///|
pub fn widget_to_js(w : @core.LineWidget) -> JsVal {
  widget_to(w)
}

///|
pub fn mark_options_of_js(o : JsVal) -> @core.MarkOptions {
  mark_options_of(o)
}

///|
pub fn token_to_js(t : @core.Token) -> JsVal {
  token_to(t)
}

///|
pub fn ev_arg_to_js(a : @core.EvArg) -> JsVal {
  ev_arg_to(a)
}

///|
pub fn json_value_to_js(j : Json) -> JsVal {
  js_of_json(j)
}

///|
/// A JSON copy of a JS value (functions, regexps and cycles dropped).
pub fn js_to_json(v : JsVal) -> Json {
  json_of(v)
}

///|
extern "js" fn rich_json_string(v : JsVal, ref_ : JsVal) -> String =
  #|(v, ref) => {
  #|  const seen = new WeakSet()
  #|  const conv = x => {
  #|    if (x === undefined || x === null) return null
  #|    if (typeof x == "string" || typeof x == "boolean") return x
  #|    if (typeof x == "number") return isFinite(x) ? x : null
  #|    if (typeof x != "object") return {$jsref: ref(x)}
  #|    if (Array.isArray(x)) return x.map(conv)
  #|    const p = Object.getPrototypeOf(x)
  #|    if ((p != Object.prototype && p != null) || seen.has(x)) return {$jsref: ref(x)}
  #|    seen.add(x)
  #|    const o = {}
  #|    for (const k in x) o[k] = conv(x[k])
  #|    return o
  #|  }
  #|  return JSON.stringify(conv(v))
  #|}

///|
/// A JSON copy of a JS value in which functions, regexps, DOM nodes and
/// other non-plain objects are kept as `{"$jsref": n}` references (read them
/// back with `@mode.foreign_value`).
pub fn rich_json_of(v : JsVal) -> Json {
  @json.parse(rich_json_string(v, j("ref"))) catch {
    _ => Json::null()
  }
}

///|
/// The JS value an option was last set to (for options that hold functions
/// or objects), or undefined for editors not created from JavaScript.
pub fn js_option(cm : @core.Editor, name : String) -> JsVal {
  let w = ed_to(cm)
  if w.is_nullish() {
    JsVal::undefined()
  } else {
    w.get("options").get(name)
  }
}

///|
/// The `CodeMirror` object (once installed).
pub fn js_codemirror() -> JsVal {
  j("CodeMirror")
}

///|
/// An internal helper of the JavaScript facade (`J.name`).
pub fn js_internal(name : String) -> JsVal {
  j(name)
}

///|
let installers : Array[(JsVal) -> Unit] = []

///|
let installed : Ref[Bool] = { val: false, }

///|
/// Run `f` with the `CodeMirror` object once the JavaScript API is installed
/// (right away if it already is). Addons use this to add their JS API.
pub fn register_installer(f : (JsVal) -> Unit) -> Unit {
  if installed.val {
    f(j("CodeMirror"))
  } else {
    installers.push(f)
  }
}

///|
fn run_installers(cm : JsVal) -> Unit {
  installed.val = true
  for f in installers {
    f(cm)
  }
  installers.clear()
}

///|
/// A JS function that passes `this` and its arguments to `f`.
pub extern "js" fn js_method(f : (JsVal, JsVal) -> JsVal) -> JsVal =
  #|(f) => function(...args) { return f(this, args) }

///|
/// A JS function that passes its arguments (as an array) to `f`.
pub extern "js" fn js_function(f : (JsVal) -> JsVal) -> JsVal =
  #|(f) => function(...args) { return f(args) }

///|
/// `CodeMirror.defineExtension(name, ...)`: the method gets the editor
/// wrapper and its arguments.
pub fn define_extension(name : String, f : (JsVal, JsVal) -> JsVal) -> Unit {
  register_installer(cm => {
    cm.get("defineExtension").call2(js_str(name), js_method(f)) |> ignore
  })
}

///|
/// `CodeMirror.defineDocExtension(name, ...)`.
pub fn define_doc_extension(name : String, f : (JsVal, JsVal) -> JsVal) -> Unit {
  register_installer(cm => {
    cm.get("defineDocExtension").call2(js_str(name), js_method(f)) |> ignore
  })
}

///|
/// Register a helper in both the native and the JS registries
/// (`CodeMirror.registerHelper`).
pub fn register_js_helper(ty : String, name : String, value : JsVal) -> Unit {
  register_installer(cm => {
    cm.get("registerHelper").call3(js_str(ty), js_str(name), value) |> ignore
  })
}

///|
pub fn js_string(s : String) -> JsVal {
  js_str(s)
}

///|
pub fn js_number(i : Int32) -> JsVal {
  js_int(i)
}

///|
pub fn js_boolean(b : Bool) -> JsVal {
  js_bool(b)
}

///|
pub fn js_array_of(items : Array[JsVal]) -> JsVal {
  js_array(items)
}

///|
/// `CodeMirror.Pass`.
pub fn js_pass() -> JsVal {
  j("Pass")
}

///|
extern "js" fn rich_json_to_js_string(s : String, deref : JsVal) -> JsVal =
  #|(s, deref) => JSON.parse(s, (k, v) => v && typeof v == "object" && !Array.isArray(v) && typeof v.$jsref == "number" && Object.keys(v).length == 1 ? deref(v.$jsref) : v)

///|
/// The JS value of a rich JSON value (see `rich_json_of`): `$jsref`s are
/// resolved to the values they stand for.
pub fn rich_json_to_js(value : Json) -> JsVal {
  rich_json_to_js_string(value.stringify(), j("deref"))
}

///|
/// A MoonBit mode for a JS mode object (native modes are unwrapped).
pub fn mode_of_js_value(js_mode : JsVal) -> @mode.Mode {
  mode_of_js(js_mode)
}

///|
/// The JS mode object for a MoonBit mode.
pub fn mode_to_js_value(m : @mode.Mode) -> JsVal {
  mode_to_js(m)
}

///|
// Foreign modes receive the original spec and the live editor options.
fn mode_option_from_js(options : JsVal, name : String) -> @mode.Mode? {
  if options.is_nullish() {
    return None
  }
  let spec = options.get(name)
  if spec.truthy() {
    Some(mode_of_js(j("CodeMirror").get("getMode").call2(options, spec)))
  } else {
    None
  }
}

///|
/// A mode configuration from JS editor options (`indentUnit`, `tabSize`).
pub fn mode_config_of_js(options : JsVal) -> @mode.ModeConfig {
  let int = (k : String, d : Int32) => {
    let v = if options.is_nullish() {
      JsVal::undefined()
    } else {
      options.get(k)
    }
    if v.is_number() {
      v.as_int()
    } else {
      d
    }
  }
  // Only project the simple extra options consumed by built-in mode factories.
  // Host options can contain cycles, DOM nodes and live functions.
  let extra : Map[String, Json] = {}
  if !options.is_nullish() {
    for key in ["highlightNonStandardPropertyKeywords", "isASP"] {
      let value = options.get(key)
      if value.is_bool() {
        extra[key] = Json::boolean(value.truthy())
      }
    }
  }
  @mode.ModeConfig::new(
    extra~,
    resolve_option=name => mode_option_from_js(options, name),
    indent_unit=int("indentUnit", 2),
    tab_size=int("tabSize", 4),
  )
}
