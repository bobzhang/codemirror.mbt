// mscgen / xu / msgenny mode (port of mode/mscgen/mscgen.js).

///|
using @js {type RegExp}

///|
fn word_regexp_boundary(words : Array[String]) -> RegExp {
  RegExp::new("^\\b(?:" + words.join("|") + ")\\b", flags="i")
}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^(?:" + words.join("|") + ")", flags="i")
}

///|
priv struct Language {
  keywords : RegExp?
  options : RegExp
  constants : RegExp?
  attributes : RegExp?
  brackets : RegExp
  arcs_words : RegExp
  arcs_others : RegExp
  single_comment : RegExp
  operators : RegExp?
  /// Stored on the language table in the original, so shared by all
  /// editors using the language.
  in_attribute_list : Ref[Bool]
}

///|
let arcs_others : Array[String] = [
  "\\|\\|\\|", "\\.\\.\\.", "---", "--", "<->", "==", "<<=>>", "<=>", "\\.\\.", "<<>>",
  "::", "<:>", "->", "=>>", "=>", ">>", ":>", "<-", "<<=", "<=", "<<", "<:", "x-",
  "-x",
]

///|
let mscgen_attributes : Array[String] = [
  "label", "idurl", "id", "url", "linecolor", "linecolour", "textcolor", "textcolour",
  "textbgcolor", "textbgcolour", "arclinecolor", "arclinecolour", "arctextcolor",
  "arctextcolour", "arctextbgcolor", "arctextbgcolour", "arcskip",
]

///|
let xu_arcs_words : Array[String] = [
  "note", "abox", "rbox", "box", "alt", "else", "opt", "break", "par", "seq", "strict",
  "neg", "critical", "ignore", "consider", "assert", "loop", "ref", "exc",
]

///|
let languages : Map[String, Language] = {
  let xu_attributes = mscgen_attributes.copy()
  xu_attributes.append(["title", "deactivate", "activate", "activation"])
  let xu_options = [
    "hscale", "width", "arcgradient", "wordwraparcs", "wordwrapentities", "watermark",
  ]
  let common = (
    word_regexp(["\\{", "\\}"]),
    word_regexp(arcs_others),
    word_regexp(["//", "#"]),
    word_regexp(["="]),
  )
  let (brackets, others, single_comment, operators) = common
  {
    "mscgen": {
      keywords: Some(word_regexp_boundary(["msc"])),
      options: word_regexp_boundary([
        "hscale", "width", "arcgradient", "wordwraparcs",
      ]),
      constants: Some(word_regexp(["true", "false", "on", "off"])),
      attributes: Some(word_regexp_boundary(mscgen_attributes)),
      brackets,
      arcs_words: word_regexp_boundary(["note", "abox", "rbox", "box"]),
      arcs_others: others,
      single_comment,
      operators: Some(operators),
      in_attribute_list: { val: false, },
    },
    "xu": {
      keywords: Some(word_regexp_boundary(["msc", "xu"])),
      options: word_regexp_boundary(xu_options),
      constants: Some(word_regexp(["true", "false", "on", "off", "auto"])),
      attributes: Some(word_regexp_boundary(xu_attributes)),
      brackets,
      arcs_words: word_regexp_boundary(xu_arcs_words),
      arcs_others: others,
      single_comment,
      operators: Some(operators),
      in_attribute_list: { val: false, },
    },
    "msgenny": {
      keywords: None,
      options: word_regexp_boundary(xu_options),
      constants: Some(word_regexp(["true", "false", "on", "off", "auto"])),
      attributes: None,
      brackets,
      arcs_words: word_regexp_boundary(xu_arcs_words),
      arcs_others: others,
      single_comment,
      operators: Some(operators),
      in_attribute_list: { val: false, },
    },
  }
}

///|
let comment_start_re : RegExp = RegExp::new("\\/\\*[^\\*\\/]*")

///|
let comment_end_re : RegExp = RegExp::new("[^\\*\\/]*\\*\\/")

///|
let string_start_re : RegExp = RegExp::new("\\\"(\\\\\\\"|[^\\\"])*")

///|
let string_end_re : RegExp = RegExp::new("[^\\\"]*\\\"")

///|
priv struct MscState {
  lang : Language
  mut in_comment : Bool
  mut in_string : Bool
}

///|
impl @mode.ModeState for MscState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MscState with fn token(self, stream) {
  let state = self
  let conf = self.lang
  if stream.matches(conf.brackets) {
    return Some("bracket")
  }
  // comments
  if !state.in_comment {
    if stream.matches(comment_start_re) {
      state.in_comment = true
      return Some("comment")
    }
    if stream.matches(conf.single_comment) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if state.in_comment {
    if stream.matches(comment_end_re) {
      state.in_comment = false
    } else {
      stream.skip_to_end()
    }
    return Some("comment")
  }
  // strings
  if !state.in_string && stream.matches(string_start_re) {
    state.in_string = true
    return Some("string")
  }
  if state.in_string {
    if stream.matches(string_end_re) {
      state.in_string = false
    } else {
      stream.skip_to_end()
    }
    return Some("string")
  }
  // keywords & operators
  if conf.keywords is Some(k) && stream.matches(k) {
    return Some("keyword")
  }
  if stream.matches(conf.options) {
    return Some("keyword")
  }
  if stream.matches(conf.arcs_words) {
    return Some("keyword")
  }
  if stream.matches(conf.arcs_others) {
    return Some("keyword")
  }
  if conf.operators is Some(o) && stream.matches(o) {
    return Some("operator")
  }
  if conf.constants is Some(c) && stream.matches(c) {
    return Some("variable")
  }
  // attribute lists
  if !conf.in_attribute_list.val &&
    conf.attributes is Some(_) &&
    stream.match_str("[", case_insensitive=true) {
    conf.in_attribute_list.val = true
    return Some("bracket")
  }
  if conf.in_attribute_list.val {
    if conf.attributes is Some(a) && stream.matches(a) {
      return Some("attribute")
    }
    if stream.match_str("]", case_insensitive=true) {
      conf.in_attribute_list.val = false
      return Some("bracket")
    }
  }
  ignore(stream.next())
  Some("base")
}

///|
pub fn mscgen_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let name = match spec.get_string("language") {
    Some(l) if l != "" => l
    _ => "mscgen"
  }
  let lang = languages.get(name).unwrap_or(languages["mscgen"])
  @mode.Mode::new(
    "mscgen",
    _ => {
      let st : MscState = { lang, in_comment: false, in_string: false, }
      st
    },
    line_comment="#",
    block_comment_start="/*",
    block_comment_end="*/",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mscgen", mscgen_mode)
  @mode.define_mime("text/x-mscgen", @mode.ModeSpec::new("mscgen"))
  @mode.define_mime("text/x-xu", {
    name: "mscgen",
    options: { "language": Json::string("xu") },
  })
  @mode.define_mime("text/x-msgenny", {
    name: "mscgen",
    options: { "language": Json::string("msgenny") },
  })
}

///|
fn init {
  register()
}
