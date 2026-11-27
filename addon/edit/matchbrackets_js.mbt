// JavaScript API of bracket matching (`cm.matchBrackets`,
// `cm.findMatchingBracket`, `cm.scanForBracket`).

///|
fn bracket_config_of_js(v : JsVal) -> BracketConfig? {
  if v.is_nullish() {
    None
  } else {
    Some(bracket_config_of_json(@jsapi.rich_json_of(v)))
  }
}

///|
fn init {
  @jsapi.define_extension("matchBrackets", (cm, _) => {
    ignore(match_brackets(@jsapi.editor_of_js(cm), true))
    JsVal::undefined()
  })
  @jsapi.define_extension("findMatchingBracket", (cm, args) => {
    let mut config = args.index(1)
    let old_config = args.index(2)
    // Backwards-compatibility kludge
    if old_config.truthy() || config.is_bool() {
      if !old_config.truthy() {
        config = if config.truthy() {
          let o = JsVal::object()
          o.set("strict", JsVal::from_bool(true))
          o
        } else {
          JsVal::null()
        }
      } else {
        old_config.set("strict", config)
        config = old_config
      }
    }
    let ed = @jsapi.editor_of_js(cm)
    match
      find_matching_bracket(
        ed,
        @jsapi.pos_of_js(args.index(0)),
        config?=bracket_config_of_js(config),
      ) {
      None => JsVal::null()
      Some(m) => {
        let o = JsVal::object()
        o.set("from", @jsapi.pos_to_js(m.from))
        o.set(
          "to",
          match m.to {
            Some(p) => @jsapi.pos_to_js(p)
            None => JsVal::from_bool(false)
          },
        )
        o.set("match", JsVal::from_bool(m.is_match))
        o.set("forward", JsVal::from_bool(m.forward))
        o
      }
    }
  })
  @jsapi.define_extension("scanForBracket", (cm, args) => {
    let style = args.index(2)
    let filter = if style.is_undefined() {
      AnyStyle
    } else {
      WithStyle(if style.is_nullish() { None } else { Some(style.as_string()) })
    }
    match
      scan_for_bracket(
        @jsapi.editor_of_js(cm),
        @jsapi.pos_of_js(args.index(0)),
        args.index(1).as_int(),
        filter,
        config?=bracket_config_of_js(args.index(3)),
      ) {
      Found(p, ch) => {
        let o = JsVal::object()
        o.set("pos", @jsapi.pos_to_js(p))
        o.set("ch", JsVal::from_string(ch))
        o
      }
      NotFound => JsVal::from_bool(false)
      GaveUp => JsVal::null()
    }
  })
}
