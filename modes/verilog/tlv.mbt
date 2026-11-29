///|
/// The style for the scope at an indentation column. Columns that are not
/// a multiple of the indent unit name no scope ("undefined"), as in the
/// previous MoonBit editor.
fn tlv_scope_style(
  state : State,
  indentation : Int32,
  type_ : String,
) -> String {
  let name = if indentation % tlv_indent_unit == 0 {
    state.tlv_indentation_style
    .get(indentation / tlv_indent_unit)
    .unwrap_or("undefined")
  } else {
    "undefined"
  }
  "tlv-" + name + "-" + type_
}

///|
fn prefix_unit(c : UInt16) -> Bool {
  c
  is ('!'
  | '"'
  | '#'
  | '$'
  | '%'
  | '&'
  | '\''
  | '*'
  | '+'
  | '/'
  | '<'
  | '='
  | '>'
  | '?'
  | '@'
  | '\\'
  | '^'
  | '|'
  | '~')
}

///|
let longest_prefix : Int32 = tlv_identifier_style
  .keys()
  .fold(init=0, (n, k) => n.max(k.length()))

///|
fn tlv_prefix(line : String, i : Int32) -> (Int32, String?) {
  let limit = i + longest_prefix.min(line.length() - i)
  let mut j = i
  while j < limit && prefix_unit(line[j]) {
    j += 1
  }
  if j == i || (line.get(j) is Some(c) && prefix_unit(c)) {
    return (j, None)
  }
  (j, Some(line[i:j].to_owned()))
}

///|
fn tlv_ident_next(s : Cursor) -> Bool {
  let i = index(s.line, s.pos)
  let after = @lexer.take_while(s.line, i, prefix_unit)
  after > i && s.line.get(after) is Some(c) && @lexer.ascii_word(c)
}

///|
fn update_scope(s : Cursor, st : State) -> Unit {
  if st.tlv_code_active &&
    s.pos == 0 &&
    st.indented == 0 &&
    s.line.get(0) is Some('!' | ' ') {
    st.indented = @lexer.take_while(s.line, 1, c => c == ' ')
  }
  let mut n = st.indented
  let aligned = n % tlv_indent_unit == 0
  let mut depth = n / tlv_indent_unit
  let levels = st.tlv_indentation_style
  if (aligned && depth <= levels.length()) ||
    (!aligned && n < levels.length() * tlv_indent_unit) {
    let blank = s.line.length() == n
    let i = index(s.line, n)
    if i < s.line.length() && prefix_unit(s.line[i]) {
      let ch = s.line[i:i + 1].to_owned()
      if tlv_scope_prefix_chars.get(ch) is Some(scope) &&
        tlv_prefix(s.line, i).1 is Some(prefix) &&
        tlv_identifier_style.contains(prefix) {
        let nested_keyword = ch == "\\" && n > 0
        n += tlv_indent_unit
        if !nested_keyword {
          if aligned && depth >= 0 {
            if depth < levels.length() {
              levels[depth] = scope
            } else {
              levels.push(scope)
            }
          }
          depth += 1
        }
      }
    }
    if !blank {
      let keep = (if aligned { depth } else { depth + 1 }).max(0)
      while levels.length() > keep {
        ignore(levels.pop())
      }
    }
  }
  st.tlv_next_indent = n
}

///|
fn tlv_token(s : Cursor, st : State) -> String? {
  let mut region = false
  if s.sol() && !st.tlv_in_block_comment {
    if s.line.get(s.pos) == Some('\\') {
      region = true
      s.pos = s.line.length()
      if s.line.contains("\\SV") {
        st.tlv_code_active = false
      } else if s.line.contains("\\TLV") {
        st.tlv_code_active = true
      }
    }
    update_scope(s, st)
  }
  let i = index(s.line, s.pos)
  let ch = s.line.get(i)
  let m4 = ch is Some('M' | 'm') && s.line.get(i + 1) == Some('4')
  if !st.tlv_code_active {
    if m4 {
      s.pos += @lexer.take_while(s.line, i + 2, @lexer.ascii_word) - i
      return Some("tlv-m4")
    }
    return if region { Some("def") } else { None }
  }
  let kind = if region {
    "def " + tlv_scope_style(st, 0, "scope-ident")
  } else if s.pos < st.tlv_indentation_style.length() * tlv_indent_unit &&
    (ch == Some(' ') || (s.sol() && ch == Some('!'))) &&
    s.line.get(i + 1) == Some(' ') &&
    s.line.get(i + 2) == Some(' ') {
    s.pos += 3
    let mut style = "tlv-indent-" +
      (if s.pos % 2 == 0 { "even" } else { "odd" }) +
      " " +
      tlv_scope_style(st, s.pos - tlv_indent_unit, "indent")
    if ch == Some('!') {
      style += " tlv-alert-line-prefix"
    }
    if tlv_ident_next(s) {
      style += " " + tlv_scope_style(st, s.pos, "before-scope-ident")
    }
    style
  } else if st.tlv_in_block_comment {
    let mut j = i
    while j < s.line.length() &&
          !(s.line[j] is ('\n' | '\r' | '\u2028' | '\u2029')) &&
          !(s.line[j] == '*' && s.line.get(j + 1) == Some('/')) {
      j += 1
    }
    if s.line.get(j) == Some('*') {
      s.pos += j + 2 - i
      st.tlv_in_block_comment = false
    } else {
      s.pos = s.line.length()
    }
    "comment"
  } else if ch == Some('/') && s.line.get(i + 1) is Some('/' | '*' as second) {
    s.pos += 2
    if second == '/' {
      s.pos = s.line.length()
    } else {
      st.tlv_in_block_comment = true
    }
    "comment"
  } else if ch is Some(c) && prefix_unit(c) {
    let (end, prefix) = tlv_prefix(s.line, i)
    let known = match prefix {
      Some(p) => tlv_identifier_style.get(p)
      None => None
    }
    let normal = s.start == s.pos && s.pos >= 0
    let has_word = s.line.get(end) is Some(n) && @lexer.ascii_word(n)
    if known is Some(style) && (has_word || s.pos + end - i >= s.line.length()) {
      s.pos += @lexer.take_while(s.line, end, @lexer.ascii_word) - i
      let col = (s.column)()
      if col == st.indented {
        style + " " + tlv_scope_style(st, col, "scope-ident")
      } else {
        style
      }
    } else {
      // The grammar matches a whole unknown prefix, then backs up to one
      // unit of the callback's token. Only a disjoint start needs its length.
      if normal {
        s.pos += 1
      } else {
        let j = @lexer.take_while(s.line, end, prefix_unit)
        let last = @lexer.take_while(s.line, j, @lexer.ascii_word)
        s.pos += last - i
        s.pos -= s.current().length() - 1
      }
      "tlv-default"
    }
  } else if ch == Some('\t') {
    s.pos += @lexer.take_while(s.line, i + 1, c => c == '\t') - i
    "tlv-tab"
  } else if ch is Some('[' | ']' | '{' | '}' | '(' | ')' | ';' | ':') {
    s.pos += @lexer.take_while(s.line, i + 1, c => {
        c is ('[' | ']' | '{' | '}' | '(' | ')' | ';' | ':')
      }) -
      i
    "meta"
  } else if m4 {
    let plus = s.line.get(i + 2) == Some('+')
    let start = if plus { i + 3 } else { i + 2 }
    s.pos += @lexer.take_while(s.line, start, @lexer.ascii_word) - i
    if plus {
      "tlv-m4-plus"
    } else {
      "tlv-m4"
    }
  } else if ch == Some(' ') {
    s.pos += @lexer.take_while(s.line, i + 1, c => c == ' ') - i
    if s.pos >= s.line.length() {
      "error"
    } else {
      "tlv-default"
    }
  } else if ch is Some(n) && @lexer.ascii_word(n) {
    s.pos += @lexer.take_while(s.line, i + 1, @lexer.ascii_word) - i
    "number"
  } else {
    if s.pos < s.line.length() {
      s.pos += 1
    }
    "tlv-default"
  }
  Some(kind)
}
