// JavaScript API of the comment addon (`cm.toggleComment`,
// `cm.lineComment`, `cm.blockComment`, `cm.uncomment`).

///|
fn opt_string(o : @js.JsVal, key : String) -> String? {
  let v = o.get(key)
  if v.is_nullish() {
    None
  } else {
    Some(v.as_string())
  }
}

///|
/// Comment options from a JS options object (undefined for none).
pub fn comment_options_of_js(o : @js.JsVal) -> CommentOptions {
  if o.is_nullish() {
    return no_options
  }
  let full = o.get("fullLines")
  {
    line_comment: opt_string(o, "lineComment"),
    block_comment_start: opt_string(o, "blockCommentStart"),
    block_comment_end: opt_string(o, "blockCommentEnd"),
    block_comment_lead: opt_string(o, "blockCommentLead"),
    padding: opt_string(o, "padding"),
    comment_blank_lines: o.get("commentBlankLines").truthy(),
    indent: o.get("indent").truthy(),
    full_lines: if full.is_undefined() {
      None
    } else {
      Some(!full.strict_eq(@js.JsVal::from_bool(false)))
    },
  }
}

///|
fn range_fn(
  f : (Editor, Pos, Pos, CommentOptions) -> Unit,
) -> (@js.JsVal, @js.JsVal) -> @js.JsVal {
  (cm, args) => {
    f(
      @jsapi.editor_of_js(cm),
      @jsapi.pos_of_js(args.index(0)),
      @jsapi.pos_of_js(args.index(1)),
      comment_options_of_js(args.index(2)),
    )
    @js.JsVal::undefined()
  }
}

///|
fn init {
  @jsapi.define_extension("toggleComment", (cm, args) => {
    toggle_comment(
      @jsapi.editor_of_js(cm),
      comment_options_of_js(args.index(0)),
    )
    @js.JsVal::undefined()
  })
  @jsapi.define_extension("lineComment", range_fn(line_comment))
  @jsapi.define_extension("blockComment", range_fn(block_comment))
  @jsapi.define_extension("uncomment", (cm, args) => {
    @js.JsVal::from_bool(
      uncomment(
        @jsapi.editor_of_js(cm),
        @jsapi.pos_of_js(args.index(0)),
        @jsapi.pos_of_js(args.index(1)),
        comment_options_of_js(args.index(2)),
      ),
    )
  })
}
