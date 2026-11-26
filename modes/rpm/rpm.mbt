// RPM changes and spec file modes (port of mode/rpm/rpm.js).

///|
using @js {type RegExp}

///|
let header_separator : RegExp = RegExp::new("^-+$")

///|
let header_line : RegExp = RegExp::new(
  "^(Mon|Tue|Wed|Thu|Fri|Sat|Sun) (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)  ?\\d{1,2} \\d{2}:\\d{2}(:\\d{2})? [A-Z]{3,4} \\d{4} - ",
)

///|
let simple_email : RegExp = RegExp::new("^[\\w+.-]+@[\\w.-]+")

///|
fn changes_token(stream : @mode.StringStream) -> String? {
  if stream.sol() {
    if stream.matches(header_separator) || stream.matches(header_line) {
      return Some("tag")
    }
  }
  if stream.matches(simple_email) {
    return Some("string")
  }
  ignore(stream.next())
  None
}

///|
let arch : RegExp = RegExp::new(
  "^(i386|i586|i686|x86_64|ppc64le|ppc64|ppc|ia64|s390x|s390|sparc64|sparcv9|sparc|noarch|alphaev6|alpha|hppa|mipsel)",
)

///|
let preamble : RegExp = RegExp::new("^[a-zA-Z0-9()]+:")

///|
let section : RegExp = RegExp::new(
  "^%(debug_package|package|description|prep|build|install|files|clean|changelog|preinstall|preun|postinstall|postun|pretrans|posttrans|pre|post|triggerin|triggerun|verifyscript|check|triggerpostun|triggerprein|trigger)",
)

///|
let control_flow_complex : RegExp = RegExp::new("^%(ifnarch|ifarch|if)")

///|
let control_flow_simple : RegExp = RegExp::new("^%(else|endif)")

///|
let operators : RegExp = RegExp::new(
  "^(\\!|\\?|\\<\\=|\\<|\\>\\=|\\>|\\=\\=|\\&\\&|\\|\\|)",
)

///|
let var_re : RegExp = RegExp::new("^\\$\\w+")

///|
let var_brace_re : RegExp = RegExp::new("^\\$\\{\\w+\\}")

///|
let digits_paren_re : RegExp = RegExp::new("^(\\d+)")

///|
let macro_re : RegExp = RegExp::new("^%[\\w]+")

///|
let digits_re : RegExp = RegExp::new("^\\d+")

///|
let cond_macro_re : RegExp = RegExp::new("^%\\{\\??[\\w \\-\\:\\!]+\\}")

///|
priv struct SpecState {
  mut control_flow : Bool
  mut macro_parameters : Bool
}

///|
impl @mode.ModeState for SpecState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SpecState with fn token(self, stream) {
  let state = self
  if stream.peek() == Some("#") {
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.sol() {
    if stream.matches(preamble) {
      return Some("header")
    }
    if stream.matches(section) {
      return Some("atom")
    }
  }
  // Variables like '$RPM_BUILD_ROOT' or '${RPM_BUILD_ROOT}'
  if stream.matches(var_re) || stream.matches(var_brace_re) {
    return Some("def")
  }
  if stream.matches(control_flow_simple) {
    return Some("keyword")
  }
  if stream.matches(control_flow_complex) {
    state.control_flow = true
    return Some("keyword")
  }
  if state.control_flow {
    if stream.matches(operators) {
      return Some("operator")
    }
    if stream.matches(digits_paren_re) {
      return Some("number")
    }
    if stream.eol() {
      state.control_flow = false
    }
  }
  if stream.matches(arch) {
    if stream.eol() {
      state.control_flow = false
    }
    return Some("number")
  }
  // Macros like '%make_install' or '%attr(0775,root,root)'
  if stream.matches(macro_re) {
    if stream.match_str("(") {
      state.macro_parameters = true
    }
    return Some("keyword")
  }
  if state.macro_parameters {
    if stream.matches(digits_re) {
      return Some("number")
    }
    if stream.match_str(")") {
      state.macro_parameters = false
      return Some("keyword")
    }
  }
  // Macros like '%{defined fedora}'
  if stream.matches(cond_macro_re) {
    if stream.eol() {
      state.control_flow = false
    }
    return Some("def")
  }
  ignore(stream.next())
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rpm-changes", (_, _) => {
    @mode.Mode::stateless("rpm-changes", changes_token)
  })
  @mode.define_mime("text/x-rpm-changes", @mode.ModeSpec::new("rpm-changes"))
  @mode.define_mode("rpm-spec", (_, _) => {
    @mode.Mode::new("rpm-spec", _ => {
      let st : SpecState = { control_flow: false, macro_parameters: false, }
      st
    })
  })
  @mode.define_mime("text/x-rpm-spec", @mode.ModeSpec::new("rpm-spec"))
}

///|
fn init {
  register()
}
