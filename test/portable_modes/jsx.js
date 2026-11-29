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
  const customStreams = new WeakSet()
  let activeParent
  CodeMirror.defineMode("portable-jsx-hook-base", () => ({
    startState(base = 17) { out.push(["child-base",base]); return {skipped: 0} },
    token(stream, state) { return /[{}]/.test(stream.next()) ? null : state.skipped ? "after" : "before" },
    expressionAllowed(stream, state) {
      out.push(["allowed",stream.pos,state.skipped,customStreams.has(stream)]); return true
    },
    skipExpression(state) {
      ++state.skipped
      const copied = CodeMirror.copyState(custom, activeParent)
      out.push(["skipped",state.skipped,CodeMirror.innerMode(custom, activeParent).mode.name,
        CodeMirror.innerMode(custom, copied).mode.name])
    },
    indent() { return 0 },
  }))
  const custom = CodeMirror.getMode({indentUnit:2}, {name:"jsx",base:"portable-jsx-hook-base"})
  function scanCustom(st, text) {
    const raw = new CodeMirror.StringStream(text)
    customStreams.add(raw)
    activeParent = st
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
  // Both versions of the MoonBit JS bridge advance a negative position once
  // and clamp a negative token start. Pin its two public results separately
  // from the raw mode callbacks, whose signed positions are tested in MoonBit.
  if (location.pathname.endsWith("native.html")) {
    const mode=CodeMirror.getMode({indentUnit:2},"text/jsx")
    for (const [prefix,line,start,pos,end,inner] of [
      ["<A","abc//",-2,-2,-1,"xml"],["<A>{x","x}",-1,1,2,"javascript"]
    ]) {
      const state=CodeMirror.startState(mode)
      const first=new CodeMirror.StringStream(prefix)
      let attempts=0
      while (!first.eol() && ++attempts<20) {
        first.start=first.pos
        mode.token(first,state)
      }
      const next=new CodeMirror.StringStream(line)
      next.start=start
      next.pos=pos
      if (mode.token(next,state)!=null || next.pos!==end ||
          CodeMirror.innerMode(mode,state).mode.name!==inner) throw Error("JSX signed callback")
    }
  }
  return JSON.stringify(out)
}
