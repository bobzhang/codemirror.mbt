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
  // An embedding keeps the physical prefix and hides everything past its cutoff.
  for (const [name, text, from, to] of [
    ["gfm", "ahttps://e.co/p", 1, 15],
    ["gfm", "](https://e.co/p", 2, 16],
    ["gfm", "😀https://e.co/p trailing", 2, 16],
    ["yaml", "a#tag", 1, 5],
    ["yaml", "😀#tag", 2, 6],
    ["yaml", "😀 #tag hidden", 3, 7],
  ]) {
    const mode = CodeMirror.getMode({indentUnit: 2}, name)
    const state = CodeMirror.startState(mode)
    const stream = new CodeMirror.StringStream(text.slice(0, to), 4)
    stream.start = stream.pos = from
    const style = mode.token(stream, state)
    out.push([name, stream.pos - from, style])
  }
  CodeMirror.defineMode("frontmatter-unit", () => ({
    token(stream) { stream.next(); return "s" }
  }))
  for (const [seed, a, b] of [
    ["", "https://e.co", "x"], ["", "https://e.co", " "],
    ["", "https://e.co", "# h"], ["", "https://e.co", "## more"],
    ["", "*em* tail", "> quote"], ["", "- item", "ordinary text"],
    ["", "paragraph", "~~~"], ["", "## title", "*em*"],
    ["~~~frontmatter-unit", "#42", "x"], ["~~~frontmatter-unit", "*ab*", "~~~"],
  ]) {
    for (const full of [false, true]) {
      const gfm = CodeMirror.getMode({indentUnit: 2}, "gfm")
      const state = CodeMirror.startState(gfm)
      function step(stream) {
        stream.start = stream.pos
        for(let attempt=0; attempt<10; attempt++) {
          const style = gfm.token(stream, state)
          if(stream.pos>stream.start) {
            out.push([stream.current(), style, stream.pos])
            return
          }
        }
        throw Error("GFM stream did not advance")
      }
      function drain(stream) { while(!stream.eol()) step(stream) }
      if(seed) drain(new CodeMirror.StringStream(seed, 4))
      const first = new CodeMirror.StringStream(a, 4)
      const other = new CodeMirror.StringStream(b, 4)
      step(first)
      if(full) drain(other); else step(other)
      drain(first)
    }
  }
  return JSON.stringify(out)
}
