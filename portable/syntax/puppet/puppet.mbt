///|
/// Puppet manifests as a `Mode[State]`.
///
/// Resources (`package { 'x': ... }`) name a type, built in or defined, and
/// list attributes before `=>`. `class`, `define`, `type` and `function`
/// declare names; `include` and `inherits` refer to classes. Variables are
/// `$name` and `$ns::name`, and double-quoted strings and heredocs with a
/// quoted tag interpolate `$name` and `${...}`. The state is what the next
/// line continues: code, a `/* */` comment, a string or a heredoc body.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("puppet", initial=Code, tokenize_line~)
}

///|
/// The Puppet mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside `/* ... */`.
  BlockComment
  /// Inside a `'...'` string.
  Single
  /// Inside a `"..."` string.
  Double
  /// Inside a heredoc body, until a line ending it with this tag. The flag
  /// is whether it interpolates (its tag was quoted).
  Heredoc(String, Bool)
}

///|
/// What the next name means, from the keyword before it.
priv enum Expect {
  Nothing
  /// After `class`, `define` and `type`: the name declared.
  TypeName
  /// After `function`.
  FunctionName
  /// After `include`, `require`, `contain` and `inherits`: a class.
  ClassRef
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
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let builtin_type : @syntax.Tag = type_.add(Builtin)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
fn is_keyword(word : StringView) -> Bool {
  word
  is ("and"
  | "application"
  | "attr"
  | "case"
  | "class"
  | "consumes"
  | "contain"
  | "default"
  | "define"
  | "else"
  | "elsif"
  | "function"
  | "if"
  | "import"
  | "in"
  | "include"
  | "inherits"
  | "node"
  | "or"
  | "plan"
  | "private"
  | "produces"
  | "require"
  | "site"
  | "type"
  | "unless")
}

///|
/// Literal values: booleans, `undef` and the common `ensure` values.
fn is_constant(word : StringView) -> Bool {
  word
  is ("true"
  | "false"
  | "undef"
  | "present"
  | "absent"
  | "installed"
  | "latest"
  | "purged"
  | "held"
  | "running"
  | "stopped"
  | "mounted"
  | "unmounted"
  | "directory"
  | "link"
  | "file")
}

///|
/// Puppet's built-in resource types, in lower case.
fn is_resource_type(word : StringView) -> Bool {
  word
  is ("augeas"
  | "computer"
  | "cron"
  | "exec"
  | "file"
  | "filebucket"
  | "group"
  | "host"
  | "interface"
  | "k5login"
  | "macauthorization"
  | "mailalias"
  | "maillist"
  | "mcx"
  | "mount"
  | "notify"
  | "package"
  | "resources"
  | "router"
  | "schedule"
  | "scheduled_task"
  | "selboolean"
  | "selmodule"
  | "service"
  | "ssh_authorized_key"
  | "sshkey"
  | "stage"
  | "tidy"
  | "user"
  | "vlan"
  | "yumrepo"
  | "zfs"
  | "zone"
  | "zpool") ||
  word.has_prefix("nagios_")
}

///|
/// Puppet's built-in data types.
fn is_data_type(word : StringView) -> Bool {
  word
  is ("Any"
  | "Array"
  | "Binary"
  | "Boolean"
  | "Callable"
  | "CatalogEntry"
  | "Class"
  | "Collection"
  | "Data"
  | "Default"
  | "Deferred"
  | "Enum"
  | "Error"
  | "Float"
  | "Hash"
  | "Init"
  | "Integer"
  | "Iterable"
  | "Iterator"
  | "NotUndef"
  | "Numeric"
  | "Object"
  | "Optional"
  | "Pattern"
  | "Regexp"
  | "Resource"
  | "RichData"
  | "Runtime"
  | "Scalar"
  | "ScalarData"
  | "SemVer"
  | "SemVerRange"
  | "Sensitive"
  | "String"
  | "Struct"
  | "Timespan"
  | "Timestamp"
  | "Tuple"
  | "Type"
  | "Undef"
  | "URI"
  | "Variant")
}

///|
/// The first non-blank unit of `view`, if any.
fn next_char(view : StringView) -> UInt16? {
  for c in view.code_units() {
    if !(c is (' ' | '\t')) {
      return Some(c)
    }
  }
  None
}

///|
/// Whether `view` starts with `=>` or `+>` after blanks: the name before it
/// is an attribute.
fn before_arrow(view : StringView) -> Bool {
  lexmatch view {
    (re"^[ \t]*[=+]>", after=_) => true
    _ => false
  }
}

///|
/// A variable reference at the start of `view`: its length, or 0.
fn variable_length(view : StringView) -> Int32 {
  lexmatch view {
    (
      re"^\$(?:(?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*|[0-9]+)" as s,
      after=_,
    ) => s.length()
    _ => 0
  }
}

///|
/// An interpolated `${...}` at `at`, whose `${` has been seen. Up to and
/// including the closing `}`, or the end of the line.
fn interpolation(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  // `${name}` and `${::name}` are a variable as a whole.
  lexmatch line[at:] {
    (
      re"^\$[{](?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*[}]" as s,
      after=_,
    ) => {
      sink.push(at, at + s.length(), variable)
      return at + s.length()
    }
    _ => ()
  }
  sink.push(at, at + 2, punctuation)
  let mut first = true
  let mut depth = 0
  for at = at + 2, view = line[at + 2:] {
    lexmatch view {
      re"^$" => break at
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^[}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if depth == 0 {
          break at + 1
        }
        depth -= 1
        continue at + 1, rest
      }
      (re"^[{]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        continue at + 1, rest
      }
      (re"^'(?:\\.|[^'\\])*'?" as s, after=rest) => {
        sink.push(at, at + s.length(), string)
        continue at + s.length(), rest
      }
      (
        re"^\$(?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), variable)
        first = false
        continue at + s.length(), rest
      }
      (
        re"^(?:::)?[a-zA-Z_][a-zA-Z0-9_]*(?:::[a-zA-Z_][a-zA-Z0-9_]*)*" as s,
        after=rest,
      ) => {
        let tag = if first {
          variable
        } else if at > 0 && line[at - 1] == '.' {
          function
        } else {
          variable
        }
        sink.push(at, at + s.length(), tag)
        first = false
        continue at + s.length(), rest
      }
      (re"^[0-9]+" as s, after=rest) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^[\[\]().,|]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^(?:==|!=|=~|!~|<=|>=|[\-+*/%<>=!])" as s, after=rest) => {
        sink.push(at, at + s.length(), operator)
        continue at + s.length(), rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}

///|
/// The body of a string from `at`, up to and including `quote` when there
/// is one. Double quotes interpolate and know more escapes. Returns where
/// the string stops and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let double = quote == '"'
  for at = at {
    if at >= line.length() {
      break (at, false)
    }
    let c = line[at]
    if c == quote {
      sink.push(at, at + 1, string)
      break (at + 1, true)
    }
    if c == '\\' && at + 1 < line.length() {
      let d = line[at + 1]
      if d == '\\' || d == quote {
        sink.push(at, at + 2, escape)
        continue at + 2
      }
      if double {
        match d {
          'n' | 'r' | 't' | 's' | '$' | '\'' => {
            sink.push(at, at + 2, escape)
            continue at + 2
          }
          'u' => {
            let n = lexmatch line[at:] {
              (re"^\\u(?:[{][0-9a-fA-F]+[}]|[0-9a-fA-F]{4})" as s, after=_) =>
                s.length()
              _ => 2
            }
            sink.push(at, at + n, escape)
            continue at + n
          }
          _ => ()
        }
      }
    }
    if double && c == '$' {
      if at + 1 < line.length() && line[at + 1] == '{' {
        continue interpolation(line, at, sink)
      }
      let n = variable_length(line[at:])
      if n > 0 {
        sink.push(at, at + n, variable)
        continue at + n
      }
    }
    let mut end = at + 1
    while end < line.length() &&
          !(line[end] == quote ||
          line[end] == '\\' ||
          (double && line[end] == '$')) {
      end += 1
    }
    sink.push(at, end, string)
    continue end
  }
}

///|
/// A heredoc body line: plain text, with `$name` and `${...}` when the
/// heredoc interpolates.
fn heredoc_line(
  line : StringView,
  interpolate : Bool,
  sink : @syntax.TokenSink,
) -> Unit {
  if !interpolate {
    sink.push(0, line.length(), string)
    return
  }
  for at = 0 {
    if at >= line.length() {
      break
    }
    if line[at] == '$' {
      if at + 1 < line.length() && line[at + 1] == '{' {
        continue interpolation(line, at, sink)
      }
      let n = variable_length(line[at:])
      if n > 0 {
        sink.push(at, at + n, variable)
        continue at + n
      }
    }
    let mut end = at + 1
    while end < line.length() && line[end] != '$' {
      end += 1
    }
    sink.push(at, end, string)
    continue end
  }
}

///|
/// Whether `line` ends the heredoc tagged `tag`: `TAG`, `|TAG`, `-TAG` or
/// `|-TAG`, with blanks around.
fn ends_heredoc(line : StringView, tag : String) -> Bool {
  let rest = lexmatch line {
    (re"^[ \t]*[|]?[ \t]*-?[ \t]*", after=rest) => rest
  }
  if !rest.has_prefix(tag) {
    return false
  }
  for c in rest[tag.length():].code_units() {
    if !(c is (' ' | '\t')) {
      return false
    }
  }
  true
}

///|
/// A heredoc header `@(TAG)`, `@("TAG")` or `@(TAG:syntax/escapes)` at the
/// start of `view`: its length, tag and whether it interpolates.
fn heredoc_header(view : StringView) -> (Int32, String, Bool)? {
  lexmatch view {
    (
      re"^@\([ \t]*\"[^\"]+\"[ \t]*(?::[ \t]*[a-zA-Z0-9_.+\-]+)?[ \t]*(?:/[nrtsuL$]*)?[ \t]*\)" as s,
      after=_,
    ) => {
      let open = s.find("\"").unwrap()
      let close = s[open + 1:].find("\"").unwrap() + open + 1
      Some((s.length(), s[open + 1:close].to_owned(), true))
    }
    (
      re"^@\([ \t]*[^\" \t):/]+[ \t]*(?::[ \t]*[a-zA-Z0-9_.+\-]+)?[ \t]*(?:/[nrtsuL$]*)?[ \t]*\)" as s,
      after=_,
    ) => {
      let mut start = 2
      while s[start] is (' ' | '\t') {
        start += 1
      }
      let mut end = start
      while !(s[end] is (' ' | '\t' | ')' | ':' | '/')) {
        end += 1
      }
      Some((s.length(), s[start:end].to_owned(), false))
    }
    _ => None
  }
}

///|
/// A regex literal at the start of `view`: its length, or 0.
fn regex_length(view : StringView) -> Int32 {
  lexmatch view {
    (re"^/(?:\\.|[^/\\])*/" as s, after=_) => s.length()
    _ => 0
  }
}

///|
/// The tag of a bare name, given what follows it.
fn name_tag(word : StringView, rest : StringView) -> @syntax.Tag? {
  if word[0] is ('A'..<='Z') ||
    (word.has_prefix("::") && word.length() > 2 && word[2] is ('A'..<='Z')) {
    let lower = word.to_lower()
    return Some(
      if is_data_type(word) || is_resource_type(lower) {
        builtin_type
      } else {
        type_
      },
    )
  }
  match next_char(rest) {
    Some('{') =>
      return Some(if is_resource_type(word) { builtin_type } else { type_ })
    Some('(') => return Some(function)
    _ => ()
  }
  if is_constant(word) {
    Some(constant)
  } else {
    None
  }
}

///|
fn code(line : StringView, at : Int32, sink : @syntax.TokenSink) -> State {
  let mut expect : Expect = Nothing
  // Whether the last token was a value, after which `/` divides.
  let mut value = false
  let mut heredoc : (String, Bool)? = None
  // Whether a `,` continues a list of classes after `include`.
  let mut classes = false
  let state = for at = at, view = line[at:] {
    lexmatch view {
      re"^$" => break Code
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#.*" as s, after=_) => {
        sink.push(at, at + s.length(), comment)
        break Code
      }
      (re"^/[*]", after=_) =>
        match line[at + 2:].find("*/") {
          Some(i) => {
            let end = at + 2 + i + 2
            sink.push(at, end, comment)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), comment)
            break BlockComment
          }
        }
      (re"^[\"']", after=_) => {
        let quote = line[at]
        sink.push(at, at + 1, string)
        value = true
        expect = Nothing
        match quoted(line, at + 1, quote, sink) {
          (end, true) => continue end, line[end:]
          (_, false) => break if quote == '"' { Double } else { Single }
        }
      }
      (re"^\$", after=rest) => {
        let n = variable_length(view)
        value = true
        expect = Nothing
        if n > 0 {
          sink.push(at, at + n, variable)
          continue at + n, line[at + n:]
        }
        continue at + 1, rest
      }
      (re"^@\(", after=_) =>
        match heredoc_header(view) {
          Some((n, tag, interpolate)) => {
            sink.push(at, at + n, string)
            heredoc = Some((tag, interpolate))
            value = true
            continue at + n, line[at + n:]
          }
          None => {
            sink.push(at, at + 1, meta)
            continue at + 1, view[1:]
          }
        }
      (re"^@@?" as s, after=rest) => {
        sink.push(at, at + s.length(), meta)
        continue at + s.length(), rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        value = true
        continue at + s.length(), rest
      }
      (re"^/", after=rest) => {
        let n = if value { 0 } else { regex_length(view) }
        if n > 0 {
          sink.push(at, at + n, regexp)
          value = true
          continue at + n, line[at + n:]
        }
        sink.push(at, at + 1, operator)
        continue at + 1, rest
      }
      (
        re"^(?:<<[|]|[|]>>|<[|]|[|]>|=>|[+]>|->|~>|<-|<~|==|!=|=~|!~|<=|>=|<<|>>|[=+\-*/%<>!?~])" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), operator)
        value = false
        continue at + s.length(), rest
      }
      (re"^[{}\[\](),;:.|]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        value = line[at] is (')' | ']')
        expect = if classes && line[at] == ',' { ClassRef } else { Nothing }
        classes = false
        continue at + 1, rest
      }
      (
        re"^(?:::)?[a-zA-Z_](?:[a-zA-Z0-9_\-]*[a-zA-Z0-9_])?(?:::[a-zA-Z_][a-zA-Z0-9_]*)*" as w,
        after=rest,
      ) => {
        let end = at + w.length()
        value = true
        match expect {
          TypeName => {
            sink.push(at, end, type_.add(Declaration))
            expect = Nothing
            continue end, rest
          }
          FunctionName => {
            sink.push(at, end, function.add(Declaration))
            expect = Nothing
            continue end, rest
          }
          ClassRef => {
            sink.push(at, end, type_)
            expect = Nothing
            classes = true
            continue end, rest
          }
          Nothing => classes = false
        }
        if before_arrow(rest) {
          sink.push(at, end, property)
        } else if is_keyword(w) {
          sink.push(at, end, keyword)
          value = false
          expect = match w {
            "class" | "define" | "type" => TypeName
            "function" => FunctionName
            "include" | "require" | "contain" | "inherits" => ClassRef
            _ => Nothing
          }
        } else if name_tag(w, rest) is Some(tag) {
          sink.push(at, end, tag)
        }
        continue end, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
  match (state, heredoc) {
    (Code, Some((tag, interpolate))) => Heredoc(tag, interpolate)
    _ => state
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Code => code(line, 0, sink)
    BlockComment =>
      match line.find("*/") {
        Some(i) => {
          sink.push(0, i + 2, comment)
          code(line, i + 2, sink)
        }
        None => {
          sink.push(0, line.length(), comment)
          BlockComment
        }
      }
    Single | Double => {
      let quote : UInt16 = if state is Double { '"' } else { '\'' }
      match quoted(line, 0, quote, sink) {
        (end, true) => code(line, end, sink)
        (_, false) => state
      }
    }
    Heredoc(tag, interpolate) =>
      if ends_heredoc(line, tag) {
        let start = line.length() - line.trim_start().length()
        sink.push(start, line.trim_end().length(), string)
        Code
      } else {
        heredoc_line(line, interpolate, sink)
        state
      }
  }
}
