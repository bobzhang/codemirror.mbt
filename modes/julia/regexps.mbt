// GENERATED from mode/julia/julia.js. Do not edit.

///|
let operators_re : @js.RegExp = @js.RegExp::new(
  "^(([<>]:)|([<>=]=)|([!=]==)|(<<=?)|(>>>?=?)|(=>?)|(--?>)|(<--[->]?)|(\\/\\/)|([\\\\%*+\\-<>!\\/^|&\\u00F7\\u22BB]=?)|(\\?)|(\\$)|(~)|(:)|(\\u00D7)|(\\u2208)|(\\u2209)|(\\u220B)|(\\u220C)|(\\u2218)|(\\u221A)|(\\u221B)|(\\u2229)|(\\u222A)|(\\u2260)|(\\u2264)|(\\u2265)|(\\u2286)|(\\u2288)|(\\u228A)|(\\u22C5)|(\\b(in|isa)\\b(?!.?\\()))",
  flags="",
)

///|
let delimiters_re : @js.RegExp = @js.RegExp::new("^[;,()[\\]{}]", flags="")

///|
let identifiers_re : @js.RegExp = @js.RegExp::new(
  "^[_A-Za-z\\u00A1-\\u2217\\u2219-\\uFFFF][\\w\\u00A1-\\u2217\\u2219-\\uFFFF]*!*",
  flags="",
)

///|
let chars_re : @js.RegExp = @js.RegExp::new(
  "^((\\\\[0-7]{1,3})|(\\\\x[A-Fa-f0-9]{1,2})|(\\\\[abefnrtv0%?'\"\\\\])|(([^\\u0027\\u005C\\uD800-\\uDFFF]|[\\uD800-\\uDFFF][\\uDC00-\\uDFFF])))'",
  flags="",
)

///|
let openers_re : @js.RegExp = @js.RegExp::new(
  "^((begin)|(function)|(type)|(struct)|(immutable)|(let)|(macro)|(for)|(while)|(quote)|(if)|(else)|(elseif)|(try)|(finally)|(catch)|(do))\\b",
  flags="",
)

///|
let closers_re : @js.RegExp = @js.RegExp::new(
  "^((end)|(else)|(elseif)|(catch)|(finally))\\b",
  flags="",
)

///|
let keywords_re : @js.RegExp = @js.RegExp::new(
  "^((if)|(else)|(elseif)|(while)|(for)|(begin)|(let)|(end)|(do)|(try)|(catch)|(finally)|(return)|(break)|(continue)|(global)|(local)|(const)|(export)|(import)|(importall)|(using)|(function)|(where)|(macro)|(module)|(baremodule)|(struct)|(type)|(mutable)|(immutable)|(quote)|(typealias)|(abstract)|(primitive)|(bitstype))\\b",
  flags="",
)

///|
let builtins_re : @js.RegExp = @js.RegExp::new(
  "^((true)|(false)|(nothing)|(NaN)|(Inf))\\b",
  flags="",
)

///|
let macro_re : @js.RegExp = @js.RegExp::new(
  "^@[_A-Za-z\\u00A1-\\uFFFF][\\w\\u00A1-\\uFFFF]*!*",
  flags="",
)

///|
let symbol_re : @js.RegExp = @js.RegExp::new(
  "^:[_A-Za-z\\u00A1-\\uFFFF][\\w\\u00A1-\\uFFFF]*!*",
  flags="",
)

///|
let string_prefixes_re : @js.RegExp = @js.RegExp::new(
  "^(`|([_A-Za-z\\u00A1-\\uFFFF]*\"(\"\")?))",
  flags="",
)

///|
let macro_operators_re : @js.RegExp = @js.RegExp::new(
  "^@(([<>]:)|([<>=]=)|(<<=?)|(>>>?=?)|(=>)|(--?>)|(<--[->]?)|(\\/\\/)|(\\.{2,3})|([\\.\\\\%*+\\-<>!\\/^|&]=?)|(\\?)|(\\$)|(~)|(:))",
  flags="",
)

///|
let symbol_operators_re : @js.RegExp = @js.RegExp::new(
  "^:(([<>]:)|([<>=]=)|(<<=?)|(>>>?=?)|(=>)|(--?>)|(<--[->]?)|(\\/\\/)|(\\.{2,3})|([\\.\\\\%*+\\-<>!\\/^|&]=?)|(\\?)|(\\$)|(~)|(:))",
  flags="",
)

///|
/// Inline regexps of the token functions, in source order.
let inline_res : Array[@js.RegExp] = [
  @js.RegExp::new("^'+", flags=""), // 0
  @js.RegExp::new("\\.{4,}", flags=""), // 1
  @js.RegExp::new("\\.{1,3}", flags=""), // 2
  @js.RegExp::new("^::(?![:\\$])", flags=""), // 3
  @js.RegExp::new("^{[^}]*}(?=\\()", flags=""), // 4
  @js.RegExp::new("^\\.?\\d", flags=""), // 5
  @js.RegExp::new("^im\\b", flags=""), // 6
  @js.RegExp::new("^0x\\.[0-9a-f_]+p[\\+\\-]?[_\\d]+", flags="i"), // 7
  @js.RegExp::new("^0x[0-9a-f_]+", flags="i"), // 8
  @js.RegExp::new("^0b[01_]+", flags="i"), // 9
  @js.RegExp::new("^0o[0-7_]+", flags="i"), // 10
  @js.RegExp::new(
    "^(?:(?:\\d[_\\d]*)?\\.(?!\\.)(?:\\d[_\\d]*)?|\\d[_\\d]*\\.(?!\\.)(?:\\d[_\\d]*))?([Eef][\\+\\-]?[_\\d]+)?",
    flags="i",
  ), // 11
  @js.RegExp::new("^\\d[_\\d]*(e[\\+\\-]?\\d+)?", flags="i"), // 12
  @js.RegExp::new(".*?(?=[,;{}()=\\s]|$)", flags=""), // 13
  @js.RegExp::new(".*?(?={|})", flags=""), // 14
  @js.RegExp::new(".*?(?=(#=|=#))", flags=""), // 15
  @js.RegExp::new("\\\\u([a-f0-9]{1,4})(?=')", flags="i"), // 16
  @js.RegExp::new("\\\\U([A-Fa-f0-9]{5,8})(?=')", flags=""), // 17
  @js.RegExp::new("^[^']+(?=')", flags=""), // 18
  @js.RegExp::new("[`\"]", flags=""), // 19
  @js.RegExp::new("[^\\\\`\"]", flags=""), // 20
]
