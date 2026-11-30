ADDON_UPSTREAM.push("mode/pug/pug.js")
ADDON_CASES.runmode_pug = async () => {
  const response = await fetch("/.repos/codemirror5/mode/pug/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const result = [runModeTranscript("text/x-pug", doc.querySelector("textarea").value)]
  CodeMirror.defineMode("pug-test-filter", () => ({
    startState() { return {lines: 0} },
    token(stream, state) {
      if (stream.sol()) state.lines++
      stream.skipToEnd()
      return "filter-" + state.lines
    },
  }))
  for (const spec of ["pug", "text/x-jade"]) {
    const mode = CodeMirror.getMode({indentUnit: 2, tabSize: 4}, spec)
    const state = CodeMirror.startState(mode)
    function read(st, line) {
      const stream = new CodeMirror.StringStream(line, 4)
      let zero = 0
      while (!stream.eol()) {
        stream.start = stream.pos
        const style = mode.token(stream, st)
        result.push([stream.start, stream.pos, stream.current(), style])
        zero = stream.pos === stream.start ? zero + 1 : 0
        if (zero > 8) throw new Error("Pug did not advance")
      }
    }
    for (const line of [
      'div(a=import("x") b=done)',
      String.raw`div(a=/\p{Script=Greek}/u b=done)`,
      'a(href=base + path title=user.name checked)',
      'div(a=ok ? yes : no b=done data!=value)',
      "button(class={'is-active': ok, 1234: other} title=name)",
      "p(opts={async load(){}, get name(){return 1}} title=name)",
      "script(opts={*items(){}, async(){}, get [name](){return 1}} type='text/plain').",
      "  const n = 2",
      'p(title=`hello ${name}` id="😀") Hello #{name}',
      'if ready', '  +widget(user)', 'else', '  p no',
      'script.', '  const planet = "🌎";', 'style.', '  .x { color: red; }',
      '<b>inline HTML</b>', 'div(a=fn(',
    ]) read(state, line)
    const fork = CodeMirror.copyState(mode, state)
    read(fork, '  fork) forkAttr=one)')
    read(state, '  original) originalAttr=two)')
    read(state, ":pug-test-filter")
    read(state, "  first")
    const embedded = CodeMirror.copyState(mode, state)
    read(embedded, "  fork")
    read(state, "  original")
    read(state, "p outside")
    read(state, "script(\u00a0TyPe\ufeff='text/plain').")
    read(state, "  const n = 2")
  }
  return JSON.stringify(result)
}
