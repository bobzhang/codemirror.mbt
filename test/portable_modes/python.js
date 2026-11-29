ADDON_UPSTREAM.push('mode/python/python.js')
ADDON_CASES.runmode_python = async () => {
  const response = await fetch("/.repos/codemirror5/mode/python/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const sample = doc.querySelector("#code").value, cython = doc.querySelector("#code-cython").value
  const source = [
    "@decorator(x)", "class C:", "\tdef f(self, cls):", "\t\treturn f'{{ {self.x!r} }}'",
    'x = rf"""a {{"', '  {f"{(ref or 0)}"} done"""', "lambda x: x", "match 名😀: #ok",
    "   case 1:", "    pass", "0.7E-2 7E+3 8e_ 1.2_3.4 0xF0b10 0L . .. ...",
    "'open\\😀", "print(1)", "False𠮷 None éar a\u2028b", "print repr xrange nonlocal aiter async @ x",
    't = "unterminated', "if x:", " y = (", "  1, 2)", "elif other:", "  pass",
  ].join("\r\n")
  const out = [runModeTranscript("text/x-python", sample), runModeTranscript("text/x-cython", cython)]
  for (const spec of ["text/x-python", "text/x-cython", {name:"python", version:2},
    {name:"python", singleLineStringErrors:true}, {name:"python", extra_keywords:["dat[au]m"], extra_builtins:["N[0-9]+"]}]) {
    out.push(runModeTranscript(spec,source+"\ndatum N23(...);"))
  }
  const custom={name:"python",identifiers:/^[a-z_][\w$]*/i,singleOperators:/^%%/,delimiters:/^[|.]/}
  out.push(runModeTranscript(custom,"abc$xyz %% y | self.value"))
  const frame = document.body.appendChild(document.createElement("iframe"))
  try {
    const ForeignRegExp = frame.contentWindow.RegExp
    const options = {name:"python", identifiers:new ForeignRegExp(custom.identifiers), singleOperators:new ForeignRegExp(custom.singleOperators)}
    out.push(runModeTranscript(options,"abc$xyz %% y"))
  } finally {
    frame.remove()
  }
  const mode = CodeMirror.getMode({indentUnit:3},{name:"python",hangingIndent:5})
  const state = CodeMirror.startState(mode,2)
  out.push([mode.name,mode.fold,mode.closeBrackets,mode.lineComment,["else:"," }","x"].map(s=>mode.electricInput.test(s))])
  function scan(line,st,hidden=0,pos=hidden,start=pos) {
    const stream=new CodeMirror.StringStream(line,4)
    stream.pos=pos;stream.start=start
    stream.hideFirstChars(hidden,()=>{
      while(!stream.eol()){
        const before=stream.pos, style=mode.token(stream,st)
        out.push([stream.start,stream.pos,style])
        if(stream.pos<=before)throw new Error("Python did not advance")
        stream.start=stream.pos
      }
    })
    out.push(["x",")","else:","]"].map(t=>{const col=mode.indent(st,t);return col===CodeMirror.Pass?"Pass":col}))
  }
  scan("xxif x:",state,2)
  scan("xx\tabc = (first,",state,2)
  const copy=CodeMirror.copyState(mode,state)
  scan("xx\t  x)",state,2)
  scan("xx\t  still_open",copy,2)
  scan("xx  )",copy,2)
  scan("  f'{x + y",state)
  scan("}'",state)
  scan(" xlet",state,0,3,2)
  return JSON.stringify(out)
}
