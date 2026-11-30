///|
let keywords : Array[String] = [
  "_", "var", "let", "actor", "class", "enum", "extension", "import", "protocol",
  "struct", "func", "typealias", "associatedtype", "open", "public", "internal",
  "fileprivate", "private", "deinit", "init", "new", "override", "self", "subscript",
  "super", "convenience", "dynamic", "final", "indirect", "lazy", "required", "static",
  "unowned", "unowned(safe)", "unowned(unsafe)", "weak", "as", "is", "break", "case",
  "continue", "default", "else", "fallthrough", "for", "guard", "if", "in", "repeat",
  "switch", "where", "while", "defer", "return", "inout", "mutating", "nonmutating",
  "isolated", "nonisolated", "catch", "do", "rethrows", "throw", "throws", "async",
  "await", "try", "didSet", "get", "set", "willSet", "assignment", "associativity",
  "infix", "left", "none", "operator", "postfix", "precedence", "precedencegroup",
  "prefix", "right", "Any", "AnyObject", "Type", "dynamicType", "Self", "Protocol",
  "__COLUMN__", "__FILE__", "__FUNCTION__", "__LINE__",
]

///|
let defining_keywords : Array[String] = [
  "var", "let", "actor", "class", "enum", "extension", "import", "protocol", "struct",
  "func", "typealias", "associatedtype", "for",
]

///|
let atoms : Array[String] = ["true", "false", "nil", "self", "super", "_"]

///|
let types : Array[String] = [
  "Array", "Bool", "Character", "Dictionary", "Double", "Float", "Int", "Int8", "Int16",
  "Int32", "Int64", "Never", "Optional", "Set", "String", "UInt8", "UInt16", "UInt32",
  "UInt64", "Void",
]

///|
let operators : String = "+-/*%=|&<>~^?!"

///|
let punc : String = ":;,.(){}[]"

///|
let vocabulary : Map[String, String] = {
  let out = Map([])
  for k in keywords {
    out[k] = "keyword"
  }
  for k in defining_keywords {
    out[k] = "define"
  }
  for k in atoms {
    out[k] = "atom"
  }
  for k in types {
    out[k] = "variable-2"
  }
  out
}

///|
let longest_word : Int32 = vocabulary
  .keys()
  .fold(init=0, (n, k) => n.max(k.length()))
