ADDON_UPSTREAM.push("mode/sparql/sparql.js")
ADDON_CASES.runmode_sparql = async () => {
  const response=await fetch("/.repos/codemirror5/mode/sparql/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("application/sparql-query",doc.querySelector("#code").value)]
  out.push(runModeTranscript("sparql",[
    "PREFIX pre.x-2: <http://example.org/>", "SELECT ?ζ·_ ?😀 $x ? AS K", "WHERE {",
    '?s pre:a.%GZ :x\\?y; < # comment', '$o pre:a:%aB "multi', '  # still string\\" ok".', '}', "@en-US_",
  ].join("\r\n")))
  const mode=CodeMirror.getMode({indentUnit:3},"sparql")
  const st=CodeMirror.startState(mode)
  out.push([mode.name,mode.lineComment])
  function scan(line,state,pos=0,start=pos,hidden=0,once=false) {
    const s = new CodeMirror.StringStream(line,4)
    s.pos=pos; s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos, style=mode.token(s,state)
      out.push([s.start,s.pos,style,...["x","}","]",")"].map(txt=>mode.indent(state,txt))])
      if(once||s.eol())break
      if(s.pos<=before)throw Error("SPARQL tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan("xx{ ?s [ :p",st,2,0,2)
  const copy=CodeMirror.copyState(mode,st)
  scan('xx\t "open',st,2,2,2)
  scan('xx] }',copy,2,2,2)
  scan('xx still string".',st,2,2,2)
  scan("xCOUNT",st,3,1,0,true)
  scan("😀select",st,1,1,0,true)
  scan("x",st,6,0,0,true)
  CodeMirror.defineMode("sparql-embedded-qname", cfg => CodeMirror.multiplexingMode(
    CodeMirror.getMode(cfg,"text/plain"), {open:"<%",close:"%>",mode:CodeMirror.getMode(cfg,"sparql")}))
  const source="a".repeat(256*1024)+"<%"+"x.x ".repeat(64)+"%>"
  const embedded=[]
  CodeMirror.runMode(source,"sparql-embedded-qname",(text,style,line,start)=>embedded.push([text.length,style,line,start]))
  out.push(embedded)
  return JSON.stringify(out)
}
