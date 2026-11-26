// Embedded scripting in HTML (EJS, ASP.NET, JSP, ERB) (port of
// mode/htmlembedded/htmlembedded.js).

///|
fn spec_delim(
  spec : @mode.ModeSpec,
  keys : Array[String],
  default : String,
) -> @mode.Delim {
  for key in keys {
    match spec.get(key) {
      Some(String(s)) => return Lit(s)
      Some(Object({ "$regexp": String(src), .. })) =>
        return Re(@js.RegExp::new(src))
      Some(j) =>
        match @mode.foreign_value(j) {
          Some(v) if v.is_regexp() => return Re(@js.RegExp::from_jsval(v))
          Some(v) if v.is_string() => return Lit(v.as_string())
          _ => ()
        }
      None => ()
    }
  }
  Lit(default)
}

///|
pub fn htmlembedded_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let close_comment = spec.get_string("closeComment").unwrap_or("--%>")
  let comment_mode = @mode.Mode::stateless("htmlembedded-comment", stream => {
    if !stream.skip_to(close_comment) {
      stream.skip_to_end()
    }
    Some("comment")
  })
  let scripting = match spec.get("scriptingModeSpec") {
    Some(j) => @mode.ModeSpec::from_json(j)
    None => @mode.ModeSpec::new("null")
  }
  @mode.multiplexing_mode(
    @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed")),
    [
      @mode.InnerMode::new(
        Lit(spec.get_string("openComment").unwrap_or("<%--")),
        close=Lit(close_comment),
        comment_mode,
        delim_style="comment",
      ),
      @mode.InnerMode::new(
        spec_delim(spec, ["open", "scriptStartRegex"], "<%"),
        close=spec_delim(spec, ["close", "scriptEndRegex"], "%>"),
        @mode.get_mode(config, scripting),
      ),
    ],
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("htmlembedded", htmlembedded_mode)
  for
    entry in [
      ("application/x-ejs", "javascript"),
      ("application/x-aspx", "text/x-csharp"),
      ("application/x-jsp", "text/x-java"),
      ("application/x-erb", "ruby"),
    ] {
    let (mime, scripting) = entry
    @mode.define_mime(mime, {
      name: "htmlembedded",
      options: { "scriptingModeSpec": Json::string(scripting) },
    })
  }
}

///|
fn init {
  register()
}
