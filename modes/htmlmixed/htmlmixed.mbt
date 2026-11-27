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
fn default_tags() -> Map[String, Array[TagSpec]] {
  {
    "script": [
      {
        attr: Some("lang"),
        re: Some(re("(javascript|babel)", flags="i")),
        mode: "javascript",
      },
      {
        attr: Some("type"),
        re: Some(
          re(
            "^(?:text|application)\\/(?:x-)?(?:java|ecma)script$|^module$|^$",
            flags="i",
          ),
        ),
        mode: "javascript",
      },
      { attr: Some("type"), re: Some(re(".")), mode: "text/plain", },
      { attr: None, re: None, mode: "javascript", },
    ],
    "style": [
      { attr: Some("lang"), re: Some(re("^css$", flags="i")), mode: "css", },
      {
        attr: Some("type"),
        re: Some(re("^(text\\/)?(x-)?(stylesheet|css)$", flags="i")),
        mode: "css",
      },
      { attr: Some("type"), re: Some(re(".")), mode: "text/plain", },
      { attr: None, re: None, mode: "css", },
    ],
  }
}

///|
let open_close_re : @js.RegExp = re("<\\/?$")

///|
fn maybe_backup(
  stream : @mode.StringStream,
  pat : @js.RegExp,
  style : String?,
) -> String? {
  let cur = stream.current()
  let close = pat.search(cur)
  if close > -1 {
    stream.back_up(cur.length() - close)
  } else if open_close_re.matches(cur) {
    stream.back_up(cur.length())
    if !stream.matches(pat, consume=false) {
      ignore(stream.match_str(cur))
    }
  }
  style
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
priv enum Tok {
  Html
  Local(@js.RegExp, @js.RegExp)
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
  mut token : Tok
  mut in_tag : String?
  mut local_mode : @mode.Mode?
  mut local_state : &@mode.ModeState?
  html_state : &@mode.ModeState
}

///|
let tag_re : @js.RegExp = re("\\btag\\b")

///|
let tag_chars_re : @js.RegExp = re("[<>\\s\\/]")

///|
let tag_end_re : @js.RegExp = re(">$")

///|
let in_tag_re : @js.RegExp = re("^([\\S]+) (.*)")

///|
fn html(stream : @mode.StringStream, st : HtmlState) -> String? {
  let conf = st.conf
  let style = st.html_state.token(stream)
  let tag = match style {
    Some(s) => tag_re.matches(s)
    None => false
  }
  let tag_name = match st.html_state.get("tagName") {
    String(t) => Some(@js.to_lower(t))
    _ => None
  }
  if tag &&
    !tag_chars_re.matches(stream.current()) &&
    (match tag_name {
      Some(t) => t != "" && conf.tags.contains(t)
      None => false
    }) {
    st.in_tag = Some(tag_name.unwrap() + " ")
  } else if st.in_tag is Some(it) && tag && tag_end_re.matches(stream.current()) {
    let m = in_tag_re.exec(it).unwrap()
    st.in_tag = None
    let name = m.group(1).unwrap_or("")
    let mode_spec = if stream.current() == ">" {
      find_matching_mode(
        conf.tags.get(name).unwrap_or([]),
        m.group(2).unwrap_or(""),
      )
    } else {
      None
    }
    let mode = @mode.get_mode(
      conf.config,
      @mode.ModeSpec::new(mode_spec.unwrap_or("null")),
    )
    st.token = Local(get_tag_regexp(name, true), get_tag_regexp(name, false))
    st.local_mode = Some(mode)
    st.local_state = Some(
      @mode.start_state(mode, base=st.html_state.indent("", "").unwrap_or(0)),
    )
  } else if st.in_tag is Some(it) {
    st.in_tag = Some(
      it + stream.current() + (if stream.eol() { " " } else { "" }),
    )
  }
  style
}

///|
impl @mode.ModeState for HtmlState with fn copy(self) {
  {
    ..self,
    local_state: self.local_state.map(s => s.copy()),
    html_state: self.html_state.copy(),
  }
}

///|
impl @mode.ModeState for HtmlState with fn token(self, stream) {
  match self.token {
    Html => html(stream, self)
    Local(end_tag_a, end_tag) => {
      if stream.matches(end_tag_a, consume=false) {
        self.token = Html
        self.local_state = None
        self.local_mode = None
        return None
      }
      maybe_backup(stream, end_tag, self.local_state.unwrap().token(stream))
    }
  }
}

///|
let close_tag_after_re : @js.RegExp = re("^\\s*<\\/")

///|
impl @mode.ModeState for HtmlState with fn indent(self, text_after, line) {
  match (self.local_mode, self.local_state) {
    (Some(m), Some(ls)) if !close_tag_after_re.matches(text_after) =>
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
      match self.in_tag {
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
  let tags = default_tags()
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
        token: Html,
        in_tag: None,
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
