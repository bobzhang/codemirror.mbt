// JS facade for the merge view: `CodeMirror.MergeView`.

///|
extern "js" fn define_getter(o : JsVal, name : String, f : () -> JsVal) -> Unit =
  #|(o, name, f) => Object.defineProperty(o, name, {get: f, enumerable: true, configurable: true})

///|
extern "js" fn node_js(n : Node) -> JsVal = "(n) => n"

///|
fn node_or_null(n : Node?) -> JsVal {
  match n {
    Some(n) => node_js(n)
    None => JsVal::null()
  }
}

///|
fn chunks_js(dv : DiffView) -> JsVal {
  @jsapi.js_array_of(dv.chunks.map(chunk_to_js))
}

///|
fn diff_view_to_js(dv : DiffView) -> JsVal {
  if !dv.js.is_nullish() {
    return dv.js
  }
  let o = JsVal::object()
  dv.js = o
  o.set("type", JsVal::from_string(dv.type_))
  define_getter(o, "mv", () => dv.mv.js)
  define_getter(o, "edit", () => dv.mv.edit_js)
  define_getter(o, "orig", () => dv.orig_js)
  define_getter(o, "lockButton", () => node_or_null(dv.lock_button))
  define_getter(o, "gap", () => node_or_null(dv.gap))
  define_getter(o, "copyButtons", () => node_or_null(dv.copy_buttons))
  define_getter(o, "svg", () => node_or_null(dv.svg))
  define_getter(o, "chunks", () => chunks_js(dv))
  define_getter(o, "diff", () => diff_to_js(dv.diff))
  define_getter(o, "showDifferences", () => {
    JsVal::from_bool(dv.show_differences)
  })
  define_getter(o, "lockScroll", () => JsVal::from_bool(dv.lock_scroll))
  o.set(
    "setShowDifferences",
    @jsapi.js_function(args => {
      dv.set_show_differences(args.index(0).truthy())
      JsVal::undefined()
    }),
  )
  o.set(
    "forceUpdate",
    @jsapi.js_function(args => {
      let m = args.index(0)
      (dv.force_update)(if m.is_string() { m.as_string() } else { "" })
      JsVal::undefined()
    }),
  )
  o
}

///|
fn merge_view_to_js(mv : MergeView) -> JsVal {
  let o = JsVal::object()
  o.set("options", mv.options)
  o.set("edit", mv.edit_js)
  o.set("wrap", node_or_null(mv.wrap))
  define_getter(o, "left", () => {
    match mv.left {
      Some(l) => diff_view_to_js(l)
      None => JsVal::undefined()
    }
  })
  define_getter(o, "right", () => {
    match mv.right {
      Some(r) => diff_view_to_js(r)
      None => JsVal::undefined()
    }
  })
  define_getter(o, "aligners", () => {
    @jsapi.js_array_of(mv.aligners.map(@jsapi.widget_to_js))
  })
  o.set("editor", @jsapi.js_function(_ => mv.edit_js))
  o.set(
    "rightOriginal",
    @jsapi.js_function(_ => {
      match mv.right {
        Some(r) => r.orig_js
        None => JsVal::undefined()
      }
    }),
  )
  o.set(
    "leftOriginal",
    @jsapi.js_function(_ => {
      match mv.left {
        Some(l) => l.orig_js
        None => JsVal::undefined()
      }
    }),
  )
  o.set(
    "setShowDifferences",
    @jsapi.js_function(args => {
      let v = args.index(0).truthy()
      match mv.right {
        Some(r) => r.set_show_differences(v)
        None => ()
      }
      match mv.left {
        Some(l) => l.set_show_differences(v)
        None => ()
      }
      JsVal::undefined()
    }),
  )
  o.set(
    "rightChunks",
    @jsapi.js_function(_ => {
      match mv.right {
        Some(r) => {
          ensure_diff(r)
          chunks_js(r)
        }
        None => JsVal::undefined()
      }
    }),
  )
  o.set(
    "leftChunks",
    @jsapi.js_function(_ => {
      match mv.left {
        Some(l) => {
          ensure_diff(l)
          chunks_js(l)
        }
        None => JsVal::undefined()
      }
    }),
  )
  o
}

///|
extern "js" fn make_constructor(f : (JsVal) -> JsVal) -> JsVal =
  #|(f) => function MergeView(node, options) { return f([node, options]) }

///|
fn init {
  @jsapi.register_installer(cm => {
    let ctor = make_constructor(args => {
      merge_view(Node::from_jsval(args.index(0)), args.index(1)).js
    })
    cm.set("MergeView", ctor)
  })
}
