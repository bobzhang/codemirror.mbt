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
fn custom_tags(spec : @mode.ModeSpec) -> Map[String, Array[TagSpec]] {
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
  tags
}
