ADDON_UPSTREAM.push('mode/xml/xml.js','mode/javascript/javascript.js','mode/css/css.js',
  'mode/htmlmixed/htmlmixed.js','mode/markdown/markdown.js','mode/cmake/cmake.js')
ADDON_CASES.runmode_markdown=async()=>{
  const source=await (await fetch('/.repos/codemirror5/mode/markdown/index.html')).text()
  const demo=new DOMParser().parseFromString(source,'text/html').querySelector('textarea').value
  const options={name:'markdown',highlightFormatting:true,strikethrough:true,taskLists:true,emoji:true}
  const data=['A title','=======','','Second','--','','> - [x] **bold** *em* :joy: ~~s~~',
    '1) [label](x(y)z "tip") and ![alt](img) <https://a.b> <a@b.c>',
    '😀*😀* \\😀  ','<div><script>let z="😀"</script>','**in HTML**</div> **outside**',
    '```cmake','set(VAR "start','continued")','```','*end*','~~~unknown','*code*','~~~~',
    '<😀@x>','[r]: u','A \t B','[ref]: http://example',' (title)','[link][ref]',
    '[x]('+'a'.repeat(80)+'\\) and [y](z)', '[x]['+'a'.repeat(80)+'\\] [b]',
    '[x]('+'ab'.repeat(40)+'(x(y)) tail)', 'middle'+' '.repeat(72)+'x'+' '.repeat(80)]
  const mode = CodeMirror.getMode({}, {name:'markdown', fencedCodeBlockDefaultMode:'javascript'})
  function changeFence(before,after) {
    const state=CodeMirror.startState(mode), open=new CodeMirror.StringStream('~~~javascript')
    while(!open.eol()) { open.start=open.pos; mode.token(open,state) }
    const stream=new CodeMirror.StringStream(before)
    mode.token(stream,state)
    const copy=CodeMirror.copyState(mode,state)
    stream.start=stream.pos
    stream.string=after
    return [state,copy].map(current=>{
      stream.pos=stream.start
      const style=mode.token(stream,current), end=stream.pos
      return [style,end,mode.token(new CodeMirror.StringStream('*next*'),current)]
    })
  }
  const changed=[changeFence('  ~~~','  ~~~ + x'),changeFence('  ~~~ + x','  ~~~'),
    changeFence('  ~~','  ~~~')]
  function clippedLine(whole,clip,next) {
    const physical=new CodeMirror.StringStream(whole)
    const state=CodeMirror.startState(mode), out=[]
    physical.string=clip(whole)
    while(!physical.eol()) {
      physical.start=physical.pos
      out.push([mode.token(physical,state),physical.pos])
    }
    physical.string=whole
    out.push(mode.token(new CodeMirror.StringStream(next),state))
    return out
  }
  const clipped=[clippedLine('~~~javascript 😀',s=>s.slice(0,-1),'const x = 1'),
    clippedLine('<a@😀>',s=>s.slice(0,3)+s.slice(4),'next'),
    clippedLine('<tag x="😀" markdown=1>',s=>s.slice(0,8)+s.slice(9),'*next*'),
    clippedLine('<tag x="😀" markdown=1>',s=>s.slice(0,9)+s.slice(10),'*next*')]
  const nested=CodeMirror.multiplexingMode(mode,{open:'{{',close:'}}',
    mode:CodeMirror.getMode({},'text/plain')})
  const link='[x]('+'a'.repeat(40)+'(b(c))) [x]['+'a'.repeat(40)+'[b[c]]] {{x}} '
  const fragments=new CodeMirror.StringStream(link.repeat(5)), nestedState=CodeMirror.startState(nested)
  const links=[]
  while(!fragments.eol()) {
    fragments.start=fragments.pos
    links.push([nested.token(fragments,nestedState),fragments.pos])
  }
  const deep=['-'+' '.repeat(127)+'item',' '.repeat(128)+'~~~javascript',
    ' '.repeat(64)+'1;'.repeat(32),' '.repeat(128)+'~~~','*after*'].join('\n')
  const listState=CodeMirror.startState(nested), listCallbacks=[]
  for(const line of ['-'+' '.repeat(127)+'item',' '.repeat(128)+'~~~javascript',
    ' '.repeat(64)+'1;{{x}}'.repeat(12),' '.repeat(128)+'~~~','*after*']) {
    const stream=new CodeMirror.StringStream(line), calls=[]
    while(!stream.eol()) {
      stream.start=stream.pos
      calls.push([nested.token(stream,listState),stream.pos])
    }
    listCallbacks.push(calls)
  }
  CodeMirror.defineMode('markdown-one-unit-child',()=>({
    token(stream) { stream.next(); return 'comment' }
  }))
  const narrow=CodeMirror.getMode({},'markdown')
  const hiddenCalls=[false,true].map(moving=>{
    const state=CodeMirror.startState(narrow), opening=new CodeMirror.StringStream('~~~markdown-one-unit-child')
    while(!opening.eol()){opening.start=opening.pos; narrow.token(opening,state)}
    const hidden=new CodeMirror.StringStream(' '.repeat(256)+'x'), calls=[]
    while(!hidden.eol()) {
      hidden.start=hidden.pos
      const origin=moving?hidden.pos:256
      calls.push([hidden.hideFirstChars(origin,()=>narrow.token(hidden,state)),hidden.pos])
    }
    return calls
  })
  const unicodeFences=[]
  for(const ws of ['\u00a0','\u2003','\x0b','\u2028']) {
    for(const opening of ['~~~','~~~javascript']) {
      unicodeFences.push(runModeTranscript('markdown',[ws+opening,'body',ws+'~~~','*after*'].join('\n')))
    }
  }
  const work=[]
  function boundedReads(size,budget,run,countSearch=false) {
    const original=String.prototype.charCodeAt
    const indexOf=String.prototype.indexOf
    let reads=0
    try {
      if(countSearch) String.prototype.indexOf=function(needle,from=0) {
        const hit=indexOf.call(this,needle,from)
        if(this.length===size) reads+=(hit<0?size:hit+needle.length)-from
        return hit
      }
      String.prototype.charCodeAt=function(i) {
        if(this.length===size) reads++
        return original.call(this,i)
      }
      work.push(run())
    } finally {String.prototype.charCodeAt=original; String.prototype.indexOf=indexOf}
    if(reads>budget) throw Error('Markdown used '+reads+' source-unit reads')
  }
  for(const marker of ['# ','> ','- ','1) ','![alt](x) ','<https://a.b> ','[r]: u ','<a x="v"> ']) {
    const line=marker+'😀'.repeat(16384), stream=new CodeMirror.StringStream(line)
    boundedReads(line.length,256,()=>[narrow.token(stream,CodeMirror.startState(narrow)),stream.pos])
  }
  const heading='# *em* '+'😀'.repeat(16384), headingStream=new CodeMirror.StringStream(heading)
  const headingState=CodeMirror.startState(narrow)
  narrow.token(headingStream,headingState)
  headingStream.start=headingStream.pos
  boundedReads(heading.length,256,()=>[narrow.token(headingStream,headingState),headingStream.pos])
  function budgetAt(line,at,opening,countSearch=false) {
    const stream=new CodeMirror.StringStream(line), state=CodeMirror.startState(narrow)
    if(opening) {
      const first=new CodeMirror.StringStream(opening)
      while(!first.eol()){first.start=first.pos;narrow.token(first,state)}
    }
    while(stream.pos<at){stream.start=stream.pos;narrow.token(stream,state)}
    stream.start=stream.pos
    boundedReads(line.length,512,()=>[narrow.token(stream,state),stream.pos],countSearch)
  }
  for(const [open,close] of [['(',')'],['[',']']]){
    budgetAt('[x]'+open+'a'.repeat(32)+open+open+'x'+close.repeat(3)+' '+'😀'.repeat(16384),4)
  }
  budgetAt('a  b'+' '.repeat(32768),1)
  budgetAt('*x'+'*'.repeat(32768),0)
  for(const sep of ['\r','\n','\u2028','\u2029']) budgetAt('[r]:'+sep+'😀'.repeat(32768),0,null,true)
  budgetAt('~~~\n'+'😀'.repeat(32768),0)
  budgetAt('~x'+'~'.repeat(32768),0,'~~~javascript')
  for(const opening of ['~~~','~~~javascript']) budgetAt(' x'+' '.repeat(32768),0,opening)
  const labels='['.repeat(2048), stream=new CodeMirror.StringStream(labels), nestedLabelState=CodeMirror.startState(narrow)
  boundedReads(labels.length,labels.length*128,()=>{
    let n=0, last
    while(!stream.eol()){stream.start=stream.pos;last=narrow.token(stream,nestedLabelState);n++}
    return [n,last,stream.pos]
  })
  for(const part of ['\r','\n','\u2028','\u2029','😀']) {
    const line=new CodeMirror.StringStream('[[part'+part+'tail]'), state=CodeMirror.startState(narrow), tokens=[]
    while(!line.eol()){line.start=line.pos;tokens.push([narrow.token(line,state),line.pos])}
    work.push(tokens)
  }
  const host=document.body.appendChild(document.createElement('div'))
  const editor=CodeMirror(host,{mode:options,value:data.join('\n')})
  try {
    const parsed=data.map((_,i)=>editor.getLineTokens(i,true).map(t=>[t.start,t.end,t.type]))
    return JSON.stringify([changed,clipped,links,listCallbacks,hiddenCalls,unicodeFences,work,runModeTranscript(options,deep),parsed,runModeTranscript(options,data.join('\n')),runModeTranscript('text/x-markdown',demo)])
  } finally {host.remove()}
}
