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
fn custom_tags(spec : @mode.ModeSpec) -> Map[String, Array[TagSpec]] {
  let tags : Map[String, Array[TagSpec]] = { "script": [], "style": [] }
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
            Array([attr, Null, String(mode), ..]) =>
              match attr {
                Null | String("") => to.insert(0, { mode, })
                _ => ()
              }
            _ => ()
          }
        }
      }
    _ => ()
  }
  tags
}
