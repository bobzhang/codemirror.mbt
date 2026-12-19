///|
/// ASN.1 (X.680), with the GDMO and SNMP SMI words CodeMirror's mode knew,
/// as a `Mode[State]`.
///
/// Three tokens can continue past a line end: a character string (`"..."`,
/// where `""` is a quote), a block comment (`/* ... */`) and nothing else; a
/// `--` comment ends at the next `--` or at the line end, as the standard
/// says.
///
/// Reserved words are keywords, the built-in types are built-in types, and
/// values such as `TRUE`, `current` and `read-only` are built-in constants.
/// Other names follow the standard's case rule: a capitalized name is a type
/// reference and a lowercase one a value or field. The name before `::=` is
/// a declaration, and the name before `DEFINITIONS` is the module.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("asn1", initial=Code, tokenize_line~)
}

///|
/// The ASN.1 mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where a line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `"..."` character string.
  CString
  /// Inside a `/* ... */` comment.
  BlockComment
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// The tag of a word the language defines, or `None` for a reference.
fn word_tag(word : StringView) -> @syntax.Tag? {
  match word {
    // X.680 reserved words and the ones CodeMirror's mode listed.
    "ABSENT"
    | "ABSTRACT-SYNTAX"
    | "ALL"
    | "APPLICATION"
    | "AUTOMATIC"
    | "BEGIN"
    | "BY"
    | "CHARACTER"
    | "CHOICE"
    | "CLASS"
    | "COMPONENT"
    | "COMPONENTS"
    | "CONSTRAINED"
    | "CONTAINING"
    | "DEFAULT"
    | "DEFINITIONS"
    | "ENCODED"
    | "END"
    | "ENUMERATED"
    | "EXCEPT"
    | "EXPLICIT"
    | "EXPORTS"
    | "EXTENSIBILITY"
    | "FROM"
    | "IDENTIFIER"
    | "IMPLICIT"
    | "IMPLIED"
    | "IMPORTS"
    | "INCLUDES"
    | "INSTANCE"
    | "INTERSECTION"
    | "MAX"
    | "MIN"
    | "OF"
    | "OPTIONAL"
    | "PATTERN"
    | "PDV"
    | "PRESENT"
    | "PRIVATE"
    | "SEQUENCE"
    | "SET"
    | "SIZE"
    | "SYNTAX"
    | "TAGS"
    | "TYPE-IDENTIFIER"
    | "UNION"
    | "UNIQUE"
    | "UNIVERSAL"
    | "WITH"
    // GDMO and SNMP SMI words from CodeMirror's mode.
    | "ACTION"
    | "ACTIONS"
    | "ADD"
    | "ANY"
    | "AS"
    | "ATTRIBUTE"
    | "ATTRIBUTES"
    | "AUGMENTS"
    | "BEHAVIOUR"
    | "CHARACTERIZED"
    | "CONDITIONAL"
    | "CONFIRMED"
    | "DEFINED"
    | "DERIVED"
    | "DESCRIPTION"
    | "DistinguishedName"
    | "ELEMENTS"
    | "EQUALITY"
    | "GET"
    | "GROUP"
    | "GROUPS"
    | "IDENTIFIED"
    | "IF"
    | "INDEX"
    | "INFORMATION"
    | "MANAGED"
    | "MANDATORY-GROUP"
    | "MANDATORY-GROUPS"
    | "MAX-ACCESS"
    | "MAXACCESS"
    | "MIN-ACCESS"
    | "MINACCESS"
    | "MODE"
    | "MODULE"
    | "MODULE-COMPLIANCE"
    | "MODULE-IDENTITY"
    | "MODULE-TYPE"
    | "MODULE_IDENTITY"
    | "NAMED"
    | "NOTIFICATIONS"
    | "OBJECT-COMPLIANCE"
    | "OBJECT-IDENTITY"
    | "OBJECT-TYPE"
    | "OBJECTS"
    | "ORDERING"
    | "REGISTERED"
    | "REMOVE"
    | "REPLACE"
    | "REPLY"
    | "REVISION"
    | "STATUS"
    | "SUBORDINATE"
    | "SUBSTRINGS"
    | "SUPERIOR"
    | "TEXTUAL-CONVENTION"
    | "UNITS" => Some(keyword)
    "BIT"
    | "BITS"
    | "BMPString"
    | "BOOLEAN"
    | "CMIP-Attribute"
    | "Counter"
    | "Counter32"
    | "Counter64"
    | "DATE"
    | "DATE-TIME"
    | "DisplayString"
    | "DURATION"
    | "EMBEDDED"
    | "EXTERNAL"
    | "Gauge"
    | "Gauge32"
    | "GeneralString"
    | "GeneralizedTime"
    | "GraphicString"
    | "IA5String"
    | "IANAifType"
    | "INTEGER"
    | "ISO646String"
    | "InterfaceIndex"
    | "Integer32"
    | "IpAddress"
    | "NetworkAddress"
    | "NULL"
    | "NumericString"
    | "OBJECT"
    | "OCTET"
    | "OID-IRI"
    | "ObjectDescriptor"
    | "PACKAGE"
    | "PACKAGES"
    | "PhysAddress"
    | "PrintableString"
    | "REAL"
    | "RELATIVE-OID"
    | "RELATIVE-OID-IRI"
    | "RowStatus"
    | "STRING"
    | "SnmpAdminString"
    | "StringStore"
    | "T61String"
    | "TIME"
    | "TIME-OF-DAY"
    | "TeletexString"
    | "TimeStamp"
    | "TimeTicks"
    | "TruthValue"
    | "UTCTime"
    | "UTF8String"
    | "UniversalString"
    | "Unsigned32"
    | "VideotexString"
    | "VisibleString" => Some(builtin_type)
    "TRUE"
    | "FALSE"
    | "PLUS-INFINITY"
    | "MINUS-INFINITY"
    | "NOT-A-NUMBER"
    | "current"
    | "deprecated"
    | "mandatory"
    | "obsolete"
    | "optional"
    | "not-accessible"
    | "accessible-for-notify"
    | "read-only"
    | "read-create"
    | "read-write"
    | "write-only" => Some(constant)
    _ => None
  }
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// The end of the name starting at `start`: letters, digits and single
/// hyphens, never `--`, which starts a comment, and never a trailing hyphen.
fn name_end(line : StringView, start : Int32) -> Int32 {
  let mut i = start + 1
  while i < line.length() {
    if is_word(line[i]) {
      i += 1
    } else if line[i] == '-' && i + 1 < line.length() && is_word(line[i + 1]) {
      i += 2
    } else {
      break
    }
  }
  i
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// The tag of a name nothing reserves, from what follows it.
fn reference(line : StringView, start : Int32, end : Int32) -> @syntax.Tag {
  let capital = line[start] is ('A'..<='Z')
  let rest = line[skip_spaces(line, end):]
  if rest is ['D', 'E', 'F', 'I', 'N', 'I', 'T', 'I', 'O', 'N', 'S', ..] {
    return meta.add(Declaration)
  }
  let base = if capital { type_ } else { variable }
  if rest is [':', ':', '=', ..] {
    base.add(Declaration)
  } else {
    base
  }
}

///|
/// The rest of a character string from `start`, after its opening quote.
/// Returns where it ends and whether it is still open at the line end.
fn cstring(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let mut i = start
  let mut run = start
  while i < line.length() {
    if line[i] == '"' {
      if i + 1 < line.length() && line[i + 1] == '"' {
        sink.push(run, i, string)
        sink.push(i, i + 2, escape)
        i += 2
        run = i
        continue
      }
      sink.push(run, i + 1, string)
      return (i + 1, Code)
    }
    i += 1
  }
  sink.push(run, line.length(), string)
  (line.length(), CString)
}

///|
/// The rest of a block comment from `start`.
fn block_comment(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, State) {
  let mut i = start
  while i + 1 < line.length() {
    if line[i] == '*' && line[i + 1] == '/' {
      sink.push(start, i + 2, comment)
      return (i + 2, Code)
    }
    i += 1
  }
  sink.push(start, line.length(), comment)
  (line.length(), BlockComment)
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let n = line.length()
  let mut i = 0
  match state {
    Code => ()
    CString => {
      let (end, next) = cstring(line, 0, sink)
      if next is CString {
        return next
      }
      i = end
    }
    BlockComment => {
      let (end, next) = block_comment(line, 0, sink)
      if next is BlockComment {
        return next
      }
      i = end
    }
  }
  while i < n {
    let c = line[i]
    match c {
      ' ' | '\t' => i += 1
      '-' if i + 1 < n && line[i + 1] == '-' => {
        // A comment ends at the next `--` or at the line end.
        let mut j = i + 2
        while j < n && !(line[j] == '-' && j + 1 < n && line[j + 1] == '-') {
          j += 1
        }
        let end = if j < n { j + 2 } else { n }
        sink.push(i, end, comment)
        i = end
      }
      '/' if i + 1 < n && line[i + 1] == '*' => {
        let (end, next) = block_comment(line, i, sink)
        if next is BlockComment {
          return next
        }
        i = end
      }
      '"' => {
        sink.push(i, i + 1, string)
        let (end, next) = cstring(line, i + 1, sink)
        if next is CString {
          return next
        }
        i = end
      }
      '\'' => {
        // A bstring or hstring: `'0101'B`, `'0A'H`.
        let mut j = i + 1
        while j < n && line[j] != '\'' {
          j += 1
        }
        let end = if j < n {
          if j + 1 < n && line[j + 1] is ('B' | 'H' | 'b' | 'h') {
            j + 2
          } else {
            j + 1
          }
        } else {
          n
        }
        sink.push(i, end, string)
        i = end
      }
      '0'..<='9' => {
        let end = lexmatch line[i:] {
          (re"^[0-9]+(\.[0-9]+)?([eE][+\-]?[0-9]+)?" as s, after=rest) =>
            // `0..255` is a range, not a real number.
            if s.contains(".") && rest is ['.', ..] {
              s.find(".").unwrap()
            } else if s.has_suffix(".") {
              s.length() - 1
            } else {
              s.length()
            }
          _ => 1
        }
        sink.push(i, i + end, number)
        i += end
      }
      'a'..<='z' | 'A'..<='Z' => {
        let end = name_end(line, i)
        let tag = match word_tag(line[i:end]) {
          Some(tag) => tag
          None => reference(line, i, end)
        }
        sink.push(i, end, tag)
        i = end
      }
      '&' | '@' if i + 1 < n && line[i + 1] is ('a'..<='z' | 'A'..<='Z') => {
        // `&Field` in an information object class, `@field` in a component
        // relation constraint.
        let end = name_end(line, i + 1)
        sink.push(i, end, variable)
        i = end
      }
      ':' if line[i:] is [':', ':', '=', ..] => {
        sink.push(i, i + 3, operator)
        i += 3
      }
      '.' if line[i:] is ['.', '.', '.', ..] => {
        sink.push(i, i + 3, punctuation)
        i += 3
      }
      '.' if line[i:] is ['.', '.', ..] => {
        sink.push(i, i + 2, operator)
        i += 2
      }
      '|' | '^' | '<' | '!' | '-' | '+' => {
        sink.push(i, i + 1, operator)
        i += 1
      }
      '{' | '}' | '(' | ')' | '[' | ']' | ',' | ';' | ':' | '.' | '&' | '@' => {
        sink.push(i, i + 1, punctuation)
        i += 1
      }
      _ => i += 1
    }
  }
  Code
}
