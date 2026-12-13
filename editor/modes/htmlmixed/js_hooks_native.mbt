///|
priv struct TagSpec {
  mode : String
}

///|
fn find_matching_mode(tag_info : Array[TagSpec], _tag_text : String) -> String? {
  tag_info.get(0).map(s => s.mode)
}

///|
fn closing_for(name : String) -> @shared.Closing {
  @shared.Closing::named(name)
}

///|
/// Whether `pat` specifies a regular expression in JSON options (and therefore
/// requires the JavaScript backend to evaluate).
fn needs_regexp(pat : Json) -> Bool {
  match pat {
    String(_) => true
    Object(o) => o.get("source") is Some(String(_))
    _ => false
  }
}

///|
fn custom_tags(spec : @mode.ModeSpec) -> Map[String, Array[TagSpec]] {
  let tags : Map[String, Array[TagSpec]] = { "script": [], "style": [] }
  // Keep every unconditional rule, matching the JavaScript path where either a
  // missing/empty/non-string attribute or a non-regexp pattern always matches.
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
            Array([attr, pat, String(mode), ..]) => {
              let has_attr = attr is String(a) && a != ""
              if !has_attr || !needs_regexp(pat) {
                to.insert(0, { mode, })
              }
            }
            _ => ()
          }
        }
      }
    _ => ()
  }
  match spec.get("scriptTypes") {
    Some(Array(types)) =>
      for i = types.length() - 1; i >= 0; i = i - 1 {
        match types[i] {
          Object(o) =>
            match (o.get("matches"), o.get("mode")) {
              (Some(m), Some(String(mode))) if !needs_regexp(m) =>
                tags["script"].insert(0, { mode, })
              _ => ()
            }
          _ => ()
        }
      }
    _ => ()
  }
  tags
}
