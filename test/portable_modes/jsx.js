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
  CodeMirror.defineMode("portable-jsx-hook-base", () => ({
    startState: () => ({skipped: 0}),
    token(stream, state) { return /[{}]/.test(stream.next()) ? null : state.skipped ? "after" : "before" },
    expressionAllowed(stream, state) { out.push(["allowed",stream.pos,state.skipped]); return true },
    skipExpression(state) { ++state.skipped; out.push(["skipped",state.skipped]) },
    indent() { return 0 },
  }))
  const custom = CodeMirror.getMode({indentUnit:2}, {name:"jsx",base:"portable-jsx-hook-base"})
  function scanCustom(st, text) {
    const raw = new CodeMirror.StringStream(text)
    let zero = 0
    while (!raw.eol()) {
      raw.start = raw.pos
      const style = custom.token(raw,st)
      out.push([raw.current(),style,CodeMirror.innerMode(custom,st).mode.name])
      zero = raw.pos === raw.start ? zero + 1 : 0
      if (zero > 5) throw Error("custom JSX child did not advance")
    }
  }
  const st = CodeMirror.startState(custom)
  scanCustom(st, "x<A>{<B")
  const fork = CodeMirror.copyState(custom, st)
  scanCustom(fork, "/>}</A>y")
  scanCustom(st, " q/>}</A>z")
  return JSON.stringify(out)
}
