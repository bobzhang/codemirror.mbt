///|
/// What typed text re-indents a line, with CodeMirror 5's two triggers.
///
/// - `chars`: typing any of these characters, anywhere in the line,
///   re-indents it (CodeMirror's `electricChars`, such as Go's `{}):`).
/// - `words` and `patterns`: after an edit, the text before the cursor is
///   tested (CodeMirror's `electricInput`). It matches when it is
///   whitespace and then exactly one of `words`, or when a pattern's
///   predicate holds. Each pattern pairs that predicate with the same test
///   as a JavaScript regular expression source.
///
/// `matches` and `regexp_source` are built from the same words and
/// patterns, so the portable test and the editor's regular expression
/// agree. Words must not start with whitespace, and pattern sources must
/// not use backreferences, which combining them would renumber.
///
/// A language has one kind of trigger: `chars`, or `words` and `patterns`.
/// CodeMirror ignores a mode's electric input when it has electric
/// characters, so an `Electric` with both would silently lose its words.
struct Electric {
  chars : String
  words : Array[String]
  patterns : Array[(String, (StringView) -> Bool)]
}

///|
#alias(new, pending_deprecated="Use `Electric(...)` instead")
pub fn Electric::Electric(
  chars~ : String = "",
  words~ : Array[String] = [],
  patterns~ : Array[(String, (StringView) -> Bool)] = [],
) -> Electric {
  guard chars == "" || (words.is_empty() && patterns.is_empty()) else {
    abort("electric characters exclude electric words and patterns")
  }
  for word in words {
    guard word != "" && !is_js_space(word[0]) else {
      abort("an electric word is empty or starts with whitespace")
    }
  }
  for pattern in patterns {
    // Each pattern is wrapped in its own group when combined, which would
    // renumber its backreferences.
    guard !has_backreference(pattern.0) else {
      abort("an electric pattern must not use backreferences")
    }
  }
  { chars, words: words.copy(), patterns: patterns.copy(), }
}

///|
/// No electric input.
pub fn Electric::none() -> Electric {
  { chars: "", words: [], patterns: [], }
}

///|
/// The characters that re-indent a line wherever they are typed.
pub fn Electric::chars(self : Electric) -> String {
  self.chars
}

///|
/// Whether typing `inserted` re-indents the line by `chars`: whether it
/// holds any of them.
pub fn Electric::triggered_by(self : Electric, inserted : StringView) -> Bool {
  for c in inserted {
    if self.chars.contains_char(c) {
      return true
    }
  }
  false
}

///|
/// Whether the text before the cursor re-indents the line by `words` or
/// `patterns`.
pub fn Electric::matches(self : Electric, before : StringView) -> Bool {
  let mut i = 0
  while i < before.length() && is_js_space(before[i]) {
    i += 1
  }
  let rest = before[i:]
  for word in self.words {
    if rest == word {
      return true
    }
  }
  for pattern in self.patterns {
    if (pattern.1)(before) {
      return true
    }
  }
  false
}

///|
/// The same test as `matches`, as a JavaScript regular expression source,
/// or `None` when nothing but `chars` is electric.
pub fn Electric::regexp_source(self : Electric) -> String? {
  let parts : Array[String] = []
  if self.words.length() > 0 {
    let words = self.words.map(escape_regexp).join("|")
    parts.push("^\\s*(?:\{words})$")
  }
  for pattern in self.patterns {
    parts.push(pattern.0)
  }
  match parts.length() {
    0 => None
    1 => Some(parts[0])
    _ => Some(parts.map(p => "(?:\{p})").join("|"))
  }
}

///|
fn escape_regexp(word : String) -> String {
  let out = StringBuilder()
  for c in word {
    if "\\^$.*+?()[]{}|/".contains_char(c) {
      out.write_char('\\')
    }
    out.write_char(c)
  }
  out.to_string()
}

///|
/// JavaScript's `\s`: whitespace and line terminators.
fn is_js_space(c : UInt16) -> Bool {
  c is ('\t' | '\n' | '\u{0B}' | '\u{0C}' | '\r' | ' ' | '\u{A0}' | '\u{1680}') ||
  c is ('\u{2000}'..<='\u{200A}') ||
  c
  is ('\u{2028}'
  | '\u{2029}'
  | '\u{202F}'
  | '\u{205F}'
  | '\u{3000}'
  | '\u{FEFF}')
}

///|
/// Whether a JavaScript regular expression source refers back to a group:
/// `\1` to `\9` or `\k<name>` outside a character class. An escaped
/// backslash (`\\1`) is not one.
fn has_backreference(source : String) -> Bool {
  let mut i = 0
  let mut class = false
  while i < source.length() {
    match source[i] {
      '\\' => {
        if !class && source.get(i + 1) is Some('1'..<='9' | 'k') {
          return true
        }
        i += 2
      }
      '[' => {
        class = true
        i += 1
      }
      ']' => {
        class = false
        i += 1
      }
      _ => i += 1
    }
  }
  false
}
