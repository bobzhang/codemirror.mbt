ADDON_UPSTREAM.push('addon/mode/multiplex.js','mode/xml/xml.js','mode/javascript/javascript.js',
  'mode/css/css.js','mode/htmlmixed/htmlmixed.js','mode/ruby/ruby.js','mode/clike/clike.js','mode/htmlembedded/htmlembedded.js')
ADDON_CASES.runmode_htmlembedded=async()=>{
  const src=await(await fetch('/.repos/codemirror5/mode/htmlembedded/index.html')).text()
  const demo=new DOMParser().parseFromString(src,'text/html').querySelector('textarea').value
  const rows=[runModeTranscript('application/x-ejs',demo)]
  for(const [mime,code] of [['application/x-ejs','let x=1'],['application/x-erb','def x'],
    ['application/x-aspx','class X'],['application/x-jsp','class Y']]){
    rows.push(runModeTranscript(mime,"<b title='<%= 1 %>'><%-- 😀 --%><% "+code+" %></b>"))
  }
  rows.push(runModeTranscript('application/x-erb','<p><% def title\n s = "😀\nstill %>text</p>'))
  rows.push(runModeTranscript({name:'htmlembedded',scriptingModeSpec:'ruby',
    open:/<\?rb?/,close:/\?>/}, '<b><?r def x ?>ok <?rb end ?></b>'))
  const mode=CodeMirror.getMode({indentUnit:3},'application/x-erb'), state=CodeMirror.startState(mode)
  function line(s,text){
    const stream=new CodeMirror.StringStream(text,4),out=[]
    for(let i=0;!stream.eol();i++){
      if(i>text.length*4+4)throw Error('htmlembedded stalled')
      stream.start=stream.pos
      const style=mode.token(stream,s)
      const indent=mode.indent(s,'next','next'), inn=CodeMirror.innerMode(mode,s)
      out.push([stream.pos,style,indent===CodeMirror.Pass?'pass':indent,inn.mode.name||null])
    }return out
  }
  rows.push(line(state,'<i><% def f'))
  const copy=CodeMirror.copyState(mode,state)
  rows.push(line(copy,'end %></i>'),line(state,'  puts 1'),line(state,'%>ok'))
  CodeMirror.defineMode('embedded-source-probe',()=>({
    token(s) { rows.push([s.string,s.start,s.pos,s.column(),s.sol()]);s.next();return 'variable' }
  }))
  const probe=CodeMirror.getMode({indentUnit:2},{name:'htmlembedded',scriptingModeSpec:'embedded-source-probe'})
  const layered=CodeMirror.multiplexingMode(CodeMirror.getMode({},'text/plain'),{
    open:'{{',close:'}}',mode:probe
  })
  const nested=CodeMirror.startState(layered), raw=new CodeMirror.StringStream('{{<%ab%>}}tail',4)
  raw.hideFirstChars(1,()=>{
    for(let n=0;n<12&&!raw.eol();n++) {
      raw.start=raw.pos
      if(raw.pos===5)raw.string='{{<%aZ%>}}tail'
      const k=layered.token(raw,nested)
      rows.push([raw.start,raw.pos,k||null,raw.string])
    }
  })
  return JSON.stringify(rows)
}
