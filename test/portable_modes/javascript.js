ADDON_CASES.runmode_javascript = async () => {
  const out = []
  for (const [page, mime] of [
    ["index", "text/javascript"],
    ["typescript", "text/typescript"],
    ["json-ld", "application/ld+json"],
  ]) {
    const response = await fetch("/.repos/codemirror5/mode/javascript/" + page + ".html")
    const doc = new DOMParser().parseFromString(await response.text(), "text/html")
    out.push(runModeTranscript(mime, doc.querySelector("#code").value))
  }
  const example = [
    "class Counter<T> {",
    "  #count = 0b1_0n;",
    "  get value() { return this.#count; }",
    "}",
    "const f = (x: T): Array<T> => x?.value ?? 0o6_2;",
    "async /* multiline? */ function example(𠮷, y = .2_5e+2) {",
    "\tconst re = /[a\\/]😀/iy; const dup = /x/gg;",
    "  return `value: ${𠮷 + y}`;",
    "}",
  ].join("\n")
  for (const mime of ["text/javascript", "text/typescript"]) out.push(runModeTranscript(mime, example))
  const mode = CodeMirror.getMode({indentUnit: 2}, "text/javascript")
  const state = CodeMirror.startState(mode)
  function scan(line, target) {
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, target)
      out.push([stream.current(), style, stream.pos])
    }
  }
  scan("function f(x) { /*", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("*/ return x; }", copy)
  scan("still comment */ return x; }", state)
  const helperState = CodeMirror.startState(mode)
  const expr = new CodeMirror.StringStream("")
  out.push(mode.expressionAllowed(expr, helperState))
  mode.skipExpression(helperState)
  scan("+ 42", helperState)
  return JSON.stringify(out)
}
