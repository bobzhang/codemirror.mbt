# SQL

`mode(dialect~)` is SQL in one of CodeMirror's dialects as a `Mode[State]`;
`tokenizer` is standard SQL erased. The dialect is configuration, a
`Dialect` value: `standard`, `mysql`, `mariadb`, `sqlite`, `postgres`,
`mssql`, `plsql`, `hive`, `cassandra`, `gql`, `greenplum`, `sparksql`,
`esper` and `trino`, all listed in `dialects`. The registry names them
`sql`, the dialect names, and the aliases `postgresql`, `pgsql`, `tsql` and
`cql`.

A dialect holds CodeMirror's word lists (keywords, built-in types, atoms,
client commands and date words), its operator, bracket and punctuation
characters, and its lexical options: backslash escapes, `"` as a string or
an identifier quote, `` ` `` and `[...]` identifiers, `#` and `//` comments,
`N'...'`, `E'...'` and `_charset'...'` strings, hexadecimal and binary
literals, `.5` and `5.`, and variable sigils such as `@` and `:`.
`dialects.mbt` is generated from CodeMirror's table by `gen_dialects.py`.

Words match case-insensitively. Keywords and atoms (`NULL`, `TRUE`) are
keywords; built-in types, and date words on no other list, are
`type+builtin`; client commands are `keyword+builtin`. Any other word is a
name: a function before `(`, a property after `.`, and otherwise a
variable. Quoted identifiers and `@variables` are variables. Strings are
strings, with a doubled quote and (where the dialect has them) backslash
sequences as escapes.

The state is which construct the next line continues: code, a block comment
at its nesting depth, or a string with its quote and whether backslashes
escape in it.

## Comparison with CodeMirror

Every dialect runs on the same sample. The groups are the same in each,
in different amounts, because the dialects' word lists differ:

| Old → new | Units per dialect | Why |
| --- | ---: | --- |
| gap → variable | 123 to 317 | A name that is no listed word is a variable |
| type → type+builtin | 16 to 88 | Built-in types carry the builtin modifier |
| variable → property | 29 | A column after `.` is a property; CodeMirror styled `.id` as one `variable-2` |
| variable → punctuation | 8 | The `.` itself |
| variable+builtin+readonly → keyword | 8 to 58 | Atoms (`NULL`, `TRUE`) are keywords, as in MoonBit. T-SQL lists `AND`, `IN`, `JOIN` and others as atoms, so it has 58 |
| gap → function | 1 to 23 | A name before `(` is a call, such as `MAX(`, or `VARCHAR(` where the dialect does not list `VARCHAR` |
| gap → type+builtin | 9 in plsql and gql | `TIMESTAMP` is a date word on no other list of theirs, so it is a type |
| string → escape | 2 | The doubled quote in `'O''Brien'` is an escaped quote |
| operator → punctuation | 2 in trino | Trino lists `[` and `]` as operators; brackets are always punctuation |

Agreement by dialect, in units out of 636:

| Dialect | Agree |
| --- | ---: |
| sql | 329 |
| mysql | 421 |
| mariadb | 421 |
| sqlite | 411 |
| postgres | 436 |
| mssql | 293 |
| plsql | 373 |
| hive | 374 |
| cassandra | 330 |
| gql | 230 |
| greenplum | 411 |
| sparksql | 298 |
| esper | 360 |
| trino | 397 |

`WITH RECURSIVE t(n)` shows the limit of the call rule: `t` is a table
name, but a name directly before `(` reads as a function.

SQL also differs where the sample has no example:

- `x'1F'` and `b'101'` are one number; `N'...'`, `E'...'` and `_utf8'...'`
  are one string with their prefix. CodeMirror styled the prefix as a
  keyword.
- A date word before a literal, `DATE '2020-01-01'`, is a type and a
  string. CodeMirror styled the whole as a number, and ODBC's
  `{d '2020-01-01'}` as well; here the braces are punctuation.
- Backslash sequences in strings are escapes where the dialect honors them.
- `[name]` is a quoted identifier in T-SQL.
- `?` before a space, `,`, `)` or `;` is a positional parameter, a
  variable, in every dialect.
- MySQL's client commands `\G` and the like are `keyword+builtin`, and
  `\N` is a keyword.
- PostgreSQL's dollar-quoted strings (`$$ ... $$`) are not recognized, as
  in CodeMirror.
