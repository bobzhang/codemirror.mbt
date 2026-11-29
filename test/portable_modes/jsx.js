ADDON_UPSTREAM.push("mode/jsx/jsx.js")
ADDON_CASES.runmode_jsx = async () => {
  const response = await fetch("/.repos/codemirror5/mode/jsx/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/jsx", doc.querySelector("textarea").value)]
  for (const mime of ["text/jsx","text/typescript-jsx"]) {
    const mode=CodeMirror.getMode({indentUnit:2,tabSize:4},mime)
    const state=CodeMirror.startState(mode)
    function scan(st,line) {
      out.push(["indent", mode.indent(st,line.trimStart(),line)])
      const s=new CodeMirror.StringStream(line,4)
      let zero=0
      while (!s.eol()) {
        s.start=s.pos
        const style=mode.token(s,st)
        out.push([s.current(),style,s.pos,CodeMirror.innerMode(mode,st).mode.name])
        zero=s.pos<=s.start?zero+1:0
        if(zero>5) throw Error("JSX did not advance")
      }
    }
    scan(state, "const f = <T,>(v: T) => <B title={v}>")
    const copy=CodeMirror.copyState(mode,state)
    scan(copy, "nested {ok ? <A /* hi")
    scan(copy, "*/ x={42}/> : null}</B>;")
    scan(state, "😀𠮷 {value}</B>; f / 2")
    scan(state, "const fragment = <><A {...props}/></>;")
    scan(state, "const generic = <X<Y>, > (x: X) => x;")
  }
  return JSON.stringify(out)
}
