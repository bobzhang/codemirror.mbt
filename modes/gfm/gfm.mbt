// GitHub Flavored Markdown mode (port of mode/gfm/gfm.js): Markdown with
// task lists, strikethrough and emoji, plus an overlay for autolinks and
// GitHub references.

///|
using @js {type RegExp}

///|
let url_re : RegExp = RegExp::new(
  "^((?:(?:aaas?|about|acap|adiumxtra|af[ps]|aim|apt|attachment|aw|beshare|bitcoin|bolo|callto|cap|chrome(?:-extension)?|cid|coap|com-eventbrite-attendee|content|crid|cvs|data|dav|dict|dlna-(?:playcontainer|playsingle)|dns|doi|dtn|dvb|ed2k|facetime|feed|file|finger|fish|ftp|geo|gg|git|gizmoproject|go|gopher|gtalk|h323|hcp|https?|iax|icap|icon|im|imap|info|ipn|ipp|irc[6s]?|iris(?:\\.beep|\\.lwz|\\.xpc|\\.xpcs)?|itms|jar|javascript|jms|keyparc|lastfm|ldaps?|magnet|mailto|maps|market|message|mid|mms|ms-help|msnim|msrps?|mtqp|mumble|mupdate|mvn|news|nfs|nih?|nntp|notes|oid|opaquelocktoken|palm|paparazzi|platform|pop|pres|proxy|psyc|query|res(?:ource)?|rmi|rsync|rtmp|rtsp|secondlife|service|session|sftp|sgn|shttp|sieve|sips?|skype|sm[bs]|snmp|soap\\.beeps?|soldat|spotify|ssh|steam|svn|tag|teamspeak|tel(?:net)?|tftp|things|thismessage|tip|tn3270|tv|udp|unreal|urn|ut2004|vemmi|ventrilo|view-source|webcal|wss?|wtai|wyciwyg|xcon(?:-userid)?|xfire|xmlrpc\\.beeps?|xmpp|xri|ymsgr|z39\\.50[rs]?):(?:\\/{1,3}|[a-z0-9%])|www\\d{0,3}[.]|[a-z0-9.\\-]+[.][a-z]{2,4}\\/)(?:[^\\s()<>]|\\([^\\s()<>]*\\))+(?:\\([^\\s()<>]*\\)|[^\\s`*!()\\[\\]{};:'\".,<>?«»“”‘’]))",
  flags="i",
)

///|
let fence_re : RegExp = RegExp::new("^```+")

///|
let sha_re : RegExp = RegExp::new(
  "^(?:[a-zA-Z0-9\\-_]+\\/)?(?:[a-zA-Z0-9\\-_]+@)?(?=.{0,6}\\d)(?:[a-f0-9]{7,40}\\b)",
)

///|
let issue_re : RegExp = RegExp::new(
  "^(?:[a-zA-Z0-9\\-_]+\\/)?(?:[a-zA-Z0-9\\-_]+)?#[0-9]+\\b",
)

///|
let non_word_re : RegExp = RegExp::new("\\W")

///|
priv struct OverlayConf {
  github_spice : Bool
  code_depth : Ref[Int32]
}

///|
priv struct GfmOverlay {
  conf : OverlayConf
  mut code : Bool
  mut code_block : Bool
  mut ate_space : Bool
  /// null or true
  mut combine_tokens : Bool
}

///|
impl @mode.ModeState for GfmOverlay with fn copy(self) {
  { ..self, combine_tokens: false, }
}

///|
impl @mode.ModeState for GfmOverlay with fn blank_line(self) {
  self.code = false
  None
}

///|
impl @mode.ModeState for GfmOverlay with fn get(self, key) {
  match key {
    "combineTokens" =>
      if self.combine_tokens {
        Json::boolean(true)
      } else {
        Json::null()
      }
    "code" => Json::boolean(self.code)
    "codeBlock" => Json::boolean(self.code_block)
    "ateSpace" => Json::boolean(self.ate_space)
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for GfmOverlay with fn token(self, stream) {
  let state = self
  state.combine_tokens = false
  // Hack to prevent formatting override inside code blocks (block and inline)
  if state.code_block {
    if stream.matches(fence_re) {
      state.code_block = false
      return None
    }
    stream.skip_to_end()
    return None
  }
  if stream.sol() {
    state.code = false
  }
  if stream.sol() && stream.matches(fence_re) {
    stream.skip_to_end()
    state.code_block = true
    return None
  }
  // If this block is changed, it may need to be updated in Markdown mode
  if stream.peek() == Some("`") {
    ignore(stream.next())
    let before = stream.pos
    ignore(stream.eat_while("`"))
    let difference = 1 + stream.pos - before
    if !state.code {
      state.conf.code_depth.val = difference
      state.code = true
    } else if difference == state.conf.code_depth.val {
      // Must be exact
      state.code = false
    }
    return None
  } else if state.code {
    ignore(stream.next())
    return None
  }
  // Check if space. If so, links can be formatted later on
  if stream.eat_space() {
    state.ate_space = true
    return None
  }
  if stream.sol() || state.ate_space {
    state.ate_space = false
    if state.conf.github_spice {
      if stream.matches(sha_re) {
        // User/Project@SHA
        // User@SHA
        // SHA
        state.combine_tokens = true
        return Some("link")
      } else if stream.matches(issue_re) {
        // User/Project#Num
        // User#Num
        // #Num
        state.combine_tokens = true
        return Some("link")
      }
    }
  }
  if stream.matches(url_re) &&
    @js.str_slice(stream.string, stream.start - 2, stream.start) != "](" &&
    (
      stream.start == 0 ||
      non_word_re.matches(@js.str_char_at(stream.string, stream.start - 1))
    ) {
    // URLs
    state.combine_tokens = true
    return Some("link")
  }
  ignore(stream.next())
  None
}

///|
pub fn gfm_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let options : Map[String, Json] = {
    "taskLists": Json::boolean(true),
    "strikethrough": Json::boolean(true),
    "emoji": Json::boolean(true),
  }
  for k, v in spec.options {
    options[k] = v
  }
  let markdown = @mode.get_mode(config, { name: "markdown", options, })
  let conf : OverlayConf = {
    github_spice: !(spec.get("gitHubSpice") is Some(False)),
    code_depth: { val: 0, },
  }
  let overlay = @mode.Mode::new("gfm-overlay", _ => {
    let st : GfmOverlay = {
      conf,
      code: false,
      code_block: false,
      ate_space: false,
      combine_tokens: false,
    }
    st
  })
  @mode.overlay_mode(markdown, overlay)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gfm", gfm_mode)
  @mode.define_mime("text/x-gfm", @mode.ModeSpec::new("gfm"))
}

///|
fn init {
  register()
}
