// PHP mode (port of the "php" mode of mode/php/php.js): HTML with embedded
// PHP sections. The PHP language itself is the "php" dialect of clike
// (MIME type text/x-php).

///|
using @js {type RegExp}

///|
priv enum Pending {
  NoPending
  Quote(String)
  Until(Int32, String?)
}

///|
priv struct Conf {
  html_mode : @mode.Mode
  php_mode : @mode.Mode
}

///|
priv struct PhpState {
  conf : Conf
  html : &@mode.ModeState
  mut php : &@mode.ModeState?
  mut in_php : Bool
  mut pending : Pending
}

///|
fn PhpState::cur_state(self : PhpState) -> &@mode.ModeState {
  if self.in_php {
    match self.php {
      Some(p) => p
      None => self.html
    }
  } else {
    self.html
  }
}

///|
let open_php_re : RegExp = RegExp::new("^<\\?\\w*")

///|
let open_php_search_re : RegExp = RegExp::new("<\\?")

///|
let quote_end_re : RegExp = RegExp::new("[\\'\\\"]$")

///|
let close_php_re : RegExp = RegExp::new("\\?>")

///|
fn php_tokenize_is_null(st : &@mode.ModeState) -> Bool {
  st.get("tokenize") is Null
}

///|
fn php_context_has_prev(st : &@mode.ModeState) -> Bool {
  match st.get("context") {
    Object(o) => !(o.get("prev") is (None | Some(Null)))
    _ => false
  }
}

///|
impl @mode.ModeState for PhpState with fn copy(self) {
  { ..self, html: self.html.copy(), php: self.php.map(p => p.copy()), }
}

///|
impl @mode.ModeState for PhpState with fn token(self, stream) {
  let state = self
  let conf = self.conf
  let is_php = state.in_php
  if stream.sol() {
    match state.pending {
      NoPending | Quote(_) => ()
      Until(_, _) => state.pending = NoPending
    }
  }
  if !is_php {
    if stream.matches(open_php_re) {
      state.in_php = true
      if state.php is None {
        state.php = Some(
          @mode.start_state(
            conf.php_mode,
            base=state.html.indent("", "").unwrap_or(0),
          ),
        )
      }
      return Some("meta")
    }
    let style = match state.pending {
      Quote(q) => {
        while !stream.eol() && stream.next() != Some(q) {

        }
        Some("string")
      }
      Until(end, style) if stream.pos < end => {
        stream.pos = end
        style
      }
      _ => state.html.token(stream)
    }
    state.pending = NoPending
    let cur = stream.current()
    let open_php = open_php_search_re.search(cur)
    if open_php != -1 {
      match quote_end_re.match_str(cur) {
        Some(m) if style == Some("string") && !close_php_re.matches(cur) =>
          state.pending = Quote(m.text())
        _ => state.pending = Until(stream.pos, style)
      }
      stream.back_up(cur.length() - open_php)
    }
    style
  } else {
    let php = state.php.unwrap()
    if php_tokenize_is_null(php) && stream.match_str("?>") {
      state.in_php = false
      if !php_context_has_prev(php) {
        state.php = None
      }
      Some("meta")
    } else {
      php.token(stream)
    }
  }
}

///|
let html_close_re : RegExp = RegExp::new("^\\s*<\\/")

///|
let php_close_re : RegExp = RegExp::new("^\\?>")

///|
impl @mode.ModeState for PhpState with fn indent(self, text_after, line) {
  if (!self.in_php && html_close_re.matches(text_after)) ||
    (self.in_php && php_close_re.matches(text_after)) {
    return self.html.indent(text_after, line)
  }
  self.cur_state().indent(text_after, line)
}

///|
impl @mode.ModeState for PhpState with fn inner_mode(self) {
  if self.in_php {
    Some((self.conf.php_mode, self.cur_state()))
  } else {
    Some((self.conf.html_mode, self.html))
  }
}

///|
pub fn php_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let html_spec = match spec.get("htmlMode") {
    Some(j) => @mode.ModeSpec::from_json(j)
    None => @mode.ModeSpec::new("text/html")
  }
  let conf : Conf = {
    html_mode: @mode.get_mode(config, html_spec),
    php_mode: @mode.get_mode(config, @mode.ModeSpec::new("text/x-php")),
  }
  let start_open = spec.get_bool("startOpen")
  @mode.Mode::new(
    "php",
    _ => {
      let html = @mode.start_state(conf.html_mode)
      let st : PhpState = {
        conf,
        html,
        php: if start_open {
          Some(@mode.start_state(conf.php_mode))
        } else {
          None
        },
        in_php: start_open,
        pending: NoPending,
      }
      st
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
    options: { "startOpen": Json::boolean(true) },
  })
}

///|
fn init {
  register()
}
