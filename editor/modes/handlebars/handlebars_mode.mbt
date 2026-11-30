// The "handlebars" mode of mode/handlebars/handlebars.js: handlebars tags,
// optionally multiplexed into a base mode (the `base` option).

///|
fn handlebars_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let handlebars = @mode.get_mode(
    config,
    @mode.ModeSpec::new("handlebars-tags"),
  )
  match spec.get("base") {
    Some(Null) | None => handlebars
    Some(base) =>
      @mode.multiplexing_mode(
        @mode.get_mode(config, @mode.ModeSpec::from_json(base)),
        [
          @mode.InnerMode::new(
            Lit("{{"),
            close=Re(@js.RegExp::new("\\}\\}\\}?")),
            handlebars,
            parse_delimiters=true,
          ),
        ],
      )
  }
}

///|
fn init {
  register()
  @mode.define_mode("handlebars", handlebars_mode)
}

///|
priv struct EditorTags(@shared.RawTags)

///|
impl @mode.ModeState for EditorTags with fn copy(self) {
  EditorTags(self.0.copy())
}

///|
impl @mode.ModeState for EditorTags with fn token(self, stream) {
  let (end, style) = self.0.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorTags with fn get(self, key) {
  match key {
    "state" => Json::string(self.0.state_name())
    "stack" =>
      Json::array(
        if self.0.state_name() == "start" {
          []
        } else {
          [Json::string("start")]
        },
      )
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("handlebars-tags", (_, _) => {
    @mode.Mode::new(
      "handlebars-tags",
      _ => EditorTags(@shared.RawTags::new()),
      has_indent=true,
      has_inner_mode=true,
      block_comment_start="{{--",
      block_comment_end="--}}",
    )
  })
  @mode.define_mime(
    "text/x-handlebars-template",
    @mode.ModeSpec::new("handlebars"),
  )
}
