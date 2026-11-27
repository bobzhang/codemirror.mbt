// JavaScript API of the dialog addon (`cm.openDialog`, `cm.openConfirm`,
// `cm.openNotification`).

///|
fn template_of_js(v : JsVal) -> Template {
  if v.is_string() {
    Html(v.as_string())
  } else {
    Element(Node::from_jsval(v))
  }
}

///|
/// The JS function for a close function.
fn close_to_js(close : Close) -> JsVal {
  @jsapi.js_function(args => {
    let v = args.index(0)
    close(if v.is_string() { Some(v.as_string()) } else { None })
    JsVal::undefined()
  })
}

///|
fn dialog_options_of_js(o : JsVal) -> DialogOptions {
  if o.is_nullish() {
    return DialogOptions::new()
  }
  let f = (key : String) => {
    let v = o.get(key)
    if v.is_function() {
      Some(v)
    } else {
      None
    }
  }
  let not_false = (key : String) => {
    !o.get(key).strict_eq(JsVal::from_bool(false))
  }
  let value = o.get("value")
  {
    bottom: o.get("bottom").truthy(),
    value: if value.truthy() {
      Some(value.as_string())
    } else {
      None
    },
    select_value_on_open: not_false("selectValueOnOpen"),
    on_input: f("onInput").map(cb => {
      (e, v, close) => {
        ignore(
          cb.call3(e.to_jsval(), JsVal::from_string(v), close_to_js(close)),
        )
      }
    }),
    on_key_up: f("onKeyUp").map(cb => {
      (e, v, close) => {
        ignore(
          cb.call3(e.to_jsval(), JsVal::from_string(v), close_to_js(close)),
        )
      }
    }),
    on_key_down: f("onKeyDown").map(cb => {
      (e, v, close) => {
        cb
        .call3(e.to_jsval(), JsVal::from_string(v), close_to_js(close))
        .truthy()
      }
    }),
    close_on_enter: not_false("closeOnEnter"),
    close_on_blur: not_false("closeOnBlur"),
    on_close: f("onClose").map(cb => {
      (d : Node) => ignore(cb.call1(d.to_jsval()))
    }),
  }
}

///|
fn init {
  @jsapi.define_extension("openDialog", (cm, args) => {
    let callback = args.index(1)
    let close = open_dialog(
      @jsapi.editor_of_js(cm),
      template_of_js(args.index(0)),
      (value, e) => {
        if callback.is_function() {
          ignore(callback.call2(JsVal::from_string(value), e.to_jsval()))
        }
      },
      options=dialog_options_of_js(args.index(2)),
    )
    close_to_js(close)
  })
  @jsapi.define_extension("openConfirm", (cm, args) => {
    let callbacks = args.index(1)
    let fns = []
    if !callbacks.is_nullish() {
      for i in 0..<callbacks.length() {
        let cb = callbacks.index(i)
        fns.push(
          if cb.truthy() {
            Some((ed : Editor) => ignore(cb.call1(@jsapi.editor_to_js(ed))))
          } else {
            None
          },
        )
      }
    }
    let options = args.index(2)
    open_confirm(
      @jsapi.editor_of_js(cm),
      template_of_js(args.index(0)),
      fns,
      bottom=!options.is_nullish() && options.get("bottom").truthy(),
    )
    JsVal::undefined()
  })
  @jsapi.define_extension("openNotification", (cm, args) => {
    let options = args.index(1)
    let duration = if options.is_nullish() ||
      options.get("duration").is_undefined() {
      5000
    } else if options.get("duration").truthy() {
      options.get("duration").as_int()
    } else {
      0
    }
    let close = open_notification(
      @jsapi.editor_of_js(cm),
      template_of_js(args.index(0)),
      bottom=!options.is_nullish() && options.get("bottom").truthy(),
      duration~,
    )
    @jsapi.js_function(_ => {
      close()
      JsVal::undefined()
    })
  })
}
