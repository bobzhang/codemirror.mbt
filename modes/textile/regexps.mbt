// GENERATED from mode/textile/textile.js. Do not edit.

///|
let re_definition_list_end : @js.RegExp = @js.RegExp::new("^.*=:\\s*$")

///|
let re_type_layout : @js.RegExp = @js.RegExp::new(
  "^(?:div|fn\\d+|h[1-6]|bc|bq|notextile|pre|table|p)(?:\\([^\\(][^\\)]+\\)|\\{[^\\}]+\\}|\\[[^\\[\\]]+\\]|(?:<>|<|>|=)|(?:\\(+|\\)+){1,2})*\\.\\.?(\\s+|$)",
)

///|
let re_list_layout : @js.RegExp = @js.RegExp::new(
  "^(?:#+|\\*+)(?:\\([^\\(][^\\)]+\\)|\\{[^\\}]+\\}|\\[[^\\[\\]]+\\]|(?:<>|<|>|=)|(?:\\(+|\\)+){1,2})*\\s+",
)

///|
let re_draw_table : @js.RegExp = @js.RegExp::new("^\\|.*\\|$")

///|
let re_link_definition : @js.RegExp = @js.RegExp::new("^\\[[^\\s\\]]+\\]\\S+$")

///|
let re_definition_list : @js.RegExp = @js.RegExp::new("^- .*?:=+")

///|
let re_html : @js.RegExp = @js.RegExp::new(
  "^\\s*<(?:\\/)?(\\w+)(?:[^>]+)?>(?:[^<]+<\\/\\1>)?(?:\\s*<(?:\\/)?(\\w+)(?:[^>]+)?>(?:[^<]+<\\/\\1>)?)*$",
)

///|
let re_type : @js.RegExp = @js.RegExp::new(
  "^(?:div|fn\\d+|h[1-6]|bc|bq|notextile|pre|table|p)",
)

///|
let re_header : @js.RegExp = @js.RegExp::new("^h[1-6]")

///|
let re_bq : @js.RegExp = @js.RegExp::new("^bq")

///|
let re_bc : @js.RegExp = @js.RegExp::new("^bc")

///|
let re_foot : @js.RegExp = @js.RegExp::new("^fn\\d+")

///|
let re_notextile : @js.RegExp = @js.RegExp::new("^notextile")

///|
let re_pre : @js.RegExp = @js.RegExp::new("^pre")

///|
let re_div : @js.RegExp = @js.RegExp::new("^div")

///|
let re_table : @js.RegExp = @js.RegExp::new("^table")

///|
let re_text : @js.RegExp = @js.RegExp::new("^[^!\"_=\\*\\[\\(<\\?\\+~\\^%@-]+")

///|
let re_attributes : @js.RegExp = @js.RegExp::new(
  "^(?:\\([^\\(][^\\)]+\\)|\\{[^\\}]+\\}|\\[[^\\[\\]]+\\]|(?:<>|<|>|=)|(?:\\(+|\\)+){1,2})+",
)

///|
let re_list : @js.RegExp = @js.RegExp::new("^(?:#+|\\*+)")

///|
let re_link : @js.RegExp = @js.RegExp::new("^[^\"]+\":\\S")

///|
let re_table_heading : @js.RegExp = @js.RegExp::new("^\\|_\\.")

///|
let re_table_cell_attributes : @js.RegExp = @js.RegExp::new(
  "^(?:[\\/\\\\]\\d+|(?:\\([^\\(][^\\)]+\\)|\\{[^\\}]+\\}|\\[[^\\[\\]]+\\]|(?:<>|<|>|=)|(?:\\(+|\\)+){1,2}))+\\.",
)

///|
let re_table_text : @js.RegExp = @js.RegExp::new(
  "^[^\"_\\*\\[\\(\\?\\+~\\^%@|-]+",
)
