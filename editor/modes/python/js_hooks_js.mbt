///|
fn regexp_matcher(re : @js.RegExp) -> @shared.Matcher {
  let flags = re.flags()
  let anchored = @js.RegExp::new(
    re.source(),
    flags=if flags.contains_code_unit('y') { flags } else { flags + "y" },
  )
  (line, pos) => {
    anchored.set_last_index(0)
    let tail = @js.str_slice(line, pos, line.length())
    match anchored.exec(tail) {
      Some(m) if m.index == 0 => Some(m.text().length())
      _ => None
    }
  }
}

///|
extern "js" fn is_regexp(value : @js.JsVal) -> Bool =
  #| value => {
  #|   try {
  #|     Object.getOwnPropertyDescriptor(RegExp.prototype, "source").get.call(value)
  #|     return true
  #|   } catch { return false }
  #| }

///|
fn pattern(spec : @mode.ModeSpec, key : String) -> @shared.Matcher? {
  match spec.get(key) {
    Some(String(s)) => Some(regexp_matcher(@js.RegExp::new(s)))
    Some(v) =>
      match @mode.foreign_value(v) {
        Some(raw) if is_regexp(raw) =>
          Some(regexp_matcher(@js.RegExp::from_jsval(raw)))
        _ => None
      }
    None => None
  }
}

///|
fn parse_version(s : String) -> Double {
  @js.parse_float(s)
}

///|
fn word_pattern(words : Array[String]) -> @shared.Matcher {
  regexp_matcher(@js.RegExp::new("^((" + words.join(")|(") + "))\\b"))
}
