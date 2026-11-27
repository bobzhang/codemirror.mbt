// JavaScript API of the search cursor (`cm.getSearchCursor`,
// `doc.getSearchCursor`, `cm.selectMatches`).

///|
extern "js" fn is_regexp(v : JsVal) -> Bool = "(v) => v instanceof RegExp"

///|
/// The query from the JS arguments `(query, pos, options)`, where options
/// is `{caseFold, multiline}` or (for backwards compatibility) caseFold.
fn query_of_js(query : JsVal, options : JsVal) -> Query {
  let opts_object = options.type_of() == "object"
  let case_fold = if opts_object { options.get("caseFold") } else { options }
  if is_regexp(query) {
    Pattern(
      RegExp::from_jsval(query),
      multiline=!(opts_object &&
        options.get("multiline").strict_eq(JsVal::from_bool(false))),
    )
  } else {
    Text(query.as_string(), case_fold=case_fold.truthy())
  }
}

///|
extern "js" fn make_js_cursor(
  find : (Bool) -> JsVal,
  from : () -> JsVal,
  to : () -> JsVal,
  replace : (String, JsVal) -> Unit,
  state : () -> JsVal,
  doc : JsVal,
) -> JsVal =
  #|(find, from, to, replace, state, doc) => ({
  #|  doc,
  #|  findNext() { return find(false) },
  #|  findPrevious() { return find(true) },
  #|  find(reverse) { return find(!!reverse) },
  #|  from() { return from() },
  #|  to() { return to() },
  #|  replace(text, origin) { replace(String(text), origin) },
  #|  get atOccurrence() { return state().atOccurrence },
  #|  get pos() { return state().pos },
  #|})

///|
fn opt_pos_js(p : Pos?) -> JsVal {
  match p {
    Some(p) => @jsapi.pos_to_js(p)
    None => JsVal::undefined()
  }
}

///|
/// The JS object for a search cursor.
pub fn cursor_to_js(cur : SearchCursor) -> JsVal {
  make_js_cursor(
    reverse => {
      if cur.find(reverse) {
        match cur.matched {
          Some(m) => m
          None => JsVal::from_bool(true)
        }
      } else {
        JsVal::from_bool(false)
      }
    },
    () => opt_pos_js(cur.from()),
    () => opt_pos_js(cur.to()),
    (text, origin) => {
      cur.replace(
        text,
        origin?=if origin.is_nullish() {
          None
        } else {
          Some(origin.as_string())
        },
      )
    },
    () => {
      let st = JsVal::object()
      st.set("atOccurrence", JsVal::from_bool(cur.at_occurrence))
      let pos = JsVal::object()
      pos.set("from", @jsapi.pos_to_js(cur.pos_from))
      pos.set("to", @jsapi.pos_to_js(cur.pos_to))
      match cur.matched {
        Some(m) => pos.set("match", m)
        None => ()
      }
      st.set("pos", pos)
      st
    },
    @jsapi.doc_to_js(cur.doc),
  )
}

///|
fn opt_pos_arg(v : JsVal) -> Pos? {
  if v.is_nullish() {
    None
  } else {
    Some(@jsapi.pos_of_js(v))
  }
}

///|
fn init {
  @jsapi.define_extension("getSearchCursor", (cm, args) => {
    let doc = @jsapi.editor_of_js(cm).get_doc()
    cursor_to_js(
      SearchCursor::new(
        doc,
        query_of_js(args.index(0), args.index(2)),
        pos?=opt_pos_arg(args.index(1)),
      ),
    )
  })
  @jsapi.define_doc_extension("getSearchCursor", (doc, args) => {
    cursor_to_js(
      SearchCursor::new(
        @jsapi.doc_of_js(doc),
        query_of_js(args.index(0), args.index(2)),
        pos?=opt_pos_arg(args.index(1)),
      ),
    )
  })
  @jsapi.define_extension("selectMatches", (cm, args) => {
    select_matches(
      @jsapi.editor_of_js(cm),
      query_of_js(args.index(0), args.index(1)),
    )
    JsVal::undefined()
  })
}
