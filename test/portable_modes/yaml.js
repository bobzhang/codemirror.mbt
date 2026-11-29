// Compare the pinned YAML mode and the browser adapter on identical streams.
ADDON_UPSTREAM.push('mode/yaml/yaml.js')
ADDON_CASES.runmode_yaml = async () => {
  const response = await fetch("/.repos/codemirror5/mode/yaml/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({tabSize: 4}, "text/yaml")
  const state = CodeMirror.startState(mode)
  const out = [mode.name, mode.lineComment, mode.fold]
  function scan(line, state, hidden = 0) {
    const first = out.length
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = stream.pos = hidden
    stream.hideFirstChars(hidden, () => {
      while (!stream.eol()) {
        const style = mode.token(stream, state)
        if (stream.pos <= stream.start || stream.pos > line.length)
          throw new Error("YAML token range " + JSON.stringify([line, stream.start, stream.pos]))
        out.push([stream.start, stream.pos, style])
        stream.start = stream.pos
      }
    })
    return out.slice(first)
  }
  scan("  \tkey: |", state, 2)
  const copy = CodeMirror.copyState(mode, state)
  scan("    dedented: true", state, 2)
  const continued = scan("  \t   still literal", copy, 2)
  if (continued.length !== 1 || continued[0][2] !== "string")
    throw new Error("The YAML state copy lost its block scalar")
  scan("  \t  other: 1", state, 2)
  for (const [line, pos, hidden] of [["text", -2, -2], ["😀.", -1, 0], ["abc", -6, 0], ["abc", 5, 0]]) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = stream.pos = pos
    const fresh = CodeMirror.startState(mode)
    const style = stream.hideFirstChars(hidden, () => mode.token(stream, fresh))
    out.push([stream.pos, style])
  }
  return JSON.stringify([
    runModeTranscript("text/x-yaml", doc.querySelector("#code").value),
    runModeTranscript("text/yaml", [
      "---", "map: {n: -1.,??, b: [x\\,y, z]}", "s: &ref.-",
      "u: 'a\\'b' # 😀", "  - \tname: YES", "😀𠮷: 123 ", "block: >",
      "  # indented", "  😀", "x#bad: yes", "x:\u00a0on", "...",
    ].join("\r\n")), out,
  ])
}
