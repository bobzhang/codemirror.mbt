// Vue single-file component mode (port of mode/vue/vue.js).

///|
fn rx(source : String, flags~ : String = "") -> Json {
  { "source": Json::string(source), "flags": Json::string(flags) }
}

///|
fn entry(attr : String?, re : Json, mode : String) -> Json {
  [
    match attr {
      Some(a) => Json::string(a)
      None => Json::null()
    },
    re,
    Json::string(mode),
  ]
}

///|
/// The `tags` option given to htmlmixed (regexps as `{source, flags}`).
pub fn tag_options() -> Json {
  {
    "script": [
      entry(Some("lang"), rx("coffee(script)?"), "coffeescript"),
      entry(
        Some("type"),
        rx("^(?:text|application)\\/(?:x-)?coffee(?:script)?$"),
        "coffeescript",
      ),
      entry(Some("lang"), rx("^babel$"), "javascript"),
      entry(Some("type"), rx("^text\\/babel$"), "javascript"),
      entry(Some("type"), rx("^text\\/ecmascript-\\d+$"), "javascript"),
    ],
    "style": [
      entry(Some("lang"), rx("^stylus$", flags="i"), "stylus"),
      entry(Some("lang"), rx("^sass$", flags="i"), "sass"),
      entry(Some("lang"), rx("^less$", flags="i"), "text/x-less"),
      entry(Some("lang"), rx("^scss$", flags="i"), "text/x-scss"),
      entry(Some("type"), rx("^(text\\/)?(x-)?styl(us)?$", flags="i"), "stylus"),
      entry(Some("type"), rx("^text\\/sass", flags="i"), "sass"),
      entry(Some("type"), rx("^(text\\/)?(x-)?scss$", flags="i"), "text/x-scss"),
      entry(Some("type"), rx("^(text\\/)?(x-)?less$", flags="i"), "text/x-less"),
    ],
    "template": [
      entry(Some("lang"), rx("^vue-template$", flags="i"), "vue"),
      entry(Some("lang"), rx("^pug$", flags="i"), "pug"),
      entry(Some("lang"), rx("^handlebars$", flags="i"), "handlebars"),
      entry(Some("type"), rx("^(text\\/)?(x-)?pug$", flags="i"), "pug"),
      entry(
        Some("type"),
        rx("^text\\/x-handlebars-template$", flags="i"),
        "handlebars",
      ),
      entry(None, Json::null(), "vue-template"),
    ],
  }
}

///|
fn at(line : String, pos : Int32, c : UInt16) -> Bool {
  line.get(pos) == Some(c) && line.get(pos + 1) == Some(c)
}

///|
/// Read a mustache expression using the host’s opening and closing delimiter searches.
pub fn read_mustache(
  line : String,
  pos : Int32,
  close : (Int32) -> Int32?,
  next_open : (Int32) -> Int32?,
) -> (Int32, String?) {
  let n = line.length()
  let from = if pos < 0 { (n + pos).max(0) } else { pos.min(n) }
  if at(line, from, '{') && close(from + 2) is Some(end) {
    return (pos + (end + 2 - from), Some("meta mustache"))
  }
  if pos < 0 {
    return (pos + 1, None)
  }
  if pos >= n {
    return (pos, None)
  }
  (next_open(pos + 1).unwrap_or(n), None)
}

///|
let line_terminators : FixedArray[String] = ["\r", "\n", "\u2028", "\u2029"]

///|
fn closing_braces(source : @tokenizer.Line, start : Int32) -> Int32? {
  guard source.find_literal("}}", start) is Some(end) else { return None }
  if end > start {
    for separator in line_terminators {
      if source.find_literal(separator, start) is Some(i) && i < end {
        return None
      }
    }
  }
  Some(end)
}

///|
priv struct Rule {
  attr : String?
  regex : @string.Regex?
  insensitive : Bool
  mode : String
}

///|
fn compile_rules() -> Map[String, Array[Rule]] {
  let rules = Map([])
  guard tag_options() is Object(tags) else { abort("invalid Vue tags") }
  for name, spec in tags {
    guard spec is Array(entries) else { abort("invalid Vue tag") }
    rules[name] = entries.map(entry => {
      match entry {
        Array([String(attr), Object(re), String(mode)]) => {
          guard re.get("source") is Some(String(source)) else {
            abort("invalid Vue attribute")
          }
          // These fixed rules use only ASCII literals. The registered JS forms
          // also escape slash for literal notation and use ASCII \d.
          let pattern = source
            .replace(old="\\/", new="/")
            .replace(old="\\d", new="[0-9]")
            .replace(old="(?:", new="(")
          {
            attr: Some(attr),
            regex: Some(try! @string.Regex(pattern)),
            insensitive: re.get("flags") is Some(String("i")),
            mode,
          }
        }
        Array([Null, Null, String(mode)]) =>
          { attr: None, regex: None, insensitive: false, mode, }
        _ => abort("invalid Vue tag rule")
      }
    })
  }
  rules
}

///|
let tag_rules : Map[String, Array[Rule]] = compile_rules()

///|
fn choose(rules : Array[Rule], attr : (String) -> String) -> String? {
  let mut lang : String? = None
  let mut type_ : String? = None
  for rule in rules {
    guard rule.attr is Some(name) && rule.regex is Some(regex) else {
      return Some(rule.mode)
    }
    let value = if name == "lang" {
      if lang is None {
        lang = Some(attr(name))
      }
      lang.unwrap()
    } else {
      if type_ is None {
        type_ = Some(attr(name))
      }
      type_.unwrap()
    }
    let value = if rule.insensitive { value.to_lower() } else { value }
    if regex.execute(value) is Some(_) {
      return Some(rule.mode)
    }
  }
  None
}

///|
fn template_mode(indent_unit : Int32) -> @htmlmixed.EmbeddedMode {
  let html = @htmlmixed.State::new(indent_unit~)
  @htmlmixed.EmbeddedMode::new(
    source => {
      let base = html.raw_line_reader(source)
      let close = from => closing_braces(source, from)
      let next_open = from => source.find_literal("{{", from)
      let mut base_pos = -1
      let mut overlay_pos = -1
      let mut base_style = None
      let mut overlay_style = None
      (start, pos) => {
        if base_pos.min(overlay_pos) < start {
          base_pos = start
          overlay_pos = start
        }
        if start == base_pos {
          let (end, style) = base(start, pos)
          base_pos = end
          base_style = style
        }
        if start == overlay_pos {
          let (end, style) = read_mustache(source.text, start, close, next_open)
          overlay_pos = end
          overlay_style = style
        }
        (
          base_pos.min(overlay_pos),
          match overlay_style {
            Some(_) => overlay_style
            None => base_style
          },
        )
      }
    },
    indent=(after, full) => html.indent(after, full_line?=full),
  )
}

///|
/// The current state of a Vue single-file component.
struct State {
  html : @htmlmixed.EmbeddedMode
}

///|
/// Configure an additional embedded reader, such as a Pug template.
/// Unrecognized Pug content is plain text until a reader is supplied.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  resolve_mode? : (String, Int32) -> @htmlmixed.EmbeddedMode?,
) -> State {
  fn vue() {
    let tags : Map[String, @htmlmixed.TagFactory] = Map([])
    for tag, rules in tag_rules {
      tags[tag] = (attr, base) => {
        guard choose(rules, attr) is Some(name) else { return None }
        if resolve_mode is Some(resolve) && resolve(name, base) is Some(child) {
          return Some(child)
        }
        let mode = match name {
          "vue" => vue()
          "vue-template" => template_mode(indent_unit)
          "javascript" => {
            let s = @javascript.State::new(indent_unit~, base~)
            @htmlmixed.EmbeddedMode::new(line => s.raw_line_reader(line), indent=(
              text,
              _,
            ) => s.indentation(text))
          }
          "coffeescript" => {
            let s = @coffeescript.State::new(indent_unit~, base~)
            @htmlmixed.EmbeddedMode::new(line => s.raw_line_reader(line), indent=(
              text,
              _,
            ) => Some(s.indent(text)))
          }
          "stylus" => {
            let s = @stylus.State::new(indent_unit~, base~)
            @htmlmixed.EmbeddedMode::new(line => s.raw_line_reader(line), indent=(
              text,
              full,
            ) => s.indent(text, line?=full))
          }
          "sass" => {
            let s = @sass.State::new(indent_unit~)
            @htmlmixed.EmbeddedMode::new(line => s.raw_line_reader(line), indent=(
              _,
              _,
            ) => s.indentation())
          }
          "text/x-scss" | "text/x-less" => {
            let s = @css.State::new(
              dialect=if name == "text/x-scss" { Scss } else { Less },
              indent_unit~,
              base~,
            )
            @htmlmixed.EmbeddedMode::new(line => s.raw_line_reader(line), indent=(
              text,
              _,
            ) => Some(s.indent(text)))
          }
          "handlebars" => @htmlmixed.EmbeddedMode::new(@handlebars.tag_reader())
          _ =>
            @htmlmixed.EmbeddedMode::new(line => {
              (_, _) => (line.text.length(), None)
            })
        }
        Some(mode)
      }
    }
    @htmlmixed.with_tags(tags, indent_unit~)
  }
  { html: vue(), }
}

///|
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  (self.html.indent)(after, full_line)
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let read = (self.html.read)(@tokenizer.Line::new(line, tab_size~))
  @lexer.spans_from_raw_tokens(line, read)
}

///|
pub fn tokenize(
  text : String,
  indent_unit~ : Int32 = 2,
  tab_size~ : Int32 = 8,
  resolve_mode? : (String, Int32) -> @htmlmixed.EmbeddedMode?,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(indent_unit~, resolve_mode?)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
