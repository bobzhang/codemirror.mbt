///|
let unnamed_definition : Array[String] = ["interface"]

///|
let named_definition : Array[String] = [
  "module", "library", "macro", "C-struct", "C-union", "C-function", "C-callable-wrapper",
]

///|
let type_parameterized_definition : Array[String] = [
  "class", "C-subtype", "C-mapped-subtype",
]

///|
let other_parameterized_definition : Array[String] = [
  "method", "function", "C-variable", "C-address",
]

///|
let simple_definition : Array[String] = [
  "constant", "variable", "generic", "domain", "C-pointer-type", "table",
]

///|
let statement : Array[String] = [
  "if", "block", "begin", "method", "case", "for", "select", "when", "unless", "until",
  "while", "iterate", "profiling", "dynamic-bind",
]

///|
let separator : Array[String] = [
  "finally", "exception", "cleanup", "else", "elseif", "afterwards",
]

///|
let other : Array[String] = [
  "above", "below", "by", "from", "handler", "in", "instance", "let", "local", "otherwise",
  "slot", "subclass", "then", "to", "keyed-by", "virtual",
]

///|
let signaling_calls : Array[String] = [
  "signal", "error", "cerror", "break", "check-type", "abort",
]

///|
/// Word -> style; later groups override earlier ones, as in the original.
let style_lookup : Map[String, String] = {
  let m = Map([])
  let keyword = []
  keyword.append(statement)
  keyword.append(separator)
  keyword.append(other)
  let definition = []
  definition.append(type_parameterized_definition)
  definition.append(unnamed_definition)
  definition.append(named_definition)
  definition.append(other_parameterized_definition)
  for
    group in [
      (keyword, "keyword"),
      (definition, "def"),
      (simple_definition, "def"),
      (signaling_calls, "builtin"),
    ] {
    let (ws, style) = group
    for w in ws {
      m[w] = style
    }
  }
  m
}

///|
let longest_word : Int32 = style_lookup
  .keys()
  .fold(init=0, (n, w) => n.max(w.length()))
