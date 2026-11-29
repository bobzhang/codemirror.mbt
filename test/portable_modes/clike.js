ADDON_UPSTREAM.push('mode/dart/dart.js', 'mode/php/php.js')
ADDON_CASES.runmode_clike = async () => {
  const out = []
  const demos = async dir => {
    const resp = await fetch('/.repos/codemirror5/mode/'+dir+'/index.html')
    return new DOMParser().parseFromString(await resp.text(), 'text/html')
  }
  const docs = await Promise.all(['clike','php','dart'].map(demos))
  const dialects = [
    ['text/x-csrc','c'], ['text/x-c++src','cpp'], ['text/x-java','java'],
    ['text/x-csharp'], ['text/x-scala','scala'], ['text/x-kotlin','kotlin'],
    ['x-shader/x-fragment'], ['text/x-nesc'], ['text/x-objectivec','objectivec'],
    ['text/x-objectivec++'], ['text/x-squirrel'], ['text/x-ceylon','ceylon'],
    ['text/x-php'], ['application/dart'],
  ]
  const probe = ['\tclass A {', 'void f(Var😀 x) {', 'x::y::z(0xEFu, 1e-2);',
    '/* first', 'next /* inner */ value */', '  return "quote";', '}', '}'].join('\n')
  for (const [mime,id] of dialects) {
    const m=CodeMirror.getMode({indentUnit:3,tabSize:4},mime)
    if (id) out.push(runModeTranscript(mime,docs[0].querySelector('#'+id+'-code').value))
    const numbers='0x0f 0b1_00 1. 1.2e-03 1.e+4 .5F 1ULL 2Ll 3uL 4F 0x3_4 2E+0_1'
    out.push([mime,runModeTranscript(mime,probe),runModeTranscript(mime,numbers)])
    const state=CodeMirror.startState(m,2)
    const scan=(s,line,pos,start=pos,hidden=0)=>{
      const stream=new CodeMirror.StringStream(line,4)
      stream.pos=pos; stream.start=start
      return stream.hideFirstChars(hidden,()=>{
        const style=m.token(stream,s)
        return [stream.pos,style??null,['{','}',')','case 1:','member'].map(t=>{
          const n=m.indent(s,t)
          return n===CodeMirror.Pass?'pass':n
        })]
      })
    }
    out.push(scan(state,'hide\t{',5,5,4),scan(state,'hide/*first',4,4,4))
    const copy=CodeMirror.copyState(m,state)
    out.push(scan(copy,'hide*/ x',4,4,4),scan(state,'hidepending',4,4,4),
             scan(copy,'ab😀Identifier',3,1),scan(copy,'A',4,2))
  }
  out.push(runModeTranscript('application/dart',docs[2].querySelector('textarea').value))
  out.push(runModeTranscript('application/x-httpd-php',docs[1].querySelector('textarea').value))
  out.push(runModeTranscript('text/x-php', ['function name($v){', '"$x[0] '+
    '$x->field ' + '{$x}";', '$s=<<<DOC','value $x','DOC;', '// stop ?> next','}'].join('\n')))
  const customRules = {name:'clike', numberStart:/[~]/, number:/^~[0-9]+/,
    isOperatorChar:/[!]/, isPunctuationChar:/[:]/, isIdentifierChar:/[A-Za-z$]/,
    keywords:{Zip:true},types:word=>word==='Hub',isReservedIdentifier:word=>word==='Magic',
    namespaceSeparator:'::',dontIndentStatements:/^Zip$/}
  out.push(runModeTranscript(customRules,'Zip Hub Magic ~123 ! ! :: $item\nZip::Zip'))
  const events=[]
  function resume(stream,state) {
    const c=stream.next()
    events.push([c,state.tokenize===resume,state.note.label])
    if(c===';') state.tokenize=null
    return 'string'
  }
  const custom=CodeMirror.getMode({indentUnit:2},{name:'clike',hooks:{
    '~':(stream,state)=>{state.note={label:'ok'};state.tokenize=resume;return 'meta'}
  }})
  const a=CodeMirror.startState(custom)
  const take=(s,line)=>custom.token(new CodeMirror.StringStream(line),s)
  const styles=[take(a,'~')]
  const b=CodeMirror.copyState(custom,a)
  styles.push(take(a,'x'),take(b,'y'),take(a,';'),take(b,'z'),take(a,'name'))
  out.push(styles,events)
  return JSON.stringify(out)
}
