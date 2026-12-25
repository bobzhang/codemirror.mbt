///|
struct Config {
  styles : Map[String, String]
  longest : Int32
  multiline : Bool
}

///|
#alias(new, pending_deprecated="Use `Config(...)` instead")
pub fn Config::Config(
  classes : Array[(String, String)],
  get : (String) -> Json?,
  multiline : Bool,
) -> Config {
  let styles : Map[String, String] = Map([])
  let mut longest = 0
  for entry in classes {
    let (name, style) = entry
    if get(name) is Some(Object(items)) {
      for word, _ in items {
        if !styles.contains(word) {
          styles[word] = style
          longest = longest.max(word.length())
        }
      }
    }
  }
  { styles, longest, multiline, }
}

///|
/// Parse a TTCN MIME definition. Invalid JSON and non-object definitions
/// return None, so a caller can use another vocabulary or report the input.
pub fn Config::from_mime(
  classes : Array[(String, String)],
  source : String,
) -> Config? {
  let spec = @json.parse(source) catch { _ => return None }
  guard spec is Object(options) else { return None }
  Some(
    Config::new(
      classes,
      key => options.get(key),
      options.get("multiLineStrings") is Some(True),
    ),
  )
}

///|
/// Read TTCN quoted literals, including the optional binary, hex or octet suffix.
/// The second result reports whether the quote continues on the next line.
pub fn Config::string_end(
  self : Config,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, Bool) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == q && !escaped {
      let end = if line.get(i + 1) is Some('b' | 'B' | 'h' | 'H' | 'o' | 'O') {
        i + 2
      } else {
        i + 1
      }
      return (end, false)
    }
    escaped = !escaped && c == '\\'
  }
  (line.length().max(pos), self.multiline || escaped)
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
pub fn Config::word_style(
  self : Config,
  line : String,
  start : Int32,
  end : Int32,
) -> String {
  let from = offset(line, start)
  let till = offset(line, end).max(from)
  if till - from <= self.longest {
    self.styles
    .get(line.unsafe_view(start=from, end=till).to_owned())
    .unwrap_or("variable")
  } else {
    "variable"
  }
}
