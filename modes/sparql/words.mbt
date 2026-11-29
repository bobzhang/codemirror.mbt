///|
let ops : Set[String] = Set::from_array([
  "str", "lang", "langmatches", "datatype", "bound", "sameterm", "isiri", "isuri",
  "iri", "uri", "bnode", "count", "sum", "min", "max", "avg", "sample", "group_concat",
  "rand", "abs", "ceil", "floor", "round", "concat", "substr", "strlen", "replace",
  "ucase", "lcase", "encode_for_uri", "contains", "strstarts", "strends", "strbefore",
  "strafter", "year", "month", "day", "hours", "minutes", "seconds", "timezone",
  "tz", "now", "uuid", "struuid", "md5", "sha1", "sha256", "sha384", "sha512", "coalesce",
  "if", "strlang", "strdt", "isnumeric", "regex", "exists", "isblank", "isliteral",
  "a", "bind",
])

///|
let keywords : Set[String] = Set::from_array([
  "base", "prefix", "select", "distinct", "reduced", "construct", "describe", "ask",
  "from", "named", "where", "order", "limit", "offset", "filter", "optional", "graph",
  "by", "asc", "desc", "as", "having", "undef", "values", "group", "minus", "in",
  "not", "service", "silent", "using", "insert", "delete", "union", "true", "false",
  "with", "data", "copy", "to", "move", "add", "create", "drop", "clear", "load",
  "into",
])
