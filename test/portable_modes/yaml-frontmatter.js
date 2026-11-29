ADDON_UPSTREAM.push("addon/mode/overlay.js","mode/markdown/markdown.js","mode/gfm/gfm.js",
  "mode/yaml/yaml.js","mode/yaml-frontmatter/yaml-frontmatter.js")
ADDON_CASES["runmode_yaml-frontmatter"] = async () => {
  const response = await fetch("/.repos/codemirror5/mode/yaml-frontmatter/index.html")
  const doc = new DOMParser().parseFromString(await response.text(),"text/html")
  const out = [runModeTranscript("yaml-frontmatter",doc.querySelector("textarea").value)]
  for (const spec of ["yaml-frontmatter",{name:"yaml-frontmatter",base:"javascript"}]) {
    const mode = CodeMirror.getMode({indentUnit:2,tabSize:4},spec)
    const state = CodeMirror.startState(mode)
    function scan(st,line) {
      if (line === "") { if (mode.blankLine) out.push(["blank",mode.blankLine(st)]); return }
      const stream=new CodeMirror.StringStream(line,4)
      const indent=mode.indent(st,line.trimStart(),line)
      out.push(["indent",typeof indent==="number"?indent:null])
      let zero=0
      while (!stream.eol()) {
        stream.start=stream.pos
        const style=mode.token(stream,st)
        out.push([stream.current(),style,stream.pos,CodeMirror.innerMode(mode,st).mode.name])
        zero=stream.pos===stream.start?zero+1:0
        if(zero>8) throw Error("frontmatter did not advance")
      }
    }
    for(const line of ["","---","name: 😀","notes: |","  continued"])scan(state,line)
    const fork=CodeMirror.copyState(mode,state)
    scan(fork,"... *fork*")
    scan(state,"--- const x = 1")
    scan(state,"https://example.com")
    scan(fork,"# title")
  }
  return JSON.stringify(out)
}
