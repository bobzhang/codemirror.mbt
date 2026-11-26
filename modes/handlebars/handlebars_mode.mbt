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
  @mode.define_mode("handlebars", handlebars_mode)
}
