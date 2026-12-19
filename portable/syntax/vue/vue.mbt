///|
/// Vue single-file components, as CodeMirror's `vue` mode: `htmlmixed`
/// whose `script`, `style` and `template` elements choose their language
/// with `lang` or `type` (see `language`).
///
/// A plain `template` is HTML with `{{ ... }}` interpolations as meta.
/// `resolve` finds the languages by name when an element first needs them;
/// a name it does not know leaves the element's content plain.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[@xml.State] {
  let html = @htmlmixed.mode(
    resolve=name => {
      if name == template_name {
        Some(template(resolve~).tokenizer())
      } else {
        resolve(name)
      }
    },
    tags=["script", "style", "template"],
    language~,
  )
  @syntax.Mode::new(
    "vue",
    initial=html.initial,
    lookahead=html.lookahead,
    tokenize_line=html.tokenize_line,
  )
}

///|
/// The name `language` gives a plain `template`'s content, which `mode`
/// highlights itself.
let template_name : String = "vue-template"

///|
/// The language of a `script`, `style` or `template` element's content in
/// a component, from its name and the text of its start tag after the name,
/// by CodeMirror's table, which comes before `@htmlmixed.language`'s:
///
/// - `script`: CoffeeScript when `lang` contains `coffee` or `type` is a
///   CoffeeScript MIME type; JavaScript for `lang="babel"`, `type` of
///   `text/babel` or `text/ecmascript-N`. Not in CodeMirror: `lang="ts"`
///   is TypeScript and `lang="tsx"` is TSX.
/// - `style`: Stylus, Sass, Less or SCSS by `lang` or `type`.
/// - `template`: Pug or Handlebars by `lang` or `type`, a whole component
///   for `lang="vue-template"`, and otherwise HTML with interpolations.
pub fn language(name : String, attributes : String) -> String? {
  let lang = @htmlmixed.attribute(attributes, "lang")
  let type_ = @htmlmixed.attribute(attributes, "type")
  let lower = lang.to_lower()
  match name {
    "script" => {
      if lang.contains("coffee") || is_coffee_type(type_) {
        return Some("coffeescript")
      }
      if lang == "babel" ||
        type_ == "text/babel" ||
        is_ecmascript_version(type_) {
        return Some("javascript")
      }
      match lang {
        "ts" | "typescript" => return Some("typescript")
        "tsx" => return Some("tsx")
        _ => ()
      }
    }
    "style" =>
      match lower {
        "stylus" | "sass" | "less" | "scss" => return Some(lower)
        _ => {
          let type_ = type_.to_lower()
          if style_type(type_, "styl") || style_type(type_, "stylus") {
            return Some("stylus")
          }
          if type_.has_prefix("text/sass") {
            return Some("sass")
          }
          if style_type(type_, "scss") {
            return Some("scss")
          }
          if style_type(type_, "less") {
            return Some("less")
          }
        }
      }
    "template" => {
      let type_ = type_.to_lower()
      return match lower {
        "vue-template" => Some("vue")
        "pug" => Some("pug")
        "handlebars" => Some("handlebars")
        _ =>
          if style_type(type_, "pug") {
            Some("pug")
          } else if type_ == "text/x-handlebars-template" {
            Some("handlebars")
          } else {
            Some(template_name)
          }
      }
    }
    _ => ()
  }
  @htmlmixed.language(name, attributes)
}

///|
/// `^(?:text|application)\/(?:x-)?coffee(?:script)?$`.
fn is_coffee_type(t : String) -> Bool {
  let rest = if t.has_prefix("text/") {
    t[5:]
  } else if t.has_prefix("application/") {
    t[12:]
  } else {
    return false
  }
  let rest = if rest.has_prefix("x-") { rest[2:] } else { rest }
  rest is ("coffee" | "coffeescript")
}

///|
/// `^text\/ecmascript-\d+$`.
fn is_ecmascript_version(t : String) -> Bool {
  guard t.has_prefix("text/ecmascript-") && t.length() > 16 else {
    return false
  }
  for c in t[16:].code_units() {
    guard c is ('0'..<='9') else { return false }
  }
  true
}

///|
/// `^(text\/)?(x-)?name$` on a lowercase type.
fn style_type(t : String, name : String) -> Bool {
  let rest = if t.has_prefix("text/") { t[5:] } else { t[:] }
  let rest = if rest.has_prefix("x-") { rest[2:] } else { rest }
  rest == name
}

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
/// A plain `template`'s content: `htmlmixed` with each `{{ ... }}` on one
/// line as meta, laid over the HTML as CodeMirror's overlay does: the HTML
/// sees the whole line, and an interpolation takes the place of the HTML's
/// tokens where it lies.
fn template(
  resolve~ : (String) -> @syntax.Tokenizer?,
) -> @syntax.Mode[@syntax.TokenizerState] {
  let html = @htmlmixed.mode(resolve~).tokenizer()
  // A line with interpolations has its HTML tokens written to a sink of
  // this mode's own, made once, which reads ahead as far as the host's sink
  // for the line, `host`, may; and then copied around the interpolations.
  let host : Ref[@syntax.TokenSink?] = { val: None, }
  let own = @syntax.TokenSink::new(Repair, next_line=k => {
    match host.val {
      Some(sink) if k <= sink.lookahead() => sink.next_line(k)
      _ => None
    }
  })
  @syntax.Mode::new(
    template_name,
    initial=html.initial,
    lookahead=html.lookahead,
    tokenize_line=(text, state, sink) => {
      let (first, first_end) = interpolation(text, 0)
      // `host` is set while `own` is in use: the HTML cannot embed this
      // mode, but a fresh sink keeps a nested line safe all the same.
      guard first >= 0 else { return sink.embed(0, html, text, state) }
      let own = if host.val is None {
        own.clear()
        own
      } else {
        @syntax.TokenSink::new(Repair, next_line=k => {
          if k <= sink.lookahead() {
            sink.next_line(k)
          } else {
            None
          }
        })
      }
      let outer = host.val
      host.val = Some(sink)
      let next = html.tokenize_line(text, state, own)
      host.val = outer
      let mut start = first
      let mut end = first_end
      // The end of the last interpolation written, which hides the HTML's
      // tokens under it.
      let mut covered = 0
      for token in own.tokens() {
        let mut from = if token.start > covered { token.start } else { covered }
        while from < token.end {
          while start >= 0 && start <= from {
            sink.push(start, end, meta)
            covered = end
            from = if end > from { end } else { from }
            let (next_start, next_end) = interpolation(text, end)
            start = next_start
            end = next_end
          }
          if from >= token.end {
            break
          }
          let to = if start >= 0 && start < token.end {
            start
          } else {
            token.end
          }
          sink.push(from, to, token.tag)
          from = to
        }
      }
      while start >= 0 {
        sink.push(start, end, meta)
        let (next_start, next_end) = interpolation(text, end)
        start = next_start
        end = next_end
      }
      next
    },
  )
}

///|
/// The first one-line `{{ ... }}` at or after `from`, as its start and end,
/// or `(-1, -1)`.
fn interpolation(text : StringView, from : Int32) -> (Int32, Int32) {
  let n = text.length()
  let mut i = from
  while i + 1 < n {
    // Code units, not `text[i:]`: a slice from the second half of a
    // character would start at the next character.
    if text[i] == '{' && text[i + 1] == '{' {
      // With no `}}` after this `{{`, there is none after a later one.
      guard text[i + 2:].find("}}") is Some(close) else { return (-1, -1) }
      return (i, i + 2 + close + 2)
    }
    i += 1
  }
  (-1, -1)
}
