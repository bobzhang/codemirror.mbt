///|
// Whitespace recognized by CodeMirror's ECMAScript patterns.
let space_pattern : @string.Regex = re"[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]"

///|
let spaces_pattern : @string.Regex = space_pattern.repeat(min=0)

///|
let tag_variables_re : @string.Regex = re"^([aA]|[bB]|[iI]|[sS]|[cC][oO][lL]|[eE][mM])$"

///|
let vendor_prefixes_re : @string.Regex = re"^-([mM][oO][zZ]|[mM][sS]|[oO]|[wW][eE][bB][kK][iI][tT])-"

///|
let amp_start_re : @string.Regex = re"^" + spaces_pattern + re"&"

///|
let delimiter_re : @string.Regex = re"[:;,\u007b\u007d\[\]\(\)]"

///|
let upper_start_re : @string.Regex = re"^[A-Z]"

///|
let selector_start_re : @string.Regex = re"^" +
  spaces_pattern +
  re"(\.|#|:|\[|\*|&)"

///|
let placeholder_re : @string.Regex = re"^" +
  space_pattern.repeat(min=0, max=1) +
  re"\$[a-zA-Z0-9_\-\.\[\]'\"]+$"

///|
let at_block_re : @string.Regex = re"@(font-face|media|supports|(-moz-)?document)"

///|
let keyframes_re : @string.Regex = re"@(-(moz|ms|o|webkit)-)?keyframes$"

///|
let extend_re : @string.Regex = re"@extends?"

///|
let import_re : @string.Regex = re"(@import|@require|@charset)"

///|
let css_value_tag_re : @string.Regex = re"embed|menu|pre|progress|sub|table"

///|
let tag_line_start_re : @string.Regex = re"^([\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*\.|#|&|\[|/|>|\*)"

///|
let equals_re : @string.Regex = re"="

///|
let paren_mixin_re : @string.Regex = re"^[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let selector_chars_re : @string.Regex = re"(\.|#|:|\[|\*|&|>|~|\+|/)"

///|
let assign_line_re : @string.Regex = re"^-?[a-z][a-zA-Z0-9_\-\.\[\]'\"]*" +
  spaces_pattern +
  re"="

///|
let assign_line2_re : @string.Regex = re"^[\$\-]?[a-z][a-zA-Z0-9_\-\.\[\]'\"]*" +
  spaces_pattern +
  re"="

///|
let paren_num_re : @string.Regex = re"^" + spaces_pattern + re"(\(|\)|[0-9])"

///|
let indented_call_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let indented_word_re : @string.Regex = re"^" +
  space_pattern.repeat(min=1) +
  re"[\$\-]?[a-zA-Z]"

///|
let logic_re : @string.Regex = re"^(only|not|and|or)$"

///|
let logic_op_re : @string.Regex = re"^(not|and|or)$"

///|
let max_min_re : @string.Regex = re"^(max|min)"

///|
let percent_re : @string.Regex = re"^[0-9]+%$"

///|
let interp_close_re : @string.Regex = re"^" +
  spaces_pattern +
  re"(\.|#|:|\[|\*|&|>|~|\+|/)"

///|
let alpha_start_re : @string.Regex = re"^" + spaces_pattern + re"[a-zA-Z]"

///|
let brace_amp_re : @string.Regex = re"^(\u007b|[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*&)"

///|
let var_member_re : @string.Regex = re"^(\.|\$)"

///|
let dot_word_re : @string.Regex = re"^\.[a-zA-Z0-9_\-]+"

///|
let close_brace_re : @string.Regex = re"(\u007d)"

///|
let at_dollar_digit_re : @string.Regex = re"@|\$|[0-9]"

///|
let brace_start_re : @string.Regex = re"^\u007b"

///|
let comment_start_re : @string.Regex = re"^" + spaces_pattern + re"/(/|\*)"

///|
let block_comment_start_re : @string.Regex = re"^" + spaces_pattern + re"/\*"

///|
let assignment_re : @string.Regex = re"^" +
  spaces_pattern +
  re"[a-zA-Z0-9_\-\.\[\]'\"]+" +
  spaces_pattern +
  re"(\?|:|\+)?="

///|
let call_start_re : @string.Regex = re"^(\+|-)?[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let return_re : @string.Regex = re"^return"

///|
let trailing_comma_re : @string.Regex = re"," + spaces_pattern + re"$"

///|
let leading_ws_re : @string.Regex = re"^" + space_pattern.repeat(min=1)

///|
let prev_selector_re : @string.Regex = re"^(\.|#|:|\[|\*|&|@|\+|-|>|~|/)"

///|
let trailing_equals_re : @string.Regex = re"=" + spaces_pattern + re"$"

///|
let prev_var_re : @string.Regex = re"^\$[a-zA-Z0-9_\-\.\[\]'\"]"

///|
let first_assignment_re : @string.Regex = re"^[a-zA-Z0-9_\-]+" +
  spaces_pattern +
  re"=" +
  spaces_pattern +
  re"$"

///|
let assignment_word_re : @string.Regex = re"^[a-zA-Z0-9_\-]+" +
  spaces_pattern +
  re"=" +
  spaces_pattern +
  re"[a-zA-Z0-9_\-]"

///|
let plain_word_re : @string.Regex = re"^[\-_]*[a-zA-Z0-9]+[a-zA-Z0-9_\-]*"

///|
let head_word_re : @string.Regex = re"^(\.|#|@|\$|\[|[0-9]|\+|::?|\u007b|>|~|/|&)?[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-]*([a-z0-9\-]|\*|/\*)(\(|,)?"

///|
priv enum Prefix {
  Id
  VendorPrefixes
  Number
  Important
  Class
  Mixin
  BlockMixin
  Bem
  Reference
  LoneAmp
  Word
  Member
  Operators
  ParenQuote
  Interpolation
  Pseudo
  BlankRest
  StarFollow
  WordFollow
}

///|
fn Prefix::length(self : Prefix, tail : StringView) -> Int32? {
  match self {
    Id =>
      lexmatch tail with longest {
        (re"^[a-zA-Z][a-zA-Z0-9_\-]*" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    VendorPrefixes =>
      lexmatch tail with longest {
        (
          re"^-([mM][oO][zZ]|[mM][sS]|[oO]|[wW][eE][bB][kK][iI][tT])-" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    Number =>
      lexmatch tail with longest {
        (re"^-?[0-9]?\.?[0-9]" as matched, after=_) => Some(matched.length())
        _ => None
      }
    Important =>
      lexmatch tail with longest {
        (
          re"^([iI][mM][pP][oO][rR][tT][aA][nN][tT]|[oO][pP][tT][iI][oO][nN][aA][lL])" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    Class =>
      lexmatch tail with longest {
        (re"^\.[a-zA-Z][a-zA-Z0-9_\-]*" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Mixin =>
      lexmatch tail with longest {
        (re"^[a-zA-Z][a-zA-Z0-9_\-]*\(" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    BlockMixin =>
      lexmatch tail with longest {
        (re"^(\+|-)[a-zA-Z][a-zA-Z0-9_\-]*\(" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Bem =>
      lexmatch tail with longest {
        (re"^[\-_]+[a-z][a-zA-Z0-9_\-]*" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Reference =>
      lexmatch tail with longest {
        (re"^(/|&)(-|_|:|\.|#|[a-z])" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    LoneAmp =>
      lexmatch tail with longest {
        (
          re"^&{1}[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    Word =>
      lexmatch tail with longest {
        (re"^\$?[\-_]*[a-zA-Z0-9]+[a-zA-Z0-9_\-]*" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Member =>
      lexmatch tail with longest {
        (re"^(\.|\[)[a-zA-Z0-9_\-'\"\]]+" as matched, after=_) =>
          Some(matched.length())
        _ => None
      }
    Operators =>
      lexmatch tail with longest {
        (
          re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*([.]{2,3}|&&|\|\||\*\*|[?!=:]?=|[\-+*/%<>]=?|\?:|~)" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    ParenQuote =>
      lexmatch tail with longest {
        (
          re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[\"')])" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    Interpolation =>
      lexmatch tail with longest {
        (
          re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*\$?[a-zA-Z0-9_\-]+" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    Pseudo =>
      lexmatch tail with longest {
        (re"^[a-z\-]+" as matched, after=_) => Some(matched.length())
        _ => None
      }
    BlankRest =>
      lexmatch tail with longest {
        (
          re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    StarFollow =>
      lexmatch tail with longest {
        (
          re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(,|\.|#|\[|:|\u007b))" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
    WordFollow =>
      lexmatch tail with longest {
        (
          re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-])" as matched,
          after=_,
        ) => Some(matched.length())
        _ => None
      }
  }
}
