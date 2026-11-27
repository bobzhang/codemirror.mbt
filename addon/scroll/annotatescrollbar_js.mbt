// JavaScript API of scrollbar annotations (`cm.annotateScrollbar`).

///|
fn annotation_options_of_js(o : JsVal) -> AnnotationOptions {
  if o.is_string() {
    return AnnotationOptions::new(class_name=o.as_string())
  }
  let h = o.get("scrollButtonHeight")
  AnnotationOptions::new(
    class_name=if o.get("className").is_nullish() {
      "undefined"
    } else {
      o.get("className").as_string()
    },
    scroll_button_height?=if h.truthy() { Some(h.as_int()) } else { None },
    listen_for_changes=!o
      .get("listenForChanges")
      .strict_eq(JsVal::from_bool(false)),
  )
}

///|
fn annotations_of_js(v : JsVal) -> Array[ScrollAnnotation] {
  let out = []
  for i in 0..<v.length() {
    let a = v.index(i)
    let id = a.get("id")
    out.push({
      from: @jsapi.pos_of_js(a.get("from")),
      to: @jsapi.pos_of_js(a.get("to")),
      id: if id.truthy() {
        Some(id.as_string())
      } else {
        None
      },
    })
  }
  out
}

///|
extern "js" fn make_js_annotation(
  options : JsVal,
  update : (JsVal) -> Unit,
  redraw : (JsVal) -> Unit,
  clear : () -> Unit,
  compute_scale : () -> Bool,
) -> JsVal =
  #|(options, update, redraw, clear, computeScale) => ({
  #|  options,
  #|  update(anns) { update(anns) },
  #|  redraw(compute) { redraw(compute) },
  #|  clear() { clear() },
  #|  computeScale() { return computeScale() || undefined },
  #|})

///|
/// The JS object for an annotation.
pub fn annotation_to_js(a : Annotation, js_options : JsVal) -> JsVal {
  make_js_annotation(
    js_options,
    anns => a.update(annotations_of_js(anns)),
    compute => a.redraw(compute=!compute.strict_eq(JsVal::from_bool(false))),
    () => a.clear(),
    () => a.compute_scale(),
  )
}

///|
fn init {
  @jsapi.define_extension("annotateScrollbar", (cm, args) => {
    let mut options = args.index(0)
    if options.is_string() {
      let o = JsVal::object()
      o.set("className", options)
      options = o
    }
    let a = annotate_scrollbar(
      @jsapi.editor_of_js(cm),
      annotation_options_of_js(options),
    )
    annotation_to_js(a, options)
  })
}
