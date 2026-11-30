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
    const tabbed=CodeMirror.startState(mode)
    scan(tabbed,"\t<A>{f(a,")
    scan(tabbed,"\t\tb)}</A>")
    const scope=CodeMirror.startState(mode)
    for(const line of ["function f(a) {","  <A>{0}</A>","  \\u0062()","}","a"]) scan(scope,line)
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
  const config={indentUnit:2,tabSize:4}
  const text=CodeMirror.getMode(config,"text/plain")
  const customName="portable-jsx-delegated"
  CodeMirror.defineMode(customName,()=>({
    startState(){return {tokens:0}},
    copyState(state){return {...state}},
    indent(state){return state.tokens},
    token(stream,state){
      ++state.tokens
      stream.next()
      return state.tokens%2 ? "odd" : "even"
    },
    expressionAllowed(){return false},
    skipExpression(){},
  }))
  const custom=CodeMirror.getMode(config,{name:"jsx",base:customName})
  const customState=CodeMirror.startState(custom)
  function delegated(state,line) {
    out.push(["delegated base",scanAll(custom,state,new CodeMirror.StringStream(line,4)),
      custom.indent(state,"",""),CodeMirror.innerMode(custom,state).mode.name])
  }
  delegated(customState,"<A/>")
  delegated(CodeMirror.copyState(custom,customState),"aa")
  delegated(customState,"x")
  const tsx=CodeMirror.getMode({indentUnit:2},"text/typescript-jsx")
  const tsxMux=CodeMirror.multiplexingMode(tsx,{open:"[",close:"]",mode:text})
  const msx=CodeMirror.startState(tsxMux)
  const comparisons=scanAll(tsxMux,msx,new CodeMirror.StringStream("a<b;[x]".repeat(512)))
  out.push(["changing prefix",comparisons.length,comparisons.filter(t=>t[0]==="<"&&t[1]==="operator").length])
  const scripts=CodeMirror.getMode({indentUnit:2},{name:"htmlmixed",tags:{script:[["type",new RegExp("^text/jsx$"),"jsx"]]}})
  const fragments=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream('<script type="text/jsx"><A/></script>'.repeat(256)))
  out.push(["JSX siblings",fragments.filter(([t,s])=>t==="A"&&s==="tag").length])
  const braced='<script type="text/jsx"><A>{x}</A></script>'.repeat(256)
  const bracedTokens=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream(
    braced+'<img alt="'+'x'.repeat(4096)+'">'))
  out.push(["braced JSX siblings",bracedTokens.filter(([t,s])=>t==="x"&&s==="variable").length])
  const compareScripts='<script type="text/jsx">if(a<b) f()</script>'.repeat(32)
  const img='<img src="data:image/png;base64,'+'x'.repeat(262144)+'">'
  for (const suffix of [
    img, '<img alt="'+'1,'.repeat(65536)+'">',
    img+'<script type="text/jsx">const id=<T,>(x:T)=>x; const view=<A/></script>',
    '<svg>'+'<path d="M0,0L10,10Z"/>'.repeat(2048)+'</svg>',
  ]) {
    const compared=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream(compareScripts+suffix))
    out.push(["comparison scripts",compared.filter(([text,style])=>text==="<" && style==="operator").length,
      compared.filter(([text,style])=>text==="A" && style==="tag").length])
  }
  const attrScripts='<script type="text/jsx">const v=<A ok={a<b}/></script>'.repeat(32)
  const svg='<svg>'+'<path d="M0,0L10,10Z"/>'.repeat(2048)+'</svg>'
  const attrTokens=scanAll(scripts,CodeMirror.startState(scripts),new CodeMirror.StringStream(attrScripts+svg))
  out.push(["attribute comparisons",attrTokens.filter(([text,style])=>text==="A"&&style==="tag").length])
  const jsx=CodeMirror.getMode(config,"text/jsx"), reused=CodeMirror.startState(jsx)
  const row='render([<A ok={a<b}/>,'+'<B/>,'.repeat(256)+'<img src="'+ 'x'.repeat(8192)+'"/>]);'
  scanAll(jsx,reused,new CodeMirror.StringStream(row))
  const copied=CodeMirror.copyState(jsx,reused)
  for (const state of [reused,copied]) {
    const equalRow=Array.from(row).join('')
    const tokens=scanAll(jsx,state,new CodeMirror.StringStream(equalRow))
    out.push(["equal row",tokens.filter(([text,style])=>text==="B"&&style==="tag").length])
  }
  const firstRow='render([<img src="'+'x'.repeat(8192)+'"/>,<A ok={a<b}/>,'+'<B/>,'.repeat(256)+']);'
  scanAll(jsx,reused,new CodeMirror.StringStream(firstRow))
  const changedRow=firstRow.replace('a<b','a+b')
  for (const state of [CodeMirror.copyState(jsx,reused),reused]) {
    const tokens=scanAll(jsx,state,new CodeMirror.StringStream(changedRow))
    out.push(["edited row",tokens.filter(([text,style])=>text==="B"&&style==="tag").length])
  }
  // Both versions of the MoonBit JS bridge advance a negative position once
  // and clamp a negative token start. Pin its two public results separately
  // from the raw mode callbacks, whose signed positions are tested in MoonBit.
  if (location.pathname.endsWith("native.html")) {
    // An externally registered JS base receives its ordinary token callbacks.
    // The original MoonBit bridge does not expose its optional expression hooks.
    let hooks=0
    CodeMirror.defineMode("portable-jsx-foreign-hooks",()=>({
      token(stream){stream.next(); return "foreign"},
      expressionAllowed(){++hooks; return true},
      skipExpression(){++hooks},
      indent(){return 0},
    }))
    const foreign=CodeMirror.getMode(config,{name:"jsx",base:"portable-jsx-foreign-hooks"})
    const delegated=scanAll(foreign,CodeMirror.startState(foreign),new CodeMirror.StringStream("<A/>"))
    if(hooks || delegated.length!==4 || delegated.some(t=>t[1]!=="foreign"))
      throw Error("JSX external base delegation")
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
