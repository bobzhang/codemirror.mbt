// Vue single-file component mode (port of mode/vue/vue.js).

///|
fn rx(source : String, flags~ : String = "") -> Json {
  { "source": Json::string(source), "flags": Json::string(flags) }
}

///|
fn entry(attr : String?, re : Json, mode : String) -> Json {
  [
    match attr {
      Some(a) => Json::string(a)
      None => Json::null()
    },
    re,
    Json::string(mode),
  ]
}

///|
/// The `tags` option given to htmlmixed (regexps as `{source, flags}`).
fn tag_languages() -> Json {
  {
    "script": [
      entry(Some("lang"), rx("coffee(script)?"), "coffeescript"),
      entry(
        Some("type"),
        rx("^(?:text|application)\\/(?:x-)?coffee(?:script)?$"),
        "coffeescript",
      ),
      entry(Some("lang"), rx("^babel$"), "javascript"),
      entry(Some("type"), rx("^text\\/babel$"), "javascript"),
      entry(Some("type"), rx("^text\\/ecmascript-\\d+$"), "javascript"),
    ],
    "style": [
      entry(Some("lang"), rx("^stylus$", flags="i"), "stylus"),
      entry(Some("lang"), rx("^sass$", flags="i"), "sass"),
      entry(Some("lang"), rx("^less$", flags="i"), "text/x-less"),
      entry(Some("lang"), rx("^scss$", flags="i"), "text/x-scss"),
      entry(Some("type"), rx("^(text\\/)?(x-)?styl(us)?$", flags="i"), "stylus"),
      entry(Some("type"), rx("^text\\/sass", flags="i"), "sass"),
      entry(Some("type"), rx("^(text\\/)?(x-)?scss$", flags="i"), "text/x-scss"),
      entry(Some("type"), rx("^(text\\/)?(x-)?less$", flags="i"), "text/x-less"),
    ],
    "template": [
      entry(Some("lang"), rx("^vue-template$", flags="i"), "vue"),
      entry(Some("lang"), rx("^pug$", flags="i"), "pug"),
      entry(Some("lang"), rx("^handlebars$", flags="i"), "handlebars"),
      entry(Some("type"), rx("^(text\\/)?(x-)?pug$", flags="i"), "pug"),
      entry(
        Some("type"),
        rx("^text\\/x-handlebars-template$", flags="i"),
        "handlebars",
      ),
      entry(None, Json::null(), "vue-template"),
    ],
  }
}

///|
let mustache_re : @js.RegExp = @js.RegExp::new("^\\{\\{.*?\\}\\}")

///|
fn mustache_overlay() -> @mode.Mode {
  @mode.Mode::stateless("vue-template-overlay", stream => {
    if stream.matches(mustache_re) {
      return Some("meta mustache")
    }
    while stream.next() is Some(_) && !stream.match_str("{{", consume=false) {

    }
    None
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
      @mode.ModeSpec::new("htmlmixed", options={ "tags": tag_languages() }),
    )
  })
  @mode.define_mime("script/x-vue", @mode.ModeSpec::new("vue"))
  @mode.define_mime("text/x-vue", @mode.ModeSpec::new("vue"))
}

///|
fn init {
  register()
}
