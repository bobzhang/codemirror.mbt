// JavaScript API of XML folding (`CodeMirror.fold.xml`,
// `CodeMirror.findMatchingTag`, `CodeMirror.findEnclosingTag`,
// `CodeMirror.scanForClosingTag`).

///|
fn tag_pos_to_js(t : TagPos?) -> JsVal {
  match t {
    Some(t) => {
      let o = JsVal::object()
      o.set("from", @jsapi.pos_to_js(t.from))
      o.set("to", @jsapi.pos_to_js(t.to))
      o.set("tag", JsVal::from_string(t.tag))
      o
    }
    None => JsVal::undefined()
  }
}

///|
fn line_range_of_js(v : JsVal) -> LineRange? {
  if v.truthy() {
    Some({ from_line: v.get("from").as_int(), to_line: v.get("to").as_int(), })
  } else {
    None
  }
}

///|
fn opt_string_of_js(v : JsVal) -> String? {
  if v.is_nullish() {
    None
  } else {
    Some(v.as_string())
  }
}

///|
fn init {
  let xml_js = @jsapi.js_function(args => {
    let (r, null_) = xml_find(
      @jsapi.editor_of_js(args.index(0)),
      @jsapi.pos_of_js(args.index(1)),
    )
    range_to_js(r, none=if null_ { JsVal::null() } else { JsVal::undefined() })
  })
  set_hidden_finder(xml_js, xml_finder)
  @jsapi.register_js_helper("fold", "xml", xml_js)
  @jsapi.register_installer(cmjs => {
    cmjs.set(
      "findMatchingTag",
      @jsapi.js_function(args => {
        match
          find_matching_tag(
            @jsapi.editor_of_js(args.index(0)),
            @jsapi.pos_of_js(args.index(1)),
            range?=line_range_of_js(args.index(2)),
          ) {
          None => JsVal::undefined()
          Some(r) => {
            let o = JsVal::object()
            o.set("open", tag_pos_to_js(r.open))
            o.set(
              "close",
              if r.self_closing {
                JsVal::null()
              } else {
                tag_pos_to_js(r.close)
              },
            )
            o.set(
              "at",
              JsVal::from_string(
                match r.at {
                  AtOpen => "open"
                  AtClose => "close"
                },
              ),
            )
            o
          }
        }
      }),
    )
    cmjs.set(
      "findEnclosingTag",
      @jsapi.js_function(args => {
        match
          find_enclosing_tag(
            @jsapi.editor_of_js(args.index(0)),
            @jsapi.pos_of_js(args.index(1)),
            range?=line_range_of_js(args.index(2)),
            tag?=opt_string_of_js(args.index(3)),
          ) {
          None => JsVal::undefined()
          Some((open, close)) => {
            let o = JsVal::object()
            o.set("open", tag_pos_to_js(Some(open)))
            o.set("close", tag_pos_to_js(Some(close)))
            o
          }
        }
      }),
    )
    cmjs.set(
      "scanForClosingTag",
      @jsapi.js_function(args => {
        let end = args.index(3)
        tag_pos_to_js(
          scan_for_closing_tag(
            @jsapi.editor_of_js(args.index(0)),
            @jsapi.pos_of_js(args.index(1)),
            opt_string_of_js(args.index(2)),
            end?=if end.truthy() { Some(end.as_int()) } else { None },
          ),
        )
      }),
    )
  })
}
