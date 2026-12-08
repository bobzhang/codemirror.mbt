// Block comment folding (the finder is @folding's).

///|
fn init {
  @jsapi.register_installer(cmjs => {
    ignore(
      cmjs
      .get("registerGlobalHelper")
      .apply(
        @jsapi.js_array_of([
          JsVal::from_string("fold"),
          JsVal::from_string("comment"),
          @jsapi.js_function(args => {
            let mode = args.index(0)
            JsVal::from_bool(
              mode.get("blockCommentStart").truthy() &&
              mode.get("blockCommentEnd").truthy(),
            )
          }),
          finder_to_js(portable(@folding.comment_finder)),
        ]),
      ),
    )
  })
}
