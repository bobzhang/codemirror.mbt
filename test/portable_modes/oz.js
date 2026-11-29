ADDON_UPSTREAM.push("mode/oz/oz.js")
ADDON_CASES.runmode_oz = async () => {
  const response = await fetch("/.repos/codemirror5/mode/oz/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-oz", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 3}, "text/x-oz")
  const state = CodeMirror.startState(mode)
  function scan(line, target) {
    const stream = new CodeMirror.StringStream(line, 4)
    let retries = 0
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, target)
      out.push([stream.current(), style, stream.pos])
      retries = stream.pos === stream.start ? retries + 1 : 0
      if (retries > 1) throw Error("Oz did not advance")
    }
    out.push(mode.indent(target, "end", "end"))
  }
  scan("proc $ ".repeat(6), state)
  scan("class Bad", state)
  scan("meth `name` `greedy`", state)
  scan("fun {F x} if x then x else 0 end end", state)
  scan("/* 😀", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("still open", copy)
  scan("*/ ~0x1 ~.5 2e~3 end", state)
  scan("*/ meth 🙂",copy)
  return JSON.stringify(out)
}
