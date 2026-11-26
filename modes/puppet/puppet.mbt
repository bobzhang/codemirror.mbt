// Puppet mode (port of mode/puppet/puppet.js).

///|
using @js {type RegExp}

///|
let words : Map[String, String] = {
  let m = Map([])
  let define = (style : String, s : String) => {
    for w in @js.str_split(s, " ") {
      m[w] = style
    }
  }
  define("keyword", "class define site node include import inherits")
  define("keyword", "case if else in and elsif default or")
  define("atom", "false true running present absent file directory undef")
  define(
    "builtin",
    "action augeas burst chain computer cron destination dport exec " +
    "file filebucket group host icmp iniface interface jump k5login limit log_level " +
    "log_prefix macauthorization mailalias maillist mcx mount nagios_command " +
    "nagios_contact nagios_contactgroup nagios_host nagios_hostdependency " +
    "nagios_hostescalation nagios_hostextinfo nagios_hostgroup nagios_service " +
    "nagios_servicedependency nagios_serviceescalation nagios_serviceextinfo " +
    "nagios_servicegroup nagios_timeperiod name notify outiface package proto reject " +
    "resources router schedule scheduled_task selboolean selmodule service source " +
    "sport ssh_authorized_key sshkey stage state table tidy todest toports tosource " +
    "user vlan yumrepo zfs zone zpool",
  )
  m
}

///|
let variable_regex : RegExp = RegExp::new(
  "({)?([a-z][a-z0-9_]*)?((::[a-z][a-z0-9_]*)*::)?[a-zA-Z0-9_]+(})?",
)

///|
let word_re : RegExp = RegExp::new("[\\w]+")

///|
let attribute_re : RegExp = RegExp::new("(\\s+)?\\w+\\s+=>.*")

///|
let resource_re : RegExp = RegExp::new("(\\s+)?[\\w:_]+(\\s+)?{")

///|
let special_resource_re : RegExp = RegExp::new(
  "(\\s+)?[@]{1,2}[\\w:_]+(\\s+)?{",
)

///|
let def_name_re : RegExp = RegExp::new("(\\s+)?[\\w:_]+(\\s+)?")

///|
let def_open_re : RegExp = RegExp::new("\\s+{")

///|
let include_re : RegExp = RegExp::new("(\\s+)?\\S+(\\s+)?")

///|
let function_re : RegExp = RegExp::new("(\\s+)?\\w+\\(")

///|
let attr_name_re : RegExp = RegExp::new("(\\s+)?\\w+")

///|
let definition_re : RegExp = RegExp::new("\\s+\\S+\\s+{")

///|
let reference_re : RegExp = RegExp::new("(^|\\s+)[A-Z][\\w:_]+")

///|
let resource_name_re : RegExp = RegExp::new("(\\s+)?[\\w:_]+")

///|
let at_re : RegExp = RegExp::new("(\\s+)?[@]{1,2}")

///|
let regex_re : RegExp = RegExp::new("^[^\\/]*\\/")

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let digits_re : RegExp = RegExp::new("[0-9]+")

///|
let rest_re : RegExp = RegExp::new("[\\w-]")

///|
priv struct PuppetState {
  mut in_definition : Bool
  mut in_include : Bool
  mut continue_string : Bool
  /// The open quote (false in the original until a string is seen).
  mut pending : String?
}

///|
fn token_string(stream : @mode.StringStream, state : PuppetState) -> String? {
  let mut current = None
  let mut prev = None
  let mut found_var = false
  while !stream.eol() {
    current = stream.next()
    if current == state.pending {
      break
    }
    if current == Some("$") && prev != Some("\\") && state.pending == Some("\"") {
      found_var = true
      break
    }
    prev = current
  }
  if found_var {
    stream.back_up(1)
  }
  state.continue_string = !(current is Some(_) && current == state.pending)
  Some("string")
}

///|
fn tokenize(stream : @mode.StringStream, state : PuppetState) -> String? {
  // Matches one whole word
  let word = match stream.match_re(word_re, consume=false) {
    Some(m) => Some(m.text())
    None => None
  }
  // Matches attributes (i.e. ensure => present ; 'ensure' would be matched)
  let attribute = stream.matches(attribute_re, consume=false)
  // Matches non-builtin resource declarations
  let resource = stream.matches(resource_re, consume=false)
  // Matches virtual and exported resources (i.e. @@user { ; and the like)
  let special_resource = stream.matches(special_resource_re, consume=false)
  // Finally advance the stream
  let ch = stream.next().unwrap_or("")
  // Have we found a variable?
  if ch == "$" {
    if stream.matches(variable_regex) {
      // If so, and its in a string, assign it a different color
      return Some(if state.continue_string { "variable-2" } else { "variable" })
    }
    // Otherwise return an invalid variable
    return Some("error")
  }
  // Should we still be looking for the end of a string?
  if state.continue_string {
    stream.back_up(1)
    return token_string(stream, state)
  }
  // Are we in a definition (class, node, define)?
  if state.in_definition {
    if stream.matches(def_name_re) {
      return Some("def")
    }
    // Match the rest it the next time around
    ignore(stream.match_re(def_open_re))
    state.in_definition = false
  }
  // Are we in an 'include' statement?
  if state.in_include {
    // Match and return the included class
    ignore(stream.match_re(include_re))
    state.in_include = false
    return Some("def")
  }
  // Do we just have a function on our hands?
  if stream.matches(function_re) {
    stream.back_up(1)
    return Some("def")
  }
  // Have we matched the prior attribute regex?
  if attribute {
    ignore(stream.match_re(attr_name_re))
    return Some("tag")
  }
  // Do we have Puppet specific words?
  match word {
    Some(w) if words.contains(w) => {
      // Negates the initial next()
      stream.back_up(1)
      ignore(stream.match_re(word_re))
      if stream.matches(definition_re, consume=false) {
        state.in_definition = true
      }
      if w == "include" {
        state.in_include = true
      }
      return words.get(w)
    }
    _ => ()
  }
  // Is there a match on a reference?
  if reference_re.matches(word.unwrap_or("null")) {
    stream.back_up(1)
    ignore(stream.match_re(reference_re))
    return Some("def")
  }
  // Have we matched the prior resource regex?
  if resource {
    ignore(stream.match_re(resource_name_re))
    return Some("def")
  }
  // Have we matched the prior special_resource regex?
  if special_resource {
    ignore(stream.match_re(at_re))
    return Some("special")
  }
  // Match all the comments. All of them.
  if ch == "#" {
    stream.skip_to_end()
    return Some("comment")
  }
  // Have we found a string?
  if ch == "'" || ch == "\"" {
    state.pending = Some(ch)
    return token_string(stream, state)
  }
  // Match all the brackets
  if ch == "{" || ch == "}" {
    return Some("bracket")
  }
  // Match characters that we are going to assume are trying to be regex
  if ch == "/" {
    ignore(stream.match_re(regex_re))
    return Some("variable-3")
  }
  // Match all the numbers
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(digits_re))
    return Some("number")
  }
  // Match the '=' and '=>' operators
  if ch == "=" {
    if stream.peek() == Some(">") {
      ignore(stream.next())
    }
    return Some("operator")
  }
  // Keep advancing through all the rest
  ignore(stream.eat_while_re(rest_re))
  None
}

///|
impl @mode.ModeState for PuppetState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PuppetState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  tokenize(stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("puppet", (_, _) => {
    @mode.Mode::new("puppet", _ => {
      let st : PuppetState = {
        in_definition: false,
        in_include: false,
        continue_string: false,
        pending: None,
      }
      st
    })
  })
  @mode.define_mime("text/x-puppet", @mode.ModeSpec::new("puppet"))
}

///|
fn init {
  register()
}
