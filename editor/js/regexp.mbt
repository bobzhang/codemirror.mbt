// JavaScript regular expressions.

///|
#external
pub type RegExp

///|
pub extern "js" fn RegExp::new(source : String, flags~ : String = "") -> RegExp = "(s, f) => new RegExp(s, f)"

///|
pub extern "js" fn RegExp::matches(self : RegExp, s : String) -> Bool = "(r, s) => { r.lastIndex = 0; return r.test(s) }"

///|
pub extern "js" fn RegExp::source(self : RegExp) -> String = "(r) => r.source"

///|
pub extern "js" fn RegExp::flags(self : RegExp) -> String = "(r) => r.flags"

///|
pub extern "js" fn RegExp::global(self : RegExp) -> Bool = "(r) => r.global"

///|
pub extern "js" fn RegExp::ignore_case(self : RegExp) -> Bool = "(r) => r.ignoreCase"

///|
pub extern "js" fn RegExp::multiline(self : RegExp) -> Bool = "(r) => r.multiline"

///|
pub extern "js" fn RegExp::last_index(self : RegExp) -> Int32 = "(r) => r.lastIndex"

///|
pub extern "js" fn RegExp::set_last_index(self : RegExp, i : Int32) -> Unit = "(r, i) => { r.lastIndex = i }"

///|
extern "js" fn exec_raw(r : RegExp, s : String) -> JsVal = "(r, s) => r.exec(s)"

///|
extern "js" fn match_raw(s : String, r : RegExp) -> JsVal = "(s, r) => s.match(r)"

///|
/// The result of a regular expression match.
pub struct Match {
  /// Index of the match start in the searched string.
  index : Int32
  /// Group strings; index 0 is the whole match. Missing groups are None.
  groups : Array[String?]
  /// The input string.
  input : String
}

///|
fn match_of(m : JsVal, input : String) -> Match? {
  if m.is_nullish() {
    return None
  }
  let n = m.length()
  let groups = Array::makei(n, i => {
    let g = m.index(i)
    if g.is_nullish() {
      None
    } else {
      Some(g.as_string())
    }
  })
  Some({ index: m.get("index").as_int(), groups, input, })
}

///|
/// `regexp.exec(s)`, honouring `lastIndex` for global/sticky regexps.
pub fn RegExp::exec(self : RegExp, s : String) -> Match? {
  match_of(exec_raw(self, s), s)
}

///|
/// `s.match(regexp)` for a non-global regexp.
pub fn RegExp::match_str(self : RegExp, s : String) -> Match? {
  match_of(match_raw(s, self), s)
}

///|
/// The whole matched text.
pub fn Match::text(self : Match) -> String {
  self.groups[0].unwrap_or("")
}

///|
/// The group at index `i`, if it participated in the match.
pub fn Match::group(self : Match, i : Int32) -> String? {
  if i < self.groups.length() {
    self.groups[i]
  } else {
    None
  }
}

///|
pub extern "js" fn RegExp::search(self : RegExp, s : String) -> Int32 = "(r, s) => s.search(r)"

///|
extern "js" fn re_split_raw(r : RegExp, s : String) -> FixedArray[String] = "(r, s) => s.split(r)"

///|
pub fn RegExp::split(self : RegExp, s : String) -> Array[String] {
  Array::from_fixed_array(re_split_raw(self, s))
}

///|
pub extern "js" fn RegExp::replace(
  self : RegExp,
  s : String,
  rep : String,
) -> String = "(r, s, p) => s.replace(r, p)"

///|
pub extern "js" fn RegExp::replace_fn(
  self : RegExp,
  s : String,
  f : (String) -> String,
) -> String = "(r, s, f) => s.replace(r, (m) => f(m))"

///|
pub extern "js" fn RegExp::to_jsval(self : RegExp) -> JsVal = "(r) => r"

///|
pub extern "js" fn RegExp::from_jsval(v : JsVal) -> RegExp = "(r) => r"

///|
pub extern "js" fn JsVal::is_regexp(self : JsVal) -> Bool = "(x) => x instanceof RegExp"

///|
/// Escape a string for use inside a regexp source.
pub fn escape_regexp(s : String) -> String {
  RegExp::new("[\\-\\[\\]\\/\\{\\}\\(\\)\\*\\+\\?\\.\\\\\\^\\$\\|]", flags="g").replace(
    s, "\\$&",
  )
}

///|
pub extern "js" fn to_lower(s : String) -> String = "(s) => s.toLowerCase()"

///|
pub extern "js" fn to_upper(s : String) -> String = "(s) => s.toUpperCase()"

///|
pub extern "js" fn str_slice(s : String, start : Int32, end : Int32) -> String = "(s, a, b) => s.slice(a, b)"

///|
pub extern "js" fn str_index_of(
  s : String,
  sub : String,
  from : Int32,
) -> Int32 = "(s, sub, from) => s.indexOf(sub, from)"

///|
pub extern "js" fn str_last_index_of(
  s : String,
  sub : String,
  from : Int32,
) -> Int32 = "(s, sub, from) => s.lastIndexOf(sub, from)"

///|
pub extern "js" fn str_char_at(s : String, i : Int32) -> String = "(s, i) => s.charAt(i)"

///|
pub extern "js" fn str_code_at(s : String, i : Int32) -> Int32 = "(s, i) => { const c = s.charCodeAt(i); return c != c ? -1 : c }"

///|
pub extern "js" fn str_from_code(c : Int32) -> String = "(c) => String.fromCharCode(c)"

///|
extern "js" fn str_split_raw(s : String, sep : String) -> FixedArray[String] = "(s, sep) => s.split(sep)"

///|
pub fn str_split(s : String, sep : String) -> Array[String] {
  Array::from_fixed_array(str_split_raw(s, sep))
}

///|
pub extern "js" fn str_repeat(s : String, n : Int32) -> String = "(s, n) => s.repeat(n)"

///|
pub extern "js" fn str_trim(s : String) -> String = "(s) => s.trim()"

///|
pub extern "js" fn parse_float(s : String) -> Double = "(s) => parseFloat(s)"

///|
pub extern "js" fn parse_int(s : String, radix : Int32) -> Double = "(s, r) => parseInt(s, r)"

///|
pub extern "js" fn number_to_string(d : Double) -> String = "(d) => String(d)"

///|
pub extern "js" fn str_to_upper(s : String) -> String = "(s) => s.toUpperCase()"
