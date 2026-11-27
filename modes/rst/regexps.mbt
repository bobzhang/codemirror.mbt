// GENERATED from mode/rst/rst.js. Do not edit.

///|
let rx_tail : @js.RegExp = @js.RegExp::new("^(?:\\s*|\\W|$)")

///|
let rx_name : @js.RegExp = @js.RegExp::new(
  "^(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)",
)

///|
let rx_text2 : @js.RegExp = @js.RegExp::new("^(?:[^\\`]+)")

///|
let rx_section : @js.RegExp = @js.RegExp::new(
  "^([!'#$%&\"()*+,-./:;<=>?@\\[\\\\\\]^_`{|}~])\\1{3,}\\s*$",
)

///|
let rx_explicit : @js.RegExp = @js.RegExp::new("^\\.\\.\\s+")

///|
let rx_link : @js.RegExp = @js.RegExp::new(
  "^_(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`):(?:\\s*|\\W|$)|^__:(?:\\s*|\\W|$)",
)

///|
let rx_directive : @js.RegExp = @js.RegExp::new(
  "^(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)::(?:\\s*|\\W|$)",
)

///|
let rx_substitution : @js.RegExp = @js.RegExp::new(
  "^\\|(?:[^\\s\\|](?:[^\\|]*[^\\s\\|])?)\\|\\s+(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)::(?:\\s*|\\W|$)",
)

///|
let rx_footnote : @js.RegExp = @js.RegExp::new(
  "^\\[(?:\\d+|#(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)?|\\*)](?:\\s*|\\W|$)",
)

///|
let rx_citation : @js.RegExp = @js.RegExp::new(
  "^\\[(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)\\](?:\\s*|\\W|$)",
)

///|
let rx_substitution_ref : @js.RegExp = @js.RegExp::new(
  "^\\|(?:[^\\s\\|](?:[^\\|]*[^\\s\\|])?)\\|",
)

///|
let rx_footnote_ref : @js.RegExp = @js.RegExp::new(
  "^\\[(?:\\d+|#(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)?|\\*)]_",
)

///|
let rx_citation_ref : @js.RegExp = @js.RegExp::new(
  "^\\[(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)\\]_",
)

///|
let rx_link_ref1 : @js.RegExp = @js.RegExp::new(
  "^(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)__?",
)

///|
let rx_link_ref2 : @js.RegExp = @js.RegExp::new("^`(?:[^\\`]+)`_")

///|
let rx_role_pre : @js.RegExp = @js.RegExp::new(
  "^:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?):`(?:[^\\`]+)`(?:\\s*|\\W|$)",
)

///|
let rx_role_suf : @js.RegExp = @js.RegExp::new(
  "^`(?:[^\\`]+)`:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?):(?:\\s*|\\W|$)",
)

///|
let rx_role : @js.RegExp = @js.RegExp::new(
  "^:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?):(?:\\s*|\\W|$)",
)

///|
let rx_directive_name : @js.RegExp = @js.RegExp::new(
  "^(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)",
)

///|
let rx_directive_tail : @js.RegExp = @js.RegExp::new("^::(?:\\s*|\\W|$)")

///|
let rx_substitution_text : @js.RegExp = @js.RegExp::new(
  "^\\|(?:[^\\s\\|](?:[^\\|]*[^\\s\\|])?)\\|",
)

///|
let rx_substitution_sepa : @js.RegExp = @js.RegExp::new("^\\s+")

///|
let rx_substitution_name : @js.RegExp = @js.RegExp::new(
  "^(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)",
)

///|
let rx_substitution_tail : @js.RegExp = @js.RegExp::new("^::(?:\\s*|\\W|$)")

///|
let rx_link_head : @js.RegExp = @js.RegExp::new("^_")

///|
let rx_link_name : @js.RegExp = @js.RegExp::new(
  "^(?:(?:[^\\W\\d_](?:[\\w!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)|`(?:[^\\W\\d_](?:[\\w\\s!\"#$%&'()\\*\\+,\\-\\./:;<=>\\?]*[^\\W_])?)`)|_",
)

///|
let rx_link_tail : @js.RegExp = @js.RegExp::new("^:(?:\\s*|\\W|$)")

///|
let rx_verbatim : @js.RegExp = @js.RegExp::new("^::\\s*$")

///|
let rx_examples : @js.RegExp = @js.RegExp::new("^\\s+(?:>>>|In \\[\\d+\\]:)\\s")

///|
let rx_strong : @js.RegExp = @js.RegExp::new(
  "^\\*\\*[^\\*\\s](?:[^\\*]*[^\\*\\s])?\\*\\*",
)

///|
let rx_emphasis : @js.RegExp = @js.RegExp::new(
  "^\\*[^\\*\\s](?:[^\\*]*[^\\*\\s])?\\*",
)

///|
let rx_literal : @js.RegExp = @js.RegExp::new("^``[^`\\s](?:[^`]*[^`\\s])``")

///|
let rx_number : @js.RegExp = @js.RegExp::new("^(?:[\\d]+(?:[\\.,]\\d+)*)")

///|
let rx_positive : @js.RegExp = @js.RegExp::new(
  "^(?:\\s\\+[\\d]+(?:[\\.,]\\d+)*)",
)

///|
let rx_negative : @js.RegExp = @js.RegExp::new(
  "^(?:\\s\\-[\\d]+(?:[\\.,]\\d+)*)",
)

///|
let rx_uri : @js.RegExp = @js.RegExp::new(
  "^[Hh][Tt][Tt][Pp][Ss]?:\\/\\/(?:[\\d\\w.-]+)\\.(?:\\w{2,6})(?:\\/[\\d\\w\\#\\%\\&\\-\\.\\,\\/\\:\\=\\?\\~]+)*",
)
