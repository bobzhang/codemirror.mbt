ADDON_UPSTREAM.push('mode/xquery/xquery.js')
ADDON_CASES.runmode_xquery = async () => {
  const get = async path => (await fetch('/.repos/codemirror5/' + path)).text()
  const [page, harness, suite] = await Promise.all([
    get('mode/xquery/index.html'), get('test/mode_test.js'), get('mode/xquery/test.js')
  ])
  const names = [], test = (name, run) => { run(); names.push(name) }
  new Function('test', 'Failure', harness)(test, Error)
  new Function('test', suite)(test)
  const demo = new DOMParser().parseFromString(page, 'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({},'xquery'), state=CodeMirror.startState(mode)
  function line(st, text) {
    const stream=new CodeMirror.StringStream(text,4), out=[]
    let calls=0
    while(!stream.eol()){
      if (++calls > text.length*3 + 6) throw Error('XQuery did not advance')
      stream.start=stream.pos
      const style=mode.token(stream,st)
      out.push([stream.pos,style])
    }
    return out
  }
  const rows=[line(state,"<outer a='quoted")]
  const copy=CodeMirror.copyState(mode,state)
  rows.push(line(state,"text'>😀{declare function fn:a() { 3.4E+8 }}</outer>"),
            line(copy,"rest'/>"), line(state,'(: nested (: x :)'),line(state,' end :) let $x:=2'),
            line(copy,'<![CDATA[a]]><?target x?>'))
  const mixed='(' + Array(4096).fill(`'a',"b"`).join(',') + ')'
  const tokens=line(CodeMirror.startState(mode),mixed)
  const counts={}
  for(const [,style] of tokens) counts[style]=(counts[style]||0)+1
  const grouped=line(CodeMirror.startState(mode), '(' + "'a',".repeat(4096) + '"b")')
  function editedQuotes(before,after) {
    const state=CodeMirror.startState(mode), stream=new CodeMirror.StringStream(before)
    mode.token(stream,state)
    const fork=CodeMirror.copyState(mode,state)
    const out=[]
    for(const [st,text] of [[state,after],[fork,before]]) {
      stream.string=text
      stream.start=stream.pos=4
      out.push([mode.token(stream,st),stream.pos])
    }
    return out
  }
  const body=`'a',"b",`.repeat(4096)+'0', parent=body+'%'
  function consume(text,st,recreate) {
    const s=new CodeMirror.StringStream(text), styles={}
    while(!s.eol()) {
      if(recreate) s.string=parent.slice(0,body.length)
      s.start=s.pos
      const style=mode.token(s,st)
      styles[style]=(styles[style]||0)+s.pos-s.start
    }
    return styles
  }
  const equal=(body+'\n'+body).split('\n'), repeated=CodeMirror.startState(mode)
  const copies=[consume(equal[0],repeated,false),consume(equal[1],repeated,false),
    consume(body,repeated,true)]
  const addresses=line(CodeMirror.startState(mode),'('+Array(256).fill("'2001:db8::1'").join(',')+')')
  const edited=editedQuotes("'a','u' x", "'a','u':x")
  return JSON.stringify([names,rows,[tokens.length,counts,tokens[tokens.length-1],grouped.length,addresses.length,edited,copies],runModeTranscript('application/xquery',demo),
    runModeTranscript('xquery', 'declare function "namespace":get($x){$x};\n<a x="😀"/>')])
}
