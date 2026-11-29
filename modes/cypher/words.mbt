///|
let funcs : Array[String] = [
  "abs", "acos", "allshortestpaths", "asin", "atan", "atan2", "avg", "ceil", "coalesce",
  "collect", "cos", "cot", "count", "degrees", "e", "endnode", "exp", "extract",
  "filter", "floor", "haversin", "head", "id", "keys", "labels", "last", "left",
  "length", "log", "log10", "lower", "ltrim", "max", "min", "node", "nodes", "percentilecont",
  "percentiledisc", "pi", "radians", "rand", "range", "reduce", "rel", "relationship",
  "relationships", "replace", "reverse", "right", "round", "rtrim", "shortestpath",
  "sign", "sin", "size", "split", "sqrt", "startnode", "stdev", "stdevp", "str",
  "substring", "sum", "tail", "tan", "timestamp", "tofloat", "toint", "tostring",
  "trim", "type", "upper",
]

///|
let preds : Array[String] = [
  "all", "and", "any", "contains", "exists", "has", "in", "none", "not", "or", "single",
  "xor",
]

///|
let keywords : Array[String] = [
  "as", "asc", "ascending", "assert", "by", "case", "commit", "constraint", "create",
  "csv", "cypher", "delete", "desc", "descending", "detach", "distinct", "drop",
  "else", "end", "ends", "explain", "false", "fieldterminator", "foreach", "from",
  "headers", "in", "index", "is", "join", "limit", "load", "match", "merge", "null",
  "on", "optional", "order", "periodic", "profile", "remove", "return", "scan", "set",
  "skip", "start", "starts", "then", "true", "union", "unique", "unwind", "using",
  "when", "where", "with", "call", "yield",
]

///|
let system_keywords : Array[String] = [
  "access", "active", "assign", "all", "alter", "as", "catalog", "change", "copy",
  "create", "constraint", "constraints", "current", "database", "databases", "dbms",
  "default", "deny", "drop", "element", "elements", "exists", "from", "grant", "graph",
  "graphs", "if", "index", "indexes", "label", "labels", "management", "match", "name",
  "names", "new", "node", "nodes", "not", "of", "on", "or", "password", "populated",
  "privileges", "property", "read", "relationship", "relationships", "remove", "replace",
  "required", "revoke", "role", "roles", "set", "show", "start", "status", "stop",
  "suspended", "to", "traverse", "type", "types", "user", "users", "with", "write",
]

///|
let word_styles : Map[String, String] = {
  let map = Map([])
  for key in system_keywords {
    map[key] = "keyword"
  }
  for key in keywords {
    map[key] = "keyword"
  }
  for key in preds {
    map[key] = "def"
  }
  for key in funcs {
    map[key] = "builtin"
  }
  map
}

///|
let longest_word : Int32 = word_styles
  .keys()
  .fold(init=0, (n, term) => n.max(term.length()))
