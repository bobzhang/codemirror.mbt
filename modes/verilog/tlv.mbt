// The TL-Verilog hooks of mode/verilog/verilog.js (MIME type text/x-tlv).

///|
let sv_region_re : RegExp = RegExp::new("\\\\SV")

///|
let tlv_region_re : RegExp = RegExp::new("\\\\TLV")

///|
let three_spaces_re : RegExp = RegExp::new("^   ")

///|
let block_comment_end_re : RegExp = RegExp::new("^.*?\\*\\/")

///|
let tabs_re : RegExp = RegExp::new("^\\t+")

///|
let meta_chars_re : RegExp = RegExp::new("^[\\[\\]{}\\(\\);\\:]+")

///|
let m4_re : RegExp = RegExp::new("^[mM]4([\\+_])?[\\w\\d_]*")

///|
let m4_sv_re : RegExp = RegExp::new("^[mM]4([\\w\\d_]*)")

///|
let spaces_re : RegExp = RegExp::new("^ +")

///|
let alnum_re : RegExp = RegExp::new("^[\\w\\d_]+")

///|
/// The style for the scope at an indentation column. Columns that are not
/// a multiple of the indent unit name no scope ("undefined"), as in the
/// original.
fn tlv_scope_style(
  state : VState,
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
fn tlv_ident_next(stream : @mode.StringStream) -> Bool {
  match stream.match_re(tlv_ident_match_re, consume=false) {
    Some(m) => m.group(2).unwrap_or("").length() > 0
    None => false
  }
}

///|
/// Returns None for verilog tokenizing, or the style of a TLV token.
fn tlv_token(stream : @mode.StringStream, state : VState) -> String?? {
  let mut style : String? = None
  // Set highlighting mode based on code region (TLV or SV).
  if stream.sol() && !state.tlv_in_block_comment {
    // Process region.
    if stream.peek() == Some("\\") {
      style = Some("def")
      stream.skip_to_end()
      if sv_region_re.matches(stream.string) {
        state.tlv_code_active = false
      } else if tlv_region_re.matches(stream.string) {
        state.tlv_code_active = true
      }
    }
    // Correct indentation in the face of a line prefix char.
    if state.tlv_code_active && stream.pos == 0 && state.indented == 0 {
      match stream.match_re(tlv_line_indentation_match_re, consume=false) {
        Some(m) => state.indented = m.text().length()
        None => ()
      }
    }
    // Compute indentation state:
    //   o Auto indentation on next line
    //   o Indentation scope styles
    let mut indented = state.indented
    let integral = indented % tlv_indent_unit == 0
    let mut depth = indented / tlv_indent_unit
    let depth_le = if integral {
      depth <= state.tlv_indentation_style.length()
    } else {
      indented < state.tlv_indentation_style.length() * tlv_indent_unit
    }
    if depth_le {
      // not deeper than current scope
      let blankline = stream.string.length() == indented
      let ch_pos = indented
      if ch_pos < stream.string.length() {
        let body_string = @js.str_slice(
          stream.string,
          ch_pos,
          stream.string.length(),
        )
        let ch = @js.str_char_at(body_string, 0)
        match
          (
            tlv_scope_prefix_chars.get(ch),
            tlv_ident_match_re.match_str(body_string),
          ) {
          (Some(scope), Some(m)) if tlv_identifier_style.contains(
              m.group(1).unwrap_or(""),
            ) => {
            // This line begins scope. Next line gets indented one level.
            indented += tlv_indent_unit
            // Style the next level of indentation (except non-region keyword
            // identifiers, which are statements themselves)
            if !(ch == "\\" && ch_pos > 0) {
              if integral {
                if depth < state.tlv_indentation_style.length() {
                  state.tlv_indentation_style[depth] = scope
                } else {
                  state.tlv_indentation_style.push(scope)
                }
              }
              depth += 1
            }
          }
          _ => ()
        }
      }
      // Clear out deeper indentation levels unless line is blank.
      if !blankline {
        let keep = if integral { depth } else { depth + 1 }
        while state.tlv_indentation_style.length() > keep {
          ignore(state.tlv_indentation_style.pop())
        }
      }
    }
    // Set next level of indentation.
    state.tlv_next_indent = indented
  }
  if state.tlv_code_active {
    // Highlight as TLV.
    let len = state.tlv_indentation_style.length()
    match style {
      Some(s) =>
        // Region line.
        style = Some(s + " " + tlv_scope_style(state, 0, "scope-ident"))
      None =>
        if stream.pos < len * tlv_indent_unit &&
          stream.match_re(
            if stream.sol() {
              tlv_first_level_indent_match_re
            } else {
              three_spaces_re
            },
          )
          is Some(m) {
          // Indentation; make this style distinct from the previous one to
          // prevent codemirror from combining spans, and style it
          let mut s = "tlv-indent-" +
            (if stream.pos % 2 == 0 { "even" } else { "odd" }) +
            " " +
            tlv_scope_style(state, stream.pos - tlv_indent_unit, "indent")
          // Style the line prefix character.
          if @js.str_char_at(m.text(), 0) == "!" {
            s += " tlv-alert-line-prefix"
          }
          // Place a class before a scope identifier.
          if tlv_ident_next(stream) {
            s += " " + tlv_scope_style(state, stream.pos, "before-scope-ident")
          }
          style = Some(s)
        } else if state.tlv_in_block_comment {
          // In a block comment.
          if stream.matches(block_comment_end_re) {
            // Exit block comment.
            state.tlv_in_block_comment = false
          } else {
            stream.skip_to_end()
          }
          style = Some("comment")
        } else if stream.match_re(tlv_comment_match_re) is Some(m) {
          // Start comment.
          if m.text() == "//" {
            // Line comment.
            stream.skip_to_end()
          } else {
            // Block comment.
            state.tlv_in_block_comment = true
          }
          style = Some("comment")
        } else if stream.match_re(tlv_ident_match_re) is Some(m) {
          // looks like an identifier (or identifier prefix)
          let prefix = m.group(1).unwrap_or("")
          let mnemonic = m.group(2).unwrap_or("")
          match tlv_identifier_style.get(prefix) {
            Some(s) if mnemonic.length() > 0 || stream.eol() => {
              let mut s = s
              if stream.column() == state.indented {
                // Begin scope.
                s += " " +
                  tlv_scope_style(state, stream.column(), "scope-ident")
              }
              style = Some(s)
            }
            _ => {
              // Just swallow one character and try again.
              stream.back_up(stream.current().length() - 1)
              style = Some("tlv-default")
            }
          }
        } else if stream.matches(tabs_re) {
          // Highlight tabs, which are illegal.
          style = Some("tlv-tab")
        } else if stream.matches(meta_chars_re) {
          // [:], (), {}, ;.
          style = Some("meta")
        } else if stream.match_re(m4_re) is Some(m) {
          // m4 pre proc
          style = Some(
            if m.group(1) == Some("+") {
              "tlv-m4-plus"
            } else {
              "tlv-m4"
            },
          )
        } else if stream.matches(spaces_re) {
          // Skip over spaces.
          style = Some(if stream.eol() { "error" } else { "tlv-default" })
        } else if stream.matches(alnum_re) {
          // alpha-numeric token.
          style = Some("number")
        } else {
          // Eat the next char w/ no formatting.
          ignore(stream.next())
          style = Some("tlv-default")
        }
    }
  } else if stream.matches(m4_sv_re) {
    // m4 pre proc
    style = Some("tlv-m4")
  }
  match style {
    Some(s) => Some(Some(s))
    None => None
  }
}
