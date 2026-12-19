# Generate dialects.mbt from CodeMirror 5's SQL dialect table, as ported in
# portable/modes/sql/mimes.mbt. Run from portable/, then `moon fmt`:
#   python3 syntax/sql/gen_dialects.py modes/sql/mimes.mbt syntax/sql/dialects.mbt
import re, json, sys, textwrap
src = open(sys.argv[1]).read()
order = [
  ("text/x-sql", "standard", "Standard SQL"),
  ("text/x-mysql", "mysql", "MySQL"),
  ("text/x-mariadb", "mariadb", "MariaDB"),
  ("text/x-sqlite", "sqlite", "SQLite"),
  ("text/x-pgsql", "postgres", "PostgreSQL"),
  ("text/x-mssql", "mssql", "Microsoft SQL Server (T-SQL)"),
  ("text/x-plsql", "plsql", "Oracle PL/SQL"),
  ("text/x-hive", "hive", "Apache Hive"),
  ("text/x-cassandra", "cassandra", "Cassandra CQL"),
  ("text/x-gql", "gql", "Google Cloud Datastore GQL"),
  ("text/x-gpsql", "greenplum", "Greenplum"),
  ("text/x-sparksql", "sparksql", "Spark SQL"),
  ("text/x-esper", "esper", "Esper EPL"),
  ("text/x-trino", "trino", "Trino"),
]
mimes = {}
for m in re.finditer(r'\(\s*"(text/[^"]+)",\s*"((?:[^"\\]|\\.)*)"\s*,?\s*\)', src):
    mimes[m.group(1)] = json.loads(json.loads('"' + m.group(2) + '"'))
default = mimes["text/x-sql"]
sql_keywords = "alter and as asc between by count create delete desc distinct drop from group having in insert into is join like not on or order select set table union update values where limit"
default_builtin = "bool boolean bit blob enum long longblob longtext medium mediumblob mediumint mediumtext time timestamp tinyblob tinytext text bigint int int1 int2 int3 int4 int8 integer float float4 float8 double char varbinary varchar varcharacter precision real date datetime year unsigned signed decimal numeric"
def regex_chars(r, fallback):
    if r is None: return fallback
    s = r["$regexp"]; assert s.startswith("^[") and s.endswith("]"), s
    body = s[2:-1]; out = ""; i = 0
    while i < len(body):
        c = body[i]
        if c == "\\": i += 1; c = body[i]
        out += c; i += 1
    return out
def words(d, key, fallback):
    if key not in d: return fallback
    return " ".join(sorted(w.lower() for w in d[key]))
def mbt_string(s, indent="    "):
    if not s: return '""'
    lines = textwrap.wrap(s, 72, break_long_words=False, break_on_hyphens=False)
    return "(\n" + "\n".join(indent + "#|" + l for l in lines) + "\n" + indent[:-2] + ")"
def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')
out = ["// GENERATED from CodeMirror 5's mode/sql/sql.js dialect table (via",
       "// portable/modes/sql/mimes.mbt) by gen_dialects.py. Do not edit.",
       "// Word lists are lower case and separated by white space.", ""]
for mime, ident, title in order:
    d = mimes[mime]
    support = set(d.get("support", {}))
    hooks = d.get("hooks", {})
    fields = [
      ("keywords", words(d, "keywords", sql_keywords)),
      ("builtin", words(d, "builtin", default_builtin)),
      ("atoms", words(d, "atoms", "false null true")),
      ("client", words(d, "client", "")),
      ("dates", words(d, "dateSQL", "date time timestamp")),
    ]
    out.append("///|")
    out.append(f"/// {title} (`{mime}`).")
    out.append(f"pub let {ident} : Dialect = {{")
    out.append(f'  name: "{"sql" if ident == "standard" else ident}",')
    for k, v in fields:
        out.append(f"  {k}: {mbt_string(v)},")
    out.append(f'  operator_chars: "{esc(regex_chars(d.get("operatorChars"), "*+-%<>!=&|~^/"))}",')
    out.append(f'  brackets: "{esc(regex_chars(d.get("brackets"), "{}()[]"))}",')
    out.append(f'  punctuation: "{esc(regex_chars(d.get("punctuation"), ";.,:"))}",')
    out.append(f'  backslash_escapes: {"false" if d.get("backslashStringEscapes") is False else "true"},')
    for flag, name in [("doubleQuote","double_quote_strings"),("nCharCast","n_char_cast"),("charsetCast","charset_cast"),("binaryNumber","binary_numbers"),("hexNumber","hex_numbers"),("decimallessFloat","decimalless_floats"),("zerolessFloat","zeroless_floats"),("commentSlashSlash","slash_comments"),("commentHash","hash_comments"),("commentSpaceRequired","dash_comment_space"),("escapeConstant","escape_constants")]:
        out.append(f"  {name}: {'true' if flag in support else 'false'},")
    var_chars = "".join(sorted(k for k, v in hooks.items() if v == "var"))
    ident_quotes = "".join(sorted(("`" if v == "identifier" else '"') for k, v in hooks.items() if v in ("identifier", "identifierDoublequote")))
    out.append(f'  variable_sigils: "{esc(var_chars)}",')
    out.append(f'  identifier_quotes: "{esc(ident_quotes)}",')
    out.append(f'  client_commands: {"true" if any(v == "client" for v in hooks.values()) else "false"},')
    out.append(f'  bracket_identifiers: {"true" if ident == "mssql" else "false"},')
    out.append("}")
    out.append("")
open(sys.argv[2], "w").write("\n".join(out))
