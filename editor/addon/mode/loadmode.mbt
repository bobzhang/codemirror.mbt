// Loading modes on demand (port of addon/mode/loadmode.js). Native modes
// count as loaded; others are fetched as scripts from `CodeMirror.modeURL`.

///|
priv struct Loader {
  loading : Map[String, Array[() -> Unit]]
}

///|
let loader : Loader = { loading: Map([]), }

///|
fn js_modes() -> JsVal {
  @jsapi.js_codemirror().get("modes")
}

///|
extern "js" fn has_own(o : JsVal, k : String) -> Bool = "(o, k) => Object.prototype.hasOwnProperty.call(o, k)"

///|
fn mode_loaded(name : String) -> Bool {
  has_own(js_modes(), name) || @cm_mode.has_mode(name)
}

///|
fn ensure_deps(name : String, cont : () -> Unit, options : JsVal) -> Unit {
  let mode_obj = js_modes().get(name)
  let deps = if mode_obj.truthy() {
    mode_obj.get("dependencies")
  } else {
    JsVal::undefined()
  }
  if !deps.truthy() {
    return cont()
  }
  let missing = []
  for i in 0..<deps.length() {
    let d = deps.index(i).as_string()
    if !mode_loaded(d) {
      missing.push(d)
    }
  }
  if missing.length() == 0 {
    return cont()
  }
  let mut count_down = missing.length()
  let split = () => {
    count_down -= 1
    if count_down == 0 {
      cont()
    }
  }
  for m in missing {
    require_mode(m, split, options~)
  }
}

///|
extern "js" fn insert_script(file : String, onload : () -> Unit) -> Unit =
  #|(file, onload) => {
  #|  var script = document.createElement("script");
  #|  script.src = file;
  #|  var others = document.getElementsByTagName("script")[0];
  #|  script.addEventListener("load", onload);
  #|  others.parentNode.insertBefore(script, others);
  #|}

///|
extern "js" fn reset_mode_js(cm : JsVal) -> Unit = "(cm) => cm.setOption('mode', cm.getOption('mode'))"

///|
let n_re : RegExp = RegExp::new("%N", flags="g")

///|
/// Make sure mode `name` is available, then call `cont`. `options` may give
/// `path(mode)` (the script URL) or `loadMode(file, callback)`.
pub fn require_mode(
  name : String,
  cont : () -> Unit,
  options~ : JsVal = JsVal::undefined(),
) -> Unit {
  if mode_loaded(name) {
    return ensure_deps(name, cont, options)
  }
  match loader.loading.get(name) {
    Some(list) => return list.push(cont)
    None => ()
  }
  let file = if options.truthy() && options.get("path").truthy() {
    options.get("path").call1(JsVal::from_string(name)).as_string()
  } else {
    n_re.replace(@jsapi.js_codemirror().get("modeURL").as_string(), name)
  }
  if options.truthy() && options.get("loadMode").truthy() {
    ignore(
      options
      .get("loadMode")
      .call2(
        JsVal::from_string(file),
        @jsapi.js_function(_ => {
          ensure_deps(name, cont, options)
          JsVal::undefined()
        }),
      ),
    )
  } else {
    let list = [cont]
    loader.loading[name] = list
    insert_script(file, () => {
      ensure_deps(
        name,
        () => {
          for f in list {
            f()
          }
        },
        options,
      )
    })
  }
}

///|
/// Load mode `name` if needed, then re-set the editor's mode.
pub fn auto_load_mode(
  cm : @core.Editor,
  name : String,
  options~ : JsVal = JsVal::undefined(),
) -> Unit {
  if !mode_loaded(name) {
    require_mode(
      name,
      () => cm.set_option("mode", cm.get_option("mode")),
      options~,
    )
  }
}

///|
fn init {
  @jsapi.register_installer(cm => {
    if !cm.get("modeURL").truthy() {
      cm.set("modeURL", JsVal::from_string("../mode/%N/%N.js"))
    }
    cm.set(
      "requireMode",
      @jsapi.js_function(args => {
        let mode = args.index(0)
        let name = if mode.is_string() {
          mode.as_string()
        } else {
          mode.get("name").as_string()
        }
        let cont = args.index(1)
        require_mode(name, () => ignore(cont.call0()), options=args.index(2))
        JsVal::undefined()
      }),
    )
    cm.set(
      "autoLoadMode",
      @jsapi.js_function(args => {
        let instance = args.index(0)
        let name = args.index(1).as_string()
        if !mode_loaded(name) {
          require_mode(
            name,
            () => reset_mode_js(instance),
            options=args.index(2),
          )
        }
        JsVal::undefined()
      }),
    )
  })
}
