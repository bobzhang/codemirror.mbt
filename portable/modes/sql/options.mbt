///|
priv struct Words {
  lookup : (String) -> Bool
}

///|
fn Words::has(self : Words, word : String) -> Bool {
  (self.lookup)(word)
}

///|
fn table(entries : Map[String, Json]) -> Words {
  { lookup: word => entries.contains(word), }
}

///|
fn words(s : String) -> Words {
  let m = Map([])
  for w in s.split(" ") {
    m[w.to_owned()] = Json::null()
  }
  table(m)
}

///|
let no_words : Words = table(Map([]))

///|
let standard_keywords : Words = words(sql_keywords)

///|
let standard_builtin : Words = words(default_builtin)

///|
let standard_dates : Words = words("date time timestamp")

///|
let standard_atoms : Words = words("false true null")

///|
priv enum Hook {
  Variable
  Identifier(UInt16)
  Client
}

///|
priv struct Conf {
  indent_unit : Int32
  client : Words
  atoms : Words
  builtin : Words
  keywords : Words
  date_sql : Words
  support : Words
  hooks : Map[Int32, Hook]
  backslash_string_escapes : Bool
  operator_chars : UnitRule
  brackets : UnitRule
  punctuation : UnitRule
}

///|
fn one_of(chars : String) -> UnitRule {
  (line, i) => line.get(i) is Some(c) && chars.contains_code_unit(c)
}

///|
fn read_words(
  opts : Map[String, Json],
  key : String,
  fallback : Words,
  foreign : (Json) -> Words?,
) -> Words {
  match opts.get(key) {
    Some(Object(o) as j) =>
      match foreign(j) {
        Some(live) => live
        None => table(o.copy())
      }
    _ => fallback
  }
}

///|
// The generated dialect manifests use anchored, unflagged character classes
// consisting entirely of literal ASCII punctuation. The editor can additionally
// supply a JavaScript regexp with its own flags and lastIndex.
fn literal_class(j : Json) -> UnitRule? {
  guard j is Object({ "$regexp": String(src), "flags": String(""), .. }) &&
    src.has_prefix("^[") &&
    src.has_suffix("]") else {
    return None
  }
  let out = StringBuilder()
  let mut i = 2
  while i < src.length() - 1 {
    let mut c = src[i]
    if c == '\\' {
      i += 1
      guard i < src.length() - 1 else { return None }
      c = src[i]
    } else if c is ('-' | ']') || (i == 2 && c == '^') {
      return None
    }
    guard c < 128 && !@lexer.ascii_word(c) else { return None }
    out.write_char(c.to_int().to_char().unwrap())
    i += 1
  }
  Some(one_of(out.to_string()))
}

///|
fn read_rule(
  opts : Map[String, Json],
  key : String,
  fallback : String,
  foreign : (Json) -> UnitRule?,
) -> UnitRule {
  if opts.get(key) is Some(j) {
    if literal_class(j) is Some(rule) {
      return rule
    }
    if foreign(j) is Some(rule) {
      return rule
    }
  }
  one_of(fallback)
}

///|
/// Code unit used to dispatch a CodeMirror SQL character hook.
pub fn hook_key(key : String) -> Int32 {
  match key.length() {
    0 => -1
    1 => key[0].to_int()
    _ => -2
  }
}

///|
fn make_conf(
  opts : Map[String, Json],
  indent_unit : Int32,
  foreign_words~ : (Json) -> Words? = _ => None,
  foreign_rule~ : (Json) -> UnitRule? = _ => None,
) -> Conf {
  let hooks = Map([])
  if opts.get("hooks") is Some(Object(entries)) {
    for k, v in entries {
      let hook : Hook = match v {
        String("var") => Variable
        String("identifier") => Identifier('`')
        String("identifierDoublequote") => Identifier('"')
        String("client") => Client
        _ => continue
      }
      hooks[hook_key(k)] = hook
    }
  }
  {
    indent_unit,
    hooks,
    support: read_words(opts, "support", no_words, foreign_words),
    keywords: read_words(opts, "keywords", standard_keywords, foreign_words),
    client: read_words(opts, "client", no_words, foreign_words),
    atoms: read_words(opts, "atoms", standard_atoms, foreign_words),
    builtin: read_words(opts, "builtin", standard_builtin, foreign_words),
    date_sql: read_words(opts, "dateSQL", standard_dates, foreign_words),
    backslash_string_escapes: !(opts.get("backslashStringEscapes")
    is Some(False)),
    operator_chars: read_rule(
      opts, "operatorChars", "*+-%<>!=&|~^/", foreign_rule,
    ),
    brackets: read_rule(opts, "brackets", "{}()[]", foreign_rule),
    punctuation: read_rule(opts, "punctuation", ";.,:", foreign_rule),
  }
}

///|
let sql_keywords : String = "alter and as asc between by count create delete desc distinct drop from group having in insert into is join like not on or order select set table union update values where limit "

///|
let default_builtin : String = "bool boolean bit blob enum long longblob longtext medium mediumblob mediumint mediumtext time timestamp tinyblob tinyint tinytext text bigint int int1 int2 int3 int4 int8 integer float float4 float8 double char varbinary varchar varcharacter precision real date datetime year unsigned signed decimal numeric"
