// JavaScript API of code folding (`cm.foldCode`, `cm.isFolded`,
// `cm.foldOption`, `CodeMirror.fold.*`, `CodeMirror.newFoldFunction`).

///|
extern "js" fn set_hidden_finder(f : JsVal, finder : RangeFinder) -> Unit =
  #|(f, n) => Object.defineProperty(f, "__mbFinder", {value: n, configurable: true})

///|
extern "js" fn hidden_finder(f : JsVal) -> JsVal = "(f) => f.__mbFinder"

///|
fn range_to_js(r : FoldRange?, none~ : JsVal = JsVal::undefined()) -> JsVal {
  match r {
    Some(r) => {
      let o = JsVal::object()
      o.set("from", @jsapi.pos_to_js(r.from))
      o.set("to", @jsapi.pos_to_js(r.to))
      o
    }
    None => none
  }
}

///|
fn range_of_js(v : JsVal) -> FoldRange? {
  if v.truthy() {
    Some({
      from: @jsapi.pos_of_js(v.get("from")),
      to: @jsapi.pos_of_js(v.get("to")),
    })
  } else {
    None
  }
}

///|
/// The JS function for a range finder, `(cm, pos) => {from, to}`.
pub fn finder_to_js(f : RangeFinder, null_if_none~ : Bool = false) -> JsVal {
  let none = if null_if_none { JsVal::null() } else { JsVal::undefined() }
  let js = @jsapi.js_function(args => {
    range_to_js(
      f(@jsapi.editor_of_js(args.index(0)), @jsapi.pos_of_js(args.index(1))),
      none~,
    )
  })
  set_hidden_finder(js, f)
  js
}

///|
/// A range finder calling a JS function (directly, for native finders).
pub fn finder_of_js(f : JsVal) -> RangeFinder {
  let h = hidden_finder(f)
  if !h.is_nullish() {
    return h.unsafe_cast()
  }
  (cm, pos) => {
    range_of_js(f.call2(@jsapi.editor_to_js(cm), @jsapi.pos_to_js(pos)))
  }
}

///|
fn widget_of_js(v : JsVal) -> FoldWidget {
  if v.is_string() {
    WidgetText(v.as_string())
  } else if v.is_function() {
    WidgetFn((from, to) => {
      widget_of_js(v.call2(@jsapi.pos_to_js(from), @jsapi.pos_to_js(to)))
    })
  } else if v.truthy() {
    WidgetNode(Node::from_jsval(v))
  } else {
    NoWidget
  }
}

///|
fn widget_to_js(w : FoldWidget) -> JsVal {
  match w {
    WidgetText(s) => JsVal::from_string(s)
    WidgetNode(n) => n.to_jsval()
    WidgetFn(f) =>
      @jsapi.js_function(args => {
        widget_to_js(
          f(@jsapi.pos_of_js(args.index(0)), @jsapi.pos_of_js(args.index(1))),
        )
      })
    NoWidget => JsVal::null()
  }
}

///|
fn indicator_of_js(v : JsVal) -> Indicator {
  if v.is_string() {
    IndicatorClass(v.as_string())
  } else {
    IndicatorNode(Node::from_jsval(v))
  }
}

///|
/// The JS value behind an option value (`$jsref`s are resolved).
fn json_js(j : Json) -> JsVal {
  match @mode.foreign_value(j) {
    Some(v) => v
    None => @jsapi.json_value_to_js(j)
  }
}

///|
/// Fold options from a (rich) JSON value; `true` means defaults.
pub fn fold_options_of_json(j : Json) -> FoldOptions {
  guard j is Object(o) else { return empty_options }
  let get = (k : String) => {
    match o.get(k) {
      Some(v) => Some(json_js(v))
      None => None
    }
  }
  let int = (k : String) => {
    match o.get(k) {
      Some(Number(n, ..)) => Some(n.to_int())
      _ => None
    }
  }
  let bool = (k : String) => {
    match o.get(k) {
      Some(True) => Some(true)
      Some(False) => Some(false)
      Some(Null) | None => None
      Some(v) => Some(json_js(v).truthy())
    }
  }
  let str = (k : String) => {
    match o.get(k) {
      Some(String(s)) => Some(s)
      _ => None
    }
  }
  {
    range_finder: match get("rangeFinder") {
      Some(f) if f.is_function() => Some(finder_of_js(f))
      _ => None
    },
    widget: get("widget").map(widget_of_js),
    min_fold_size: int("minFoldSize"),
    scan_up: bool("scanUp"),
    clear_on_enter: bool("clearOnEnter"),
    gutter: str("gutter"),
    indicator_open: match get("indicatorOpen") {
      Some(v) if !v.is_nullish() => Some(indicator_of_js(v))
      _ => None
    },
    indicator_folded: match get("indicatorFolded") {
      Some(v) if !v.is_nullish() => Some(indicator_of_js(v))
      _ => None
    },
    fold_on_change_time_span: int("foldOnChangeTimeSpan"),
    update_viewport_time_span: int("updateViewportTimeSpan"),
  }
}

///|
/// Fold options from a JS options object (or a range finder function).
pub fn fold_options_of_js(v : JsVal) -> FoldOptions? {
  if v.is_nullish() {
    None
  } else if v.is_function() {
    Some(FoldOptions::new(range_finder=finder_of_js(v)))
  } else {
    Some(fold_options_of_json(@jsapi.rich_json_of(v)))
  }
}

///|
fn force_of_js(v : JsVal) -> FoldForce {
  if v.is_string() {
    match v.as_string() {
      "fold" => Fold
      "unfold" => Unfold
      _ => Toggle
    }
  } else {
    Toggle
  }
}

///|
fn pos_arg(v : JsVal) -> Pos {
  if v.is_number() {
    Pos::new(v.as_int(), 0)
  } else {
    @jsapi.pos_of_js(v)
  }
}

///|
/// Register a native range finder as a fold helper (`CodeMirror.fold.name`).
/// With `null_if_none`, its JS function returns null (rather than
/// undefined) when there is no range, like the original's.
pub fn register_finder(
  name : String,
  f : RangeFinder,
  null_if_none~ : Bool = false,
) -> Unit {
  @jsapi.register_js_helper("fold", name, finder_to_js(f, null_if_none~))
}

///|
fn init {
  @jsapi.define_extension("foldCode", (cm, args) => {
    let options = args.index(1)
    let ed = @jsapi.editor_of_js(cm)
    fold_code(
      ed,
      pos_arg(args.index(0)),
      options?=fold_options_of_js(options),
      force=force_of_js(args.index(2)),
    )
    JsVal::undefined()
  })
  @jsapi.define_extension("isFolded", (cm, args) => {
    if is_folded(@jsapi.editor_of_js(cm), @jsapi.pos_of_js(args.index(0))) {
      JsVal::from_bool(true)
    } else {
      JsVal::undefined()
    }
  })
  @jsapi.define_extension("foldOption", (cm, args) => {
    let ed = @jsapi.editor_of_js(cm)
    let options = fold_options_of_js(args.index(0))
    match args.index(1).as_string() {
      "rangeFinder" => finder_to_js(get_range_finder(ed, options))
      "widget" => widget_to_js(get_widget(ed, options))
      "minFoldSize" => JsVal::from_int(get_min_fold_size(ed, options))
      "scanUp" => JsVal::from_bool(opt(ed, options, o => o.scan_up, false))
      "clearOnEnter" =>
        JsVal::from_bool(opt(ed, options, o => o.clear_on_enter, true))
      name => {
        // Other options are only looked up in the given objects.
        let o = args.index(0)
        if !o.is_nullish() && !o.get(name).is_undefined() {
          o.get(name)
        } else {
          let eo = @jsapi.js_option(ed, "foldOptions")
          if eo.is_nullish() {
            JsVal::undefined()
          } else {
            eo.get(name)
          }
        }
      }
    }
  })
  register_finder("auto", auto_finder)
  @jsapi.register_js_helper(
    "fold",
    "combine",
    @jsapi.js_function(args => {
      let finders = []
      for i in 0..<args.length() {
        finders.push(finder_of_js(args.index(i)))
      }
      finder_to_js(combine(finders))
    }),
  )
  @jsapi.register_installer(cm => {
    cm.set(
      "newFoldFunction",
      @jsapi.js_function(args => {
        let finder = args.index(0)
        let widget = args.index(1)
        @jsapi.js_function(a => {
          let o = JsVal::object()
          o.set("rangeFinder", finder)
          o.set("widget", widget)
          let ed = @jsapi.editor_of_js(a.index(0))
          fold_code(ed, pos_arg(a.index(1)), options?=fold_options_of_js(o))
          JsVal::undefined()
        })
      }),
    )
  })
}
