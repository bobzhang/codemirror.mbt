ADDON_UPSTREAM.push("mode/sas/sas.js")
ADDON_CASES.runmode_sas = async () => {
  const source = await fetch("/.repos/codemirror5/mode/sas/index.html")
  const doc = new DOMParser().parseFromString(await source.text(), "text/html")
  const out = [runModeTranscript("text/x-sas", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 4}, "text/x-sas")
  const state = CodeMirror.startState(mode)
  function scan(line, s) {
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, s)
      out.push([stream.current(), style, stream.pos])
      if (stream.pos <= stream.start) throw Error("SAS did not advance")
    }
  }
  scan("data work.demo;", state)
  scan("\t * first statement;", state)
  scan("if x eq y then do;", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("run;", copy)
  scan("%macro m(x);", copy)
  scan("%let a=&x;", copy)
  scan("%mend ;", copy)
  scan("x.😀 y. value; .25e-3 0x0a 0077", state)
  scan('"continued', state)
  scan("/* comment", state)
  scan('ends */ tail";', state)
  return JSON.stringify(out)
}
