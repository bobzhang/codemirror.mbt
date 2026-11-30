///|
let tag_languages : Json = @shared.tag_options()

///|
/// Editor hosts may replace the visible string on every callback. Native
/// indexOf searches that window at its actual offset without copying it.
fn find_editor_literal(line : String, literal : String, from : Int32) -> Int32? {
  let end = @js.str_index_of(line, literal, from)
  if end < 0 {
    None
  } else {
    Some(end)
  }
}

///|
fn mustache_overlay() -> @mode.Mode {
  let stop = @js.RegExp::new("}}|[\\r\\n\\u2028\\u2029]", flags="g")
  @mode.Mode::stateless("vue-template-overlay", stream => {
    let line = stream.string
    let (end, style) = @shared.read_mustache(
      line,
      stream.pos,
      from => {
        stop.set_last_index(from)
        match stop.exec(line) {
          Some(m) if line.get(m.index) == Some('}') => Some(m.index)
          _ => None
        }
      },
      from => find_editor_literal(line, "{{", from),
    )
    stream.pos = end
    style
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vue-template", (config, spec) => {
    let backdrop = match spec.get("backdrop") {
      Some(String(b)) if b != "" => @mode.ModeSpec::new(b)
      Some(Object(_) as j) => @mode.ModeSpec::from_json(j)
      _ => @mode.ModeSpec::new("text/html")
    }
    @mode.overlay_mode(@mode.get_mode(config, backdrop), mustache_overlay())
  })
  @mode.define_mode("vue", (config, _) => {
    @mode.get_mode(
      config,
      @mode.ModeSpec::new("htmlmixed", options={ "tags": tag_languages }),
    )
  })
  @mode.define_mime("script/x-vue", @mode.ModeSpec::new("vue"))
  @mode.define_mime("text/x-vue", @mode.ModeSpec::new("vue"))
}

///|
fn init {
  register()
}
