ADDON_UPSTREAM.push("addon/mode/multiplex.js","mode/jsx/jsx.js")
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
  CodeMirror.defineMode("portable-jsx-window", () => ({
    token(stream) { stream.skipToEnd(); return "host" },
    expressionAllowed() { return false },
    skipExpression() {},
    indent() { return 0 },
  }))
  const outer = CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-window"})
  const text = CodeMirror.getMode({}, "text/plain")
  const mux = CodeMirror.multiplexingMode(outer, {open:"[",close:"]",mode:text})
  const ms = CodeMirror.startState(mux), line = new CodeMirror.StringStream("pre[x]post")
  let steps = 0
  while (!line.eol() && ++steps < 12) {
    line.start = line.pos
    const style = mux.token(line, ms)
    out.push(["window",line.current(),style,line.string])
  }
  if (line.pos !== 10 || line.string !== "pre[x]post") throw Error("truncated JSX host")
  const signed = new CodeMirror.StringStream("xa")
  signed.start = -1; signed.pos = 1
  outer.token(signed,CodeMirror.startState(outer))
  out.push(["signed-host",signed.start,signed.current()])
  const wrappedStreams = new WeakSet()
  CodeMirror.defineMode("portable-jsx-wrapped-base", () => ({
    token(stream) { stream.next(); return null },
    expressionAllowed(stream) { return wrappedStreams.has(stream) },
    indent() { return 0 },
    skipExpression() {},
  }))
  const nested = CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-wrapped-base"})
  const wrapped = {
    startState() {return CodeMirror.startState(nested)},
    token(stream, state) {wrappedStreams.add(stream);return nested.token(stream,state)},
    indent(state,text,line) {return nested.indent(state,text,line)},
  }
  function scanAll(mode,state,raw) {
    const styles = []
    let calls = 0
    while(!raw.eol()) {
      raw.start=raw.pos
      const style=mode.token(raw,state)
      if(raw.pos>raw.start) styles.push([raw.current(),style])
      if(++calls>4*raw.string.length+8) throw Error("nested JSX failed to advance")
    }
    return styles
  }
  const wrappedMux=CodeMirror.multiplexingMode(wrapped,{open:"[",close:"]",mode:text})
  out.push(scanAll(wrappedMux,CodeMirror.startState(wrappedMux),new CodeMirror.StringStream("<A/>[x]")))
  const tsx=CodeMirror.getMode({indentUnit:2},"text/typescript-jsx")
  const tsxMux=CodeMirror.multiplexingMode(tsx,{open:"[",close:"]",mode:text})
  const msx=CodeMirror.startState(tsxMux)
  const comparisons=scanAll(tsxMux,msx,new CodeMirror.StringStream("a<b;[x]".repeat(512)))
  out.push(["changing prefix",comparisons.length,comparisons.filter(t=>t[0]==="<"&&t[1]==="operator").length])
  let reentrant, parent, once=false
  CodeMirror.defineMode("portable-jsx-reentrant-base", () => ({
    token(stream) {
      if(!once && stream.peek()==="{") {
        once=true
        reentrant.token(new CodeMirror.StringStream("<B/>"),parent)
      }
      stream.next(); return null
    },
    expressionAllowed() {return true},
    skipExpression() {},
    indent() {return 0},
  }))
  reentrant=CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-reentrant-base"})
  parent=CodeMirror.startState(reentrant)
  out.push(scanAll(reentrant,parent,new CodeMirror.StringStream("<A>{")))
  let before, beforeState, checking=false
  CodeMirror.defineMode("portable-jsx-reentrant-check", () => ({
    token(stream) {stream.next();return "outer-js"},
    expressionAllowed() {
      if(checking) return true
      checking=true
      before.token(new CodeMirror.StringStream("<B/>"),beforeState)
      return false
    },
    skipExpression() {},
    indent() {return 0},
  }))
  before=CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-reentrant-check"})
  beforeState=CodeMirror.startState(before)
  const initial=new CodeMirror.StringStream("<A")
  out.push(["reentrant check",before.token(initial,beforeState),initial.pos])
  const childStreams=new WeakSet()
  CodeMirror.defineMode("portable-jsx-observed-child",()=>({
    token(stream) {childStreams.add(stream);return stream.next()==="<" ? "operator" : "variable"},
    expressionAllowed(stream) {return !childStreams.has(stream)},
    skipExpression(){}, indent(){return 0},
  }))
  const observed=CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-observed-child"})
  out.push(scanAll(observed,CodeMirror.startState(observed),new CodeMirror.StringStream("a<b")))
  const scripts=CodeMirror.getMode({indentUnit:2},{name:"htmlmixed",tags:{script:[["type",new RegExp("^text/jsx$"),"jsx"]]}})
  const fragments=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream('<script type="text/jsx"><A/></script>'.repeat(256)))
  out.push(["JSX siblings",fragments.filter(([t,s])=>t==="A"&&s==="tag").length])
  const braced='<script type="text/jsx"><A>{x}</A></script>'.repeat(256)
  const bracedTokens=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream(
    braced+'<img alt="'+'x'.repeat(4096)+'">'))
  out.push(["braced JSX siblings",bracedTokens.filter(([t,s])=>t==="x"&&s==="variable").length])
  let columnWork=0
  CodeMirror.defineMode("portable-jsx-columns",()=>({
    indent(){return 0},
    token(stream) {
      columnWork+=Math.max(0,stream.start-stream.lastColumnPos)
      stream.column()
      stream.next()
      return "column"
    },
  }))
  const columns=CodeMirror.getMode({indentUnit:2},{name:"htmlmixed",tags:{script:[
    ["type",/^x-columns$/,"portable-jsx-columns"]]}})
  for(const n of [128,256]){
    columnWork=0
    const line='<script type="x-columns">'+"\tf();".repeat(n)+"</script>"
    const seen=scanAll(columns,CodeMirror.startState(columns),new CodeMirror.StringStream(line,4))
    if(columnWork>2*line.length)throw Error("foreign token lost its column cache")
    out.push(["column cache",seen.filter(([,style])=>style==="column").length])
  }
  const childJSX=CodeMirror.getMode({indentUnit:2},{name:"jsx",base:"portable-jsx-columns"})
  const clippedColumns=CodeMirror.multiplexingMode(childJSX,{open:"[[",close:"]]",mode:text})
  for(const n of [128,256]){
    columnWork=0
    const line="\tf();".repeat(n)+"[[x]]"
    const tokens=scanAll(clippedColumns,CodeMirror.startState(clippedColumns),new CodeMirror.StringStream(line,4))
    if(columnWork>2*line.length)throw Error("clipped foreign token lost its column cache")
    out.push(["clipped column cache",tokens.filter(([,style])=>style==="column").length])
  }
  const child = CodeMirror.getMode({indentUnit:2},"javascript")
  for (const derived of [true,false]) {
    const name = derived ? "portable-jsx-derived-window" : "portable-jsx-reused-window"
    CodeMirror.defineMode(name, () => ({
      startState(base) {return CodeMirror.startState(child,base)},
      copyState(state) {return CodeMirror.copyState(child,state)},
      expressionAllowed(stream,state) {return child.expressionAllowed(stream,state)},
      skipExpression(state) {child.skipExpression(state)},
      indent(state,after,line) {return child.indent(state,after,line)},
      token(stream,state) {
        const {string,start,pos,lineStart,lastColumnPos,lastColumnValue}=stream
        const view = derived ? Object.create(stream) : stream
        view.string=string.slice(start)
        view.pos=pos-start
        view.start=view.lineStart=view.lastColumnPos=view.lastColumnValue=0
        let end=pos
        try {
          const style=child.token(view,state)
          end=start+view.pos
          return style
        } finally {
          Object.assign(stream,{string,start,lineStart,lastColumnPos,lastColumnValue,pos:end})
        }
      },
    }))
    const parent=CodeMirror.getMode({indentUnit:2},{name:"jsx",base:name})
    const state=CodeMirror.startState(parent), stream=new CodeMirror.StringStream("<A>{x}</A>")
    let calls=0
    while (!stream.eol()) {
      stream.start=stream.pos
      const style=parent.token(stream,state), inner=CodeMirror.innerMode(parent,state).mode.name
      out.push([name,stream.current(),style,inner])
      if ((stream.current()==="}" && inner!=="xml") ||
          (stream.current()==="A" && style!=="tag") || ++calls>20) throw Error("JSX child window")
    }
  }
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
