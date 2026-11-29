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
  const state = CodeMirror.startState(mode)
  const open = new CodeMirror.StringStream('~~~javascript')
  while (!open.eol()) { open.start=open.pos; mode.token(open,state) }
  const changing = new CodeMirror.StringStream('  ~~~')
  mode.token(changing,state)
  const copied = CodeMirror.copyState(mode,state)
  changing.string='  ~~~ + x'
  changing.start=changing.pos
  const changed=[mode.token(changing,state),changing.pos]
  changing.pos=changing.start
  changed.push(mode.token(changing,copied),changing.pos)
  const host=document.body.appendChild(document.createElement('div'))
  const editor=CodeMirror(host,{mode:options,value:data.join('\n')})
  try {
    const parsed=data.map((_,i)=>editor.getLineTokens(i,true).map(t=>[t.start,t.end,t.type]))
    return JSON.stringify([changed,parsed,runModeTranscript(options,data.join('\n')),runModeTranscript('text/x-markdown',demo)])
  } finally {host.remove()}
}
