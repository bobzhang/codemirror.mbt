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
priv struct EditorTags {
  tags : Tags
  // A known failed run contains only repeated "../" triples.
  mut failed : (Int32, String)?
}

///|
impl @mode.ModeState for EditorTags with fn copy(self) {
  { tags: { phase: self.tags.phase, }, failed: None, }
}

///|
impl @mode.ModeState for EditorTags with fn token(self, stream) {
  let line = stream.string
  let pos = stream.pos
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  if self.tags.phase is Expression &&
    self.failed is Some((first, pattern)) &&
    first <= from &&
    from < first + pattern.length() &&
    (from - first) % 3 == 0 {
    let until = first + pattern.length()
    // An edit or a different multiplex slice can introduce an identifier
    // anywhere in the run, or extend the run. Recheck the text and its end.
    if until <= line.length() &&
      !(line.get(until) is Some(c) && ident(c)) &&
      !prefix(line[:], until, "../") &&
      line.unsafe_view(start=from, end=until).to_owned() ==
      pattern.unsafe_view(start=from - first, end=pattern.length()).to_owned() {
      stream.pos = pos + 1
      return None
    }
  }
  let (end, style) = self.tags.read(line[:], from)
  stream.pos = if style is None && end - from > 1 {
    self.failed = Some((from, "../".repeat((end - from) / 3)))
    pos + 1
  } else if end == from && pos < line.length() {
    pos + 1
  } else {
    pos + (end - from)
  }
  if stream.eol() {
    self.failed = None
  }
  style
}

///|
impl @mode.ModeState for EditorTags with fn get(self, key) {
  match key {
    "state" =>
      Json::string(
        match self.tags.phase {
          Text => "start"
          Expression => "handlebars"
          Raw => "handlebars_raw"
          DashComment => "dash_comment"
          Comment => "comment"
        },
      )
    "stack" =>
      Json::array(
        if self.tags.phase is Text {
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
      _ => ({ tags: { phase: Text, }, failed: None, } : EditorTags),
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
