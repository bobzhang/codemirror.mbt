ADDON_UPSTREAM.push("mode/sql/sql.js")
ADDON_CASES.runmode_sql = async () => {
  const response = await fetch("/.repos/codemirror5/mode/sql/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-sql", doc.querySelector("textarea").value)]
  const query = [
    "SELECT .02e+10, 0b10, 0xAF, x'FF', N'q', _utf8\"a\" FROM t WHERE x = ?;",
    "/* x /* nested */ y */ @@session.name @'u'x'v' \\N :p $k",
    "TIMESTAMP '2026' {ts '2026'} \x60x\x60\x60y\x60 \"😀\" #x --x",
    "E'x\\'y' .name ... -- ok",
  ].join("\n")
  for (const dialect of ["sql", "mssql", "mysql", "mariadb", "sqlite",
      "cassandra", "plsql", "hive", "pgsql", "gql", "gpsql", "sparksql", "esper", "trino"]) {
    out.push(runModeTranscript("text/x-" + dialect, query))
  }
  const custom = {
    name: "sql", keywords: {pick: true}, atoms: {both: true}, builtin: {both: true},
    operatorChars: /^[=~]/i, brackets: /^[<>]/, punctuation: /^[;:]/,
    hooks: {
      "@": stream => { stream.eatWhile(/[a-z]/i); return "custom" },
      "$": stream => { stream.eat("x"); return false },
      "!": stream => { stream.eat("!"); return null },
    },
  }
  const mode = CodeMirror.getMode({indentUnit: 3}, custom)
  const state = CodeMirror.startState(mode)
  const scan = (line, st) => {
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, st)
      out.push([stream.start, stream.pos, stream.current(), style])
      if (stream.pos <= stream.start) throw new Error("SQL token did not advance")
    }
    out.push(mode.indent(st, "a"), mode.indent(st, ")"))
  }
  scan("pick both <> @Me $xmore !! === ~~ ;:  {ts '2026'}", state)
  scan("\t (x /* open", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("close */ )", copy)
  scan("comment stays */ )", state)
  const rewind = CodeMirror.getMode({}, {name:"sql",support:{decimallessFloat:true},
    hooks:{"1":s => { s.backUp(3); return false }}})
  const raw = new CodeMirror.StringStream("1x.z")
  out.push([rewind.token(raw,CodeMirror.startState(rewind)),raw.pos])
  const inner = CodeMirror.getMode({}, "text/x-sql")
  const outer = CodeMirror.getMode({}, {name:"sql",hooks:{"'":s => {
    s.string = s.string.slice(0,3)
    inner.token(s,CodeMirror.startState(inner))
    return false
  }}})
  const state2 = CodeMirror.startState(outer)
  const body = new CodeMirror.StringStream("'ab' SELECT")
  out.push([outer.token(body,state2),body.pos])
  const after = new CodeMirror.StringStream("SELECT")
  out.push([outer.token(after,state2),after.pos])
  return JSON.stringify(out)
}
