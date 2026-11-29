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
impl @mode.ModeState for Tags with fn copy(self) {
  { phase: self.phase, }
}

///|
impl @mode.ModeState for Tags with fn token(self, stream) {
  let line = stream.string
  let pos = stream.pos
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  let (end, style) = self.read(line[:], from)
  stream.pos = if end == from && pos < line.length() {
    pos + 1
  } else {
    pos + (end - from)
  }
  style
}

///|
impl @mode.ModeState for Tags with fn get(self, key) {
  match key {
    "state" =>
      Json::string(
        match self.phase {
          Text => "start"
          Expression => "handlebars"
          Raw => "handlebars_raw"
          DashComment => "dash_comment"
          Comment => "comment"
        },
      )
    "stack" =>
      Json::array(if self.phase is Text { [] } else { [Json::string("start")] })
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("handlebars-tags", (_, _) => {
    @mode.Mode::new(
      "handlebars-tags",
      _ => ({ phase: Text, } : Tags),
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
