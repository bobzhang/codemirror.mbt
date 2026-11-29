///|
priv struct Editor {
  html_mode : @mode.Mode
  php_mode : @mode.Mode
  html : &@mode.ModeState
  routing : Routing[&@mode.ModeState]
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  {
    ..self,
    html: self.html.copy(),
    routing: { ..self.routing, php: self.routing.php.map(p => p.copy()), },
  }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.routing.read(
    stream.string,
    stream.pos,
    stream.sol(),
    () => {
      @mode.start_state(
        self.php_mode,
        base=self.html.indent("", "").unwrap_or(0),
      )
    },
    p => {
      let style = p.token(stream)
      (stream.pos, style)
    },
    () => {
      let style = self.html.token(stream)
      (stream.pos, style)
    },
    end => {
      stream.pos = end
      stream.current()[:]
    },
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, line) {
  if self.routing.inside &&
    !after.has_prefix("?>") &&
    self.routing.php is Some(p) {
    p.indent(after, line)
  } else {
    self.html.indent(after, line)
  }
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  if self.routing.inside && self.routing.php is Some(p) {
    Some((self.php_mode, p))
  } else {
    Some((self.html_mode, self.html))
  }
}

///|
pub fn php_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let html_mode = @mode.get_mode(
    config,
    match spec.get("htmlMode") {
      Some(j) => @mode.ModeSpec::from_json(j)
      None => @mode.ModeSpec::new("text/html")
    },
  )
  let php_mode = @mode.get_mode(config, @mode.ModeSpec::new("text/x-php"))
  let start_open = spec.get_bool("startOpen")
  @mode.Mode::new(
    "php",
    _ => {
      let editor : Editor = {
        html_mode,
        php_mode,
        html: @mode.start_state(html_mode),
        routing: {
          inside: start_open,
          php: if start_open {
            Some(@mode.start_state(php_mode))
          } else {
            None
          },
          pending: None,
          in_token: p => !(p.get("tokenize") is Null),
          at_top: p => {
            // The built-in state can answer without serializing its linked context.
            // Injected modes keep the context.prev contract.
            match p.get("__cmClikeAtTop") {
              True => true
              False => false
              _ =>
                match p.get("context") {
                  Object(o) => o.get("prev") is (None | Some(Null))
                  _ => true
                }
            }
          },
        },
      }
      editor
    },
    has_inner_mode=true,
    has_indent=true,
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment="//",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("php", php_mode)
  @mode.define_mime("application/x-httpd-php", @mode.ModeSpec::new("php"))
  @mode.define_mime("application/x-httpd-php-open", {
    name: "php",
    options: { "startOpen": true },
  })
}

///|
fn init {
  register()
}
