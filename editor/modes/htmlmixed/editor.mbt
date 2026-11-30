// HTML mode with embedded scripts and styles (port of
// mode/htmlmixed/htmlmixed.js). Relies on the "xml", "javascript" and
// "css" modes being registered.

///|
priv struct TagSpec {
  attr : String?
  re : @js.RegExp?
  mode : String
}

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
let attr_regexp_cache : Map[String, @js.RegExp] = Map([])

///|
fn get_attr_regexp(attr : String) -> @js.RegExp {
  match attr_regexp_cache.get(attr) {
    Some(r) => r
    None => {
      let r = re("\\s+" + attr + "\\s*=\\s*('|\")?([^'\"]+)('|\")?\\s*")
      attr_regexp_cache[attr] = r
      r
    }
  }
}

///|
let trim_re : @js.RegExp = re("^\\s*(.*?)\\s*$")

///|
fn get_attr_value(text : String, attr : String) -> String {
  match get_attr_regexp(attr).match_str(text) {
    Some(m) =>
      match trim_re.exec(m.group(2).unwrap_or("")) {
        Some(t) => t.group(1).unwrap_or("")
        None => ""
      }
    None => ""
  }
}

///|
fn get_tag_regexp(tag_name : String, anchored : Bool) -> @js.RegExp {
  re(
    (if anchored { "^" } else { "" }) + "<\\/\\s*" + tag_name + "\\s*>",
    flags="i",
  )
}

///|
fn find_matching_mode(tag_info : Array[TagSpec], tag_text : String) -> String? {
  for spec in tag_info {
    match (spec.attr, spec.re) {
      (Some(attr), Some(r)) =>
        if r.matches(get_attr_value(tag_text, attr)) {
          return Some(spec.mode)
        }
      _ => return Some(spec.mode)
    }
  }
  None
}

///|
fn closing_for(name : String) -> @shared.Closing {
  if @shared.default_tag(name) {
    return @shared.Closing::named(name)
  }
  // Custom registered tags may contain JS regexp syntax.
  let anchored = get_tag_regexp(name, true)
  let anywhere = get_tag_regexp(name, false)
  @shared.Closing::new(
    at=(line, from, limit) => {
      anchored.search(@js.str_slice(line, from, limit)) == 0
    },
    find=(line, from, limit) => {
      let index = anywhere.search(@js.str_slice(line, from, limit))
      if index < 0 {
        None
      } else {
        Some(from + index)
      }
    },
  )
}

///|
priv struct Conf {
  config : @mode.ModeConfig
  html_mode : @mode.Mode
  tags : Map[String, Array[TagSpec]]
}

///|
priv struct HtmlState {
  conf : Conf
  routing : @shared.Routing
  mut close : @shared.Closing?
  mut local_mode : @mode.Mode?
  mut local_state : &@mode.ModeState?
  html_state : &@mode.ModeState
}

///|
fn html(stream : @mode.StringStream, st : HtmlState) -> String? {
  let conf = st.conf
  let style = st.html_state.token(stream)
  let tag = () => {
    match st.html_state.get("tagName") {
      String(n) => Some(@js.to_lower(n))
      _ => None
    }
  }
  let enter = st.routing.observe(
    style,
    stream.current(),
    tag,
    stream.eol(),
    n => @shared.default_tag(n) || conf.tags.contains(n),
    (name, attrs) => {
      if conf.tags.get(name) is Some(rules) &&
        find_matching_mode(rules, attrs) is Some(mode) {
        return mode
      }
      if @shared.default_tag(name) {
        @shared.mode_for_tag_fragment(name, attrs)
      } else {
        "null"
      }
    },
    "null",
  )
  if enter is Some((name, mode_spec)) {
    let mode = @mode.get_mode(conf.config, @mode.ModeSpec::new(mode_spec))
    st.close = Some(closing_for(name))
    st.local_mode = Some(mode)
    st.local_state = Some(
      @mode.start_state(mode, base=st.html_state.indent("", "").unwrap_or(0)),
    )
  }
  style
}

///|
impl @mode.ModeState for HtmlState with fn copy(self) {
  {
    ..self,
    routing: self.routing.copy(),
    local_state: self.local_state.map(s => s.copy()),
    html_state: self.html_state.copy(),
  }
}

///|
impl @mode.ModeState for HtmlState with fn token(self, stream) {
  if self.close is Some(close) {
    let pos = if stream.pos < 0 {
      (stream.string.length() + stream.pos).max(0)
    } else {
      stream.pos.min(stream.string.length())
    }
    if close.matches(stream.string, pos, stream.string.length()) {
      self.close = None
      self.local_state = None
      self.local_mode = None
      return None
    }
    let style = self.local_state.unwrap().token(stream)
    stream.pos = close.clip(stream.string[:], stream.start, stream.pos)
    return style
  }
  html(stream, self)
}

///|
impl @mode.ModeState for HtmlState with fn indent(self, text_after, line) {
  match (self.local_mode, self.local_state) {
    (Some(m), Some(ls)) if !@shared.closing_indent(text_after) =>
      if m.has_indent {
        ls.indent(text_after, line)
      } else {
        None
      }
    _ => self.html_state.indent(text_after, line)
  }
}

///|
impl @mode.ModeState for HtmlState with fn inner_mode(self) {
  match (self.local_mode, self.local_state) {
    (Some(m), Some(s)) => Some((m, s))
    _ => Some((self.conf.html_mode, self.html_state))
  }
}

///|
impl @mode.ModeState for HtmlState with fn get(self, key) {
  match key {
    "inTag" =>
      match self.routing.pending_tag() {
        Some(t) => Json::string(t)
        None => Json::null()
      }
    "localMode" =>
      match self.local_mode {
        Some(m) => { "name": Json::string(m.name) }
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
extern "js" fn to_regexp(v : @js.JsVal) -> @js.RegExp =
  #|(v) => v instanceof RegExp ? v : new RegExp(String(v))

///|
/// A regexp given in the mode options: a source string, an object with
/// `source` and `flags`, or a JavaScript RegExp passed by reference.
fn regexp_of_json(j : Json) -> @js.RegExp? {
  match j {
    String(s) => Some(re(s))
    Object(o) if o.get("source") is Some(String(src)) =>
      Some(
        re(
          src,
          flags=match o.get("flags") {
            Some(String(f)) => f
            _ => ""
          },
        ),
      )
    Null => None
    _ =>
      match @mode.foreign_value(j) {
        Some(v) => Some(to_regexp(v))
        None => None
      }
  }
}

///|
/// Create an HTML mode with embedded JavaScript and CSS.
pub fn htmlmixed_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let xml_opts : Map[String, Json] = { "htmlMode": Json::boolean(true) }
  for
    k in [
      "multilineTagIndentFactor", "multilineTagIndentPastTag", "allowMissingTagName",
    ] {
    match spec.get(k) {
      Some(v) => xml_opts[k] = v
      None => ()
    }
  }
  let html_mode = @mode.get_mode(
    config,
    @mode.ModeSpec::new("xml", options=xml_opts),
  )
  let tags : Map[String, Array[TagSpec]] = { "script": [], "style": [] }
  // Extra tags: {tag: [[attr, regexp, mode], ...]}, added in front of the
  // defaults like the original's `addTags`.
  match spec.get("tags") {
    Some(Object(config_tags)) =>
      for tag, add in config_tags {
        let to = match tags.get(tag) {
          Some(t) => t
          None => {
            let t = []
            tags[tag] = t
            t
          }
        }
        guard add is Array(add) else { continue }
        for i = add.length() - 1; i >= 0; i = i - 1 {
          match add[i] {
            Array([attr, pat, String(mode), ..]) =>
              to.insert(0, {
                attr: match attr {
                  String(a) if a != "" => Some(a)
                  _ => None
                },
                re: regexp_of_json(pat),
                mode,
              })
            _ => ()
          }
        }
      }
    _ => ()
  }
  // Extra script types: [{matches: regexp, mode: spec}].
  match spec.get("scriptTypes") {
    Some(Array(types)) =>
      for i = types.length() - 1; i >= 0; i = i - 1 {
        match types[i] {
          Object(o) =>
            match (o.get("matches"), o.get("mode")) {
              (Some(m), Some(String(mode))) =>
                tags["script"].insert(0, {
                  attr: Some("type"),
                  re: regexp_of_json(m),
                  mode,
                })
              _ => ()
            }
          _ => ()
        }
      }
    _ => ()
  }
  let conf : Conf = { config, html_mode, tags, }
  @mode.Mode::new(
    "htmlmixed",
    _ => {
      let st : HtmlState = {
        conf,
        close: None,
        routing: @shared.Routing::new(),
        local_mode: None,
        local_state: None,
        html_state: @mode.start_state(html_mode),
      }
      st
    },
    has_inner_mode=true,
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("htmlmixed", htmlmixed_mode)
  @mode.define_mime("text/html", @mode.ModeSpec::new("htmlmixed"))
}

///|
fn init {
  register()
}
