///|
let tag_variables_re : @string.Regex = re"^([aA]|[bB]|[iI]|[sS]|[cC][oO][lL]|[eE][mM])$"

///|
let operators_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*([.]{2,3}|&&|\|\||\*\*|[?!=:]?=|[\-+*/%<>]=?|\?:|~)"

///|
let vendor_prefixes_re : @string.Regex = re"^-([mM][oO][zZ]|[mM][sS]|[oO]|[wW][eE][bB][kK][iI][tT])-"

///|
let id_re : @string.Regex = re"^[a-zA-Z][a-zA-Z0-9_\-]*"

///|
let number_re : @string.Regex = re"^-?[0-9]?\.?[0-9]"

///|
let important_re : @string.Regex = re"^([iI][mM][pP][oO][rR][tT][aA][nN][tT]|[oO][pP][tT][iI][oO][nN][aA][lL])"

///|
let class_re : @string.Regex = re"^\.[a-zA-Z][a-zA-Z0-9_\-]*"

///|
let mixin_re : @string.Regex = re"^[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let block_mixin_re : @string.Regex = re"^(\+|-)[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let amp_start_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*&"

///|
let bem_re : @string.Regex = re"^[\-_]+[a-z][a-zA-Z0-9_\-]*"

///|
let reference_re : @string.Regex = re"^(/|&)(-|_|:|\.|#|[a-z])"

///|
let lone_amp_re : @string.Regex = re"^&{1}[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$"

///|
let word_re : @string.Regex = re"^\$?[\-_]*[a-zA-Z0-9]+[a-zA-Z0-9_\-]*"

///|
let member_re : @string.Regex = re"^(\.|\[)[a-zA-Z0-9_\-'\"\]]+"

///|
let delimiter_re : @string.Regex = re"[:;,\u007b\u007d\[\]\(\)]"

///|
let paren_quote_re : @string.Regex = re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[\"')])"

///|
let upper_start_re : @string.Regex = re"^[A-Z]"

///|
let interpolation_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*\$?[a-zA-Z0-9_\-]+"

///|
let pseudo_re : @string.Regex = re"^[a-z\-]+"

///|
let blank_rest_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$"

///|
let selector_start_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(\.|#|:|\[|\*|&)"

///|
let placeholder_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]?\$[a-zA-Z0-9_\-\.\[\]'\"]+$"

///|
let star_follow_re : @string.Regex = re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(,|\.|#|\[|:|\u007b))"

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
let assign_line_re : @string.Regex = re"^-?[a-z][a-zA-Z0-9_\-\.\[\]'\"]*[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*="

///|
let assign_line2_re : @string.Regex = re"^[\$\-]?[a-z][a-zA-Z0-9_\-\.\[\]'\"]*[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*="

///|
let paren_num_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(\(|\)|[0-9])"

///|
let indented_call_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let indented_word_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+[\$\-]?[a-zA-Z]"

///|
let logic_re : @string.Regex = re"^(only|not|and|or)$"

///|
let logic_op_re : @string.Regex = re"^(not|and|or)$"

///|
let max_min_re : @string.Regex = re"^(max|min)"

///|
let percent_re : @string.Regex = re"^[0-9]+%$"

///|
let interp_close_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(\.|#|:|\[|\*|&|>|~|\+|/)"

///|
let alpha_start_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z]"

///|
let brace_amp_re : @string.Regex = re"^(\u007b|[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*&)"

///|
let word_follow_re : @string.Regex = re"^(?:[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-])"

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
let comment_start_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*/(/|\*)"

///|
let block_comment_start_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*/\*"

///|
let assignment_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-\.\[\]'\"]+[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*(\?|:|\+)?="

///|
let call_start_re : @string.Regex = re"^(\+|-)?[a-zA-Z][a-zA-Z0-9_\-]*\("

///|
let return_re : @string.Regex = re"^return"

///|
let trailing_comma_re : @string.Regex = re",[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$"

///|
let leading_ws_re : @string.Regex = re"^[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+"

///|
let prev_selector_re : @string.Regex = re"^(\.|#|:|\[|\*|&|@|\+|-|>|~|/)"

///|
let trailing_equals_re : @string.Regex = re"=[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$"

///|
let prev_var_re : @string.Regex = re"^\$[a-zA-Z0-9_\-\.\[\]'\"]"

///|
let first_assignment_re : @string.Regex = re"^[a-zA-Z0-9_\-]+[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*=[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$"

///|
let assignment_word_re : @string.Regex = re"^[a-zA-Z0-9_\-]+[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*=[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-]"

///|
let plain_word_re : @string.Regex = re"^[\-_]*[a-zA-Z0-9]+[a-zA-Z0-9_\-]*"

///|
let head_word_re : @string.Regex = re"^(\.|#|@|\$|\[|[0-9]|\+|::?|\u007b|>|~|/|&)?[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*[a-zA-Z0-9_\-]*([a-z0-9\-]|\*|/\*)(\(|,)?"
