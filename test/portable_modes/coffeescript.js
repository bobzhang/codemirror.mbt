ADDON_UPSTREAM.push('mode/coffeescript/coffeescript.js')
ADDON_CASES.runmode_coffeescript = async () => {
  const response=await fetch('/.repos/codemirror5/mode/coffeescript/index.html')
  const html=new DOMParser().parseFromString(await response.text(),'text/html')
  const source=[
    "square = (x) ->", "\treturn x * x", "z = ->", "  if yes then xs[0]", "x = /x/ + a / b",
    "1..4 -3.1.2 0x101 0123 1E3 -1e-3", "a.is or= and= &&= ||= a$0 @name @0",
    "### multi", "", "  comment ### /xx/g", "#### doc", "x = '''line", "𝄞'''",
    "x = ///a", "/ending///", "q = 'rule\\𠮷", " end'", "obj.", "if true then return off", "?. .. ....",
  ].join('\r\n')
  const out=[runModeTranscript("text/x-coffeescript",html.querySelector('#code').value)]
  for (const mime of ['application/vnd.coffeescript','text/x-coffeescript','text/coffeescript',{name:'coffeescript',singleLineStringErrors:true}]) {
    out.push(runModeTranscript(mime,source))
  }
  const m=CodeMirror.getMode({indentUnit:3},'text/coffeescript')
  const st=CodeMirror.startState(m,2); out.push([m.name,m.lineComment,m.fold])
  function scan(line,state,hidden=0,pos=hidden,start=pos,once=false) {
    const s=new CodeMirror.StringStream(line,4)
    s.start=start;s.pos=pos
    s.hideFirstChars(hidden,()=>{
      do {
        const before=s.pos, style=m.token(s,state)
        out.push([s.start,s.pos,style,['value',')','}',']'].map(x=>m.indent(state,x))])
        if(once || s.eol())break
        if(s.pos<=before)throw Error('CoffeeScript did not advance')
        s.start=s.pos
      }while(!s.eol())
    })
  }
  scan('xx\tif x',st,2)
  scan('xx\tf = (',st,2)
  const copy=CodeMirror.copyState(m,st)
  scan('xx x)',st,2)
  scan('xx\t\ty, [2',copy,2)
  scan('xx\t])',copy,2)
  scan('xif.else',st,0,3,1,true)
  scan('𠮷var',st,0,1,1,true)
  return JSON.stringify(out)
}
