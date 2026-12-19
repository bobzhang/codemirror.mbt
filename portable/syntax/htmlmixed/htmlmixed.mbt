///|
/// HTML with the content of `script` and `style` elements highlighted as
/// JavaScript and CSS, as CodeMirror's `htmlmixed` mode does.
///
/// The HTML is `@xml.mode(html=true)`. `resolve` finds the embedded
/// languages by name when an element first needs them; a name it does not
/// know leaves the content plain. `tags` and `language` replace the
/// elements and the table that choose the content's language (see
/// `@xml.Content`): `vue` adds `template` and its own languages this way.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
  tags~ : ReadOnlyArray[String] = ["script", "style"],
  language~ : (String, String) -> String? = language,
) -> @syntax.Mode[@xml.State] {
  let html = @xml.mode(
    html=true,
    content=@xml.Content::new(tags~, language~, resolve~),
  )
  @syntax.Mode::new(
    "htmlmixed",
    initial=html.initial,
    lookahead=html.lookahead,
    tokenize_line=html.tokenize_line,
  )
}

///|
/// The language of a `script` or `style` element's content, from its name
/// and the text of its start tag after the name, by CodeMirror's table:
///
/// - `script` is JavaScript when its `lang` contains `javascript` or
///   `babel`, or its `type` is empty, `module` or a JavaScript MIME type;
///   any other `type` makes it plain text.
/// - `style` is CSS when its `lang` is `css`, or its `type` is empty or a
///   CSS MIME type; any other `type` makes it plain text.
///
/// Any other element is plain text.
pub fn language(name : String, attributes : String) -> String? {
  match name {
    "script" => {
      let lang = attribute(attributes, "lang").to_lower()
      if lang.contains("javascript") || lang.contains("babel") {
        return Some("javascript")
      }
      match attribute(attributes, "type").to_lower() {
        ""
        | "module"
        | "text/javascript"
        | "text/x-javascript"
        | "text/ecmascript"
        | "text/x-ecmascript"
        | "application/javascript"
        | "application/x-javascript"
        | "application/ecmascript"
        | "application/x-ecmascript" => Some("javascript")
        _ => None
      }
    }
    "style" => {
      if attribute(attributes, "lang").to_lower() == "css" {
        return Some("css")
      }
      match attribute(attributes, "type").to_lower() {
        ""
        | "stylesheet"
        | "x-stylesheet"
        | "text/stylesheet"
        | "text/x-stylesheet"
        | "css"
        | "x-css"
        | "text/css"
        | "text/x-css" => Some("css")
        _ => None
      }
    }
    _ => None
  }
}

///|
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\n' | '\r' | '\u{b}' | '\u{c}' | 0xa0 | 0xfeff)
}

///|
/// The value of attribute `name` in `attributes`, the text of a start tag
/// after its name, as CodeMirror reads it: the first `name` after a space,
/// then `=` with optional spaces around it, then a value in matching quotes,
/// trimmed. An unquoted or unterminated value reads as empty, and so does
/// a missing attribute. Names are case-sensitive.
pub fn attribute(attributes : StringView, name : String) -> String {
  let text = attributes
  let n = text.length()
  for i in 0..<n {
    guard is_space(text[i]) && text[i + 1:].has_prefix(name) else { continue }
    let mut j = i + 1 + name.length()
    while j < n && is_space(text[j]) {
      j += 1
    }
    guard j < n && text[j] == '=' else { continue }
    j += 1
    while j < n && is_space(text[j]) {
      j += 1
    }
    guard j < n && text[j] is ('"' | '\'') else { return "" }
    let quote = text[j]
    let mut end = j + 1
    while end < n && text[end] != quote {
      end += 1
    }
    guard end < n else { return "" }
    let mut from = j + 1
    while from < end && is_space(text[from]) {
      from += 1
    }
    while end > from && is_space(text[end - 1]) {
      end -= 1
    }
    return text[from:end].to_owned()
  }
  ""
}
