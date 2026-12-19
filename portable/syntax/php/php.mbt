///|
/// PHP as a `Mode[State]`: the code between `<?php` (or `<?=`, `<?`) and
/// `?>`. Text outside those tags is left as gaps, since HTML is not a
/// native mode yet.
///
/// Block comments, strings, heredocs and nowdocs may span lines, and so
/// may the `{$...}` interpolations inside strings. The state is the stack
/// of what is open: PHP code itself, then a comment, string or heredoc,
/// each heredoc with its terminator. An empty stack is HTML.
///
/// Within the code, the name after `function` is a declaration, as are
/// class-like names after `class`, `interface`, `trait` and `enum`;
/// namespaced and capitalized names are types, scalar type names are
/// built-in types, `->name` is a property unless called, and `$this` is
/// built in.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("php", initial=State(@list.List([])), tokenize_line~)
}

///|
/// The PHP mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What is open at a line start, innermost first.
#derive(Eq, Hash)
struct State(@list.List[Frame])

///|
#derive(Eq, Hash)
priv enum Frame {
  /// Between `<?php` and `?>`.
  Php
  /// `/* ... */`, or `/** ... */` when `doc`.
  Comment(doc~ : Bool)
  /// `'...'`.
  Single
  /// `"..."`, or `` `...` `` when `backquote`.
  Double(backquote~ : Bool)
  /// A heredoc (`interpolates`) or nowdoc body, until `terminator`.
  Heredoc(terminator~ : String, interpolates~ : Bool)
  /// Inside `{$...}` in a string, at this brace depth.
  Interpolation(Int32)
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
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let constant : @syntax.Tag = variable.add(Readonly)

///|
/// Keywords, compared in lower case: PHP's are case-insensitive.
fn is_keyword(word : StringView) -> Bool {
  word
  is ("abstract"
  | "and"
  | "as"
  | "break"
  | "case"
  | "catch"
  | "class"
  | "clone"
  | "const"
  | "continue"
  | "declare"
  | "default"
  | "do"
  | "echo"
  | "else"
  | "elseif"
  | "empty"
  | "enddeclare"
  | "endfor"
  | "endforeach"
  | "endif"
  | "endswitch"
  | "endwhile"
  | "enum"
  | "eval"
  | "exit"
  | "die"
  | "extends"
  | "final"
  | "finally"
  | "fn"
  | "for"
  | "foreach"
  | "function"
  | "global"
  | "goto"
  | "if"
  | "implements"
  | "include"
  | "include_once"
  | "instanceof"
  | "insteadof"
  | "interface"
  | "isset"
  | "list"
  | "match"
  | "namespace"
  | "new"
  | "or"
  | "print"
  | "private"
  | "protected"
  | "public"
  | "readonly"
  | "require"
  | "require_once"
  | "return"
  | "static"
  | "switch"
  | "throw"
  | "trait"
  | "try"
  | "unset"
  | "use"
  | "var"
  | "while"
  | "xor"
  | "yield"
  | "from"
  | "true"
  | "false"
  | "null"
  | "__class__"
  | "__dir__"
  | "__file__"
  | "__function__"
  | "__line__"
  | "__method__"
  | "__namespace__"
  | "__trait__")
}

///|
/// Type names the language provides, in lower case.
fn is_builtin_type(word : StringView) -> Bool {
  word
  is ("int"
  | "float"
  | "string"
  | "bool"
  | "array"
  | "void"
  | "mixed"
  | "never"
  | "object"
  | "iterable"
  | "callable"
  | "self"
  | "parent")
}

///|
/// Common functions of the standard library, in lower case.
fn is_builtin_function(word : StringView) -> Bool {
  word
  is ("array_filter"
  | "array_key_exists"
  | "array_keys"
  | "array_map"
  | "array_merge"
  | "array_pop"
  | "array_push"
  | "array_reduce"
  | "array_search"
  | "array_shift"
  | "array_slice"
  | "array_splice"
  | "array_unique"
  | "array_values"
  | "count"
  | "define"
  | "defined"
  | "dirname"
  | "explode"
  | "file_exists"
  | "file_get_contents"
  | "file_put_contents"
  | "floor"
  | "ceil"
  | "round"
  | "abs"
  | "max"
  | "min"
  | "header"
  | "htmlspecialchars"
  | "implode"
  | "in_array"
  | "intval"
  | "is_array"
  | "is_null"
  | "is_numeric"
  | "is_string"
  | "json_decode"
  | "json_encode"
  | "ksort"
  | "lcfirst"
  | "ltrim"
  | "md5"
  | "preg_match"
  | "preg_replace"
  | "preg_split"
  | "print_r"
  | "printf"
  | "rtrim"
  | "sort"
  | "sprintf"
  | "str_contains"
  | "str_replace"
  | "str_starts_with"
  | "strlen"
  | "strpos"
  | "strtolower"
  | "strtoupper"
  | "substr"
  | "trim"
  | "ucfirst"
  | "usort"
  | "var_dump"
  | "var_export")
}

///|
/// What the next name means.
#derive(Eq)
priv enum Expect {
  Nothing
  /// After `function`.
  FunctionName
  /// After `class`, `interface`, `trait`, `enum`.
  TypeName
  /// After `const`.
  ConstantName
  /// After `namespace`, `use`, `extends`, `implements`, `new`, `instanceof`.
  TypeReference
}

///|
/// The tag of a name by its spelling: `ALL_CAPS` is a constant and a
/// capitalized name a class.
fn by_case(word : StringView) -> @syntax.Tag? {
  guard word[0] is ('A'..<='Z') else { return None }
  for c in word.code_units() {
    if c is ('a'..<='z') {
      return Some(type_)
    }
  }
  if word.length() > 1 {
    Some(constant)
  } else {
    Some(type_)
  }
}

///|
fn is_call(after : StringView) -> Bool {
  after.trim_start(chars=" \t") is ['(', ..]
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut expect = Nothing
  for at = 0, view = line, stack = state.0 {
    match stack {
      Empty =>
        // HTML, up to the next opening tag.
        match view.find("<?") {
          None => break State(stack)
          Some(i) => {
            let start = at + i
            let rest = view[i:]
            let size = if rest.has_prefix("<?php") {
              5
            } else if rest.has_prefix("<?=") {
              3
            } else {
              2
            }
            sink.push(start, start + size, meta)
            continue start + size, rest[size:], stack.prepend(Php)
          }
        }
      More(Comment(doc~), tail~) => {
        let tag = if doc { comment.add(Doc) } else { comment }
        match view.find("*/") {
          None => {
            sink.push(at, line.length(), tag)
            break State(stack)
          }
          Some(i) => {
            sink.push(at, at + i + 2, tag)
            continue at + i + 2, view[i + 2:], tail
          }
        }
      }
      More(Single, tail~) =>
        lexmatch view with longest {
          re"^$" => break State(stack)
          (re"^\\[\\']", after=rest) => {
            sink.push(at, at + 2, escape)
            continue at + 2, rest, stack
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, tail
          }
          (re"^[^'\\]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
          (re"^\\", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack
          }
        }
      More(Heredoc(terminator~, ..), tail~) if at == 0 &&
        is_terminator(line, terminator) => {
        let start = line.length() - line.trim_start(chars=" \t").length()
        let end = start + terminator.length()
        sink.push(start, end, string)
        continue end, line[end:], tail
      }
      More(Heredoc(interpolates=false, ..), ..) => {
        sink.push(at, line.length(), string)
        break State(stack)
      }
      More(Double(..) | Heredoc(..) as frame, tail~) =>
        lexmatch view with longest {
          re"^$" => break State(stack)
          (
            re"^\\(?:[nrtvef\\$\"`]|[0-7][0-7]?[0-7]?|x[0-9a-fA-F][0-9a-fA-F]?|u[{][0-9a-fA-F]+[}])" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            // A heredoc keeps `\"` as written; a backquote string escapes
            // only backquotes.
            let literal = (frame is Heredoc(..) && s == "\\\"") ||
              (frame is Double(backquote=true) && s == "\\\"") ||
              (frame is Double(backquote=false) && s == "\\`")
            sink.push(at, end, if literal { string } else { escape })
            continue end, rest, stack
          }
          (re"^[{]\$", after=_) => {
            sink.push(at, at + 1, escape)
            continue at + 1, view[1:], stack.prepend(Interpolation(0))
          }
          (re"^\$[{][a-zA-Z_][a-zA-Z0-9_]*[}]" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, variable)
            continue end, rest, stack
          }
          (
            re"^\$[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(
              at,
              end,
              if s == "$this" {
                variable.add(Builtin)
              } else {
                variable
              },
            )
            // `$a->b` reads a property.
            lexmatch rest {
              (re"^->[a-zA-Z_][a-zA-Z0-9_]*" as p, after=more) => {
                sink.push(end, end + 2, operator)
                sink.push(end + 2, end + p.length(), property)
                continue end + p.length(), more, stack
              }
              _ => ()
            }
            continue end, rest, stack
          }
          (re"^[\"`]" as c, after=rest) => {
            sink.push(at, at + 1, string)
            let closes = match frame {
              Double(backquote~) => (c == '`') == backquote
              _ => false
            }
            continue at + 1, rest, if closes { tail } else { stack }
          }
          (re"^[^\\{$\"`]+" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, string)
            continue end, rest, stack
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, string)
            continue end, rest, stack
          }
        }
      _ =>
        lexmatch view with longest {
          re"^$" => break State(stack)
          (re"^[ \t]+" as s, after=rest) =>
            continue at + s.length(), rest, stack
          (re"^(?://|#).*" as s, after=_) => {
            if s.has_prefix("#[") {
              // An attribute, to its closing bracket. Brackets inside its
              // string arguments do not count.
              let end = attribute_end(s)
              sink.push(at, at + end, meta)
              continue at + end, view[end:], stack
            }
            // A line comment ends at `?>`.
            let end = match s.find("?>") {
              Some(i) => i
              None => s.length()
            }
            sink.push(at, at + end, comment)
            continue at + end, view[end:], stack
          }
          (re"^/\*\*?" as s, after=rest) => {
            let doc = s.length() == 3 && !(rest is ['/', ..])
            sink.push(at, at + 2, if doc { comment.add(Doc) } else { comment })
            continue at + 2, view[2:], stack.prepend(Comment(doc~))
          }
          (re"^'", after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(Single)
          }
          (re"^[\"`]" as c, after=rest) => {
            sink.push(at, at + 1, string)
            continue at + 1, rest, stack.prepend(Double(backquote=c == '`'))
          }
          (
            re"^<<<[ \t]*(?:[a-zA-Z_][a-zA-Z0-9_]*|\"[a-zA-Z_][a-zA-Z0-9_]*\"|'[a-zA-Z_][a-zA-Z0-9_]*')" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, string)
            let name = s[3:].trim_start(chars=" \t")
            let nowdoc = name is ['\'', ..]
            let name = if name is ['\'' | '"', ..] {
              name[1:name.length() - 1]
            } else {
              name
            }
            continue end,
              rest,
              stack.prepend(
                Heredoc(terminator=name.to_owned(), interpolates=!nowdoc),
              )
          }
          (
            re"^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|0[oO][0-7_]+|(?:[0-9][0-9_]*(?:\.[0-9_]*)?|\.[0-9][0-9_]*)(?:[eE][+\-]?[0-9_]+)?)" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(at, end, number)
            continue end, rest, stack
          }
          (
            re"^\$+[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            sink.push(
              at,
              end,
              if s == "$this" {
                variable.add(Builtin)
              } else {
                variable
              },
            )
            continue end, rest, stack
          }
          (
            re"^\\?[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*(?:\\[a-zA-Z_\u{80}-\u{10ffff}][a-zA-Z0-9_\u{80}-\u{10ffff}]*)*" as s,
            after=rest,
          ) => {
            let end = at + s.length()
            let lower = s.to_lower()
            let accessed = at > 1 &&
              (
                (line[at - 1] == '>' && line[at - 2] == '-') ||
                (line[at - 1] == ':' && line[at - 2] == ':')
              )
            let arrow = accessed && line[at - 1] == '>'
            if !accessed && !s.contains("\\") && is_keyword(lower) {
              sink.push(at, end, keyword)
              expect = match lower {
                "function" | "fn" => FunctionName
                "class" | "interface" | "trait" | "enum" => TypeName
                "const" => ConstantName
                "namespace"
                | "use"
                | "extends"
                | "implements"
                | "new"
                | "instanceof"
                | "insteadof" => TypeReference
                _ =>
                  if expect == TypeReference {
                    TypeReference
                  } else {
                    Nothing
                  }
              }
              continue end, rest, stack
            }
            let tag = if accessed {
              if is_call(rest) {
                function
              } else if arrow {
                property
              } else {
                by_case(s).unwrap_or(variable)
              }
            } else {
              match expect {
                FunctionName => function.add(Declaration)
                TypeName => type_.add(Declaration)
                ConstantName => constant.add(Declaration)
                TypeReference => type_
                Nothing =>
                  if is_builtin_type(lower) && !is_call(rest) {
                    type_.add(Builtin)
                  } else if is_call(rest) {
                    if is_builtin_function(lower) {
                      function.add(Builtin)
                    } else if s is ['A'..<='Z', ..] {
                      type_
                    } else {
                      function
                    }
                  } else if s.contains("\\") || rest is [':', ':', ..] {
                    type_
                  } else {
                    by_case(s).unwrap_or(variable)
                  }
              }
            }
            if !(expect is TypeReference) || !(rest is [',', ..]) {
              expect = Nothing
            }
            sink.push(at, end, tag)
            continue end, rest, stack
          }
          (re"^(?:->|\?->|::|=>)" as s, after=rest) => {
            let end = at + s.length()
            sink.push(at, end, if s == "::" { punctuation } else { operator })
            continue end, rest, stack
          }
          (re"^[+\-*/%=<>!&|^~?:.@]+" as s, after=rest) =>
            match s.find("?>") {
              Some(0) => {
                // The closing tag, back to HTML.
                sink.push(at, at + 2, meta)
                match stack {
                  More(Php, tail~) => continue at + 2, view[2:], tail
                  _ => continue at + 2, view[2:], stack
                }
              }
              Some(i) => {
                sink.push(at, at + i, operator)
                continue at + i, view[i:], stack
              }
              None => {
                let end = at + s.length()
                sink.push(at, end, operator)
                continue end, rest, stack
              }
            }
          (re"^[{]", after=rest) => {
            sink.push(at, at + 1, punctuation)
            expect = Nothing
            match stack {
              More(Interpolation(depth), tail~) =>
                continue at + 1, rest, tail.prepend(Interpolation(depth + 1))
              _ => continue at + 1, rest, stack
            }
          }
          (re"^[}]", after=rest) => {
            expect = Nothing
            match stack {
              More(Interpolation(0), tail~) => {
                sink.push(at, at + 1, escape)
                continue at + 1, rest, tail
              }
              More(Interpolation(depth), tail~) => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, tail.prepend(Interpolation(depth - 1))
              }
              _ => {
                sink.push(at, at + 1, punctuation)
                continue at + 1, rest, stack
              }
            }
          }
          (re"^." as c, after=rest) => {
            let end = at + c.utf16_len()
            sink.push(at, end, punctuation)
            if !(c == ',' && expect == TypeReference) {
              expect = Nothing
            }
            continue end, rest, stack
          }
        }
    }
  }
}

///|
/// Whether `line` closes a heredoc: optional indentation, the terminator,
/// then no name character.
fn is_terminator(line : StringView, terminator : String) -> Bool {
  let body = line.trim_start(chars=" \t")
  guard body.has_prefix(terminator) else { return false }
  !(body[terminator.length():]
  is ['a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_', ..])
}

///|
/// The end of the attribute `#[...]` that starts `text`: after its
/// closing bracket, or the end of the line if it does not close there.
fn attribute_end(text : StringView) -> Int32 {
  let mut depth = 0
  let mut quote : UInt16 = 0
  let mut i = 1
  while i < text.length() {
    let c = text[i]
    if quote != 0 {
      if c == '\\' {
        i += 1
      } else if c == quote {
        quote = 0
      }
    } else if c == '\'' || c == '"' {
      quote = c
    } else if c == '[' {
      depth += 1
    } else if c == ']' {
      depth -= 1
      if depth == 0 {
        return i + 1
      }
    }
    i += 1
  }
  text.length()
}
