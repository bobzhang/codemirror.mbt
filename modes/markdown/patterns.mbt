///|
let list_re : @string.Regex = re"^(?:[*\-+]|^[0-9]+([.)]))[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]+"

///|
let setext_header_re : @string.Regex = re"^ {0,3}(?:={1,}|-{2,})[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*$"

///|
let fenced_code_re : @string.Regex = re"^(~~~+|```+)[ \t]*([A-Za-z0-9_/+#\-]*)[^\n`]*$"

///|
let link_def_re : @string.Regex = re"^[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*\[[^\]]+?\]:[^\r\n\u{2028}\u{2029}]*$"

///|
let only_hashes_re : @string.Regex = re"^#+$"

///|
let image_re : @string.Regex = re"^\[[^\]]*\] ?(?:\(|\[)"

///|
let image_alt_re : @string.Regex = re"^[^\]]*\](\([^\r\n\u{2028}\u{2029}]*?\)| ?\[[^\r\n\u{2028}\u{2029}]*?\])"

///|
let link_text_end_re : @string.Regex = re"^[^\r\n\u{2028}\u{2029}]*?\]"

///|
let link_after_re : @string.Regex = re"^(?:\([^\r\n\u{2028}\u{2029}]*?\)| ?\[[^\r\n\u{2028}\u{2029}]*?\])"

///|
let url_re : @string.Regex = re"^(https?|ftps?)://(?:[^\\>]|\\[^\r\n\u{2028}\u{2029}])+>"

///|
let email_re : @string.Regex = re"^[^> \\]+@(?:[^\\>]|\\[^\r\n\u{2028}\u{2029}])+>"

///|
let html_open_re : @string.Regex = re"^(!--|\?|!\[[Cc][Dd][Aa][Tt][Aa]\[|[A-Za-z][A-Za-z0-9\-]*(?:[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]+[A-Za-z_:.\-]+(?:[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*=[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*[^>]+)?)*[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*(?:>|$))"

///|
let md_attr_re : @string.Regex = re"markdown[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*=[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*('|\"){0,1}1('|\"){0,1}"

///|
let html_close_re : @string.Regex = re"^/[A-Za-z0-9_]*?>"

///|
let non_ws_start_re : @string.Regex = re"^[^\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]"

///|
let emoji_re : @string.Regex = re"^(?:[a-z_0-9+][a-z_0-9+\-]*|-[a-z_0-9+][a-z_0-9+\-]*):"

///|
let footnote_re : @string.Regex = re"^([^\]\\]|\\[^\r\n\u{2028}\u{2029}])*\]:"

///|
let footnote_body_re : @string.Regex = re"^([^\]\\]|\\[^\r\n\u{2028}\u{2029}])+"

///|
let non_ws_run_re : @string.Regex = re"^[^\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]+"

///|
let link_title_re : @string.Regex = re"^(?:[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]+(?:\"(?:[^\"\\]|\\[^\r\n\u{2028}\u{2029}])+\"|'(?:[^'\\]|\\[^\r\n\u{2028}\u{2029}])+'|\((?:[^)\\]|\\[^\r\n\u{2028}\u{2029}])+\)))?"

///|
let blank_re : @string.Regex = re"^[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*$"

///|
let leading_ws_re : @string.Regex = re"^[\u{09}-\u{0D}\u{20}\u{A0}\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}]*"

///|
let atx_free : @string.Regex = re"^(#+)"

///|
let atx_header : @string.Regex = re"^(#+)(?: |$)"

///|
fn next_heading(line : String?) -> Int32? {
  guard line is Some(text) && setext_header_re.execute(text[:]) is Some(mark) else {
    return None
  }
  Some(if mark.content()[0] == '=' { 1 } else { 2 })
}
