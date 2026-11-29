ADDON_UPSTREAM.push('addon/mode/multiplex.js','addon/mode/overlay.js','mode/xml/xml.js','mode/javascript/javascript.js',
  'mode/css/css.js','mode/htmlmixed/htmlmixed.js','mode/markdown/markdown.js','mode/gfm/gfm.js')
ADDON_CASES.runmode_gfm=async()=>{
  const src=await(await fetch('/.repos/codemirror5/mode/gfm/index.html')).text()
  const demo=new DOMParser().parseFromString(src,'text/html').querySelector('textarea').value
  const data=['**bold #22** #001a org/proj#7 owner/s@123abcd cname@abcdef0 abcdefa',
    ':smile: ~~x~~ `#5` #6 WWW123.site/a! [name](https://value/a)',
    'a.test/a_(b) z39.50r:abc http:/a http://z http:/// afs:/xyz',
    'A headline','====','','```js','/* open','#33','```','😀 https://example.com/😀']
  const row=('a'.repeat(47)+' ').repeat(128)
  const first='x-www.'+'b'.repeat(row.length-6)
  let words=0, links=0
  CodeMirror.runMode(first+'\n'+row, 'text/x-gfm', (text,style)=>{
    words+=text.length
    if(style==='link') links++
  })
  const mux=CodeMirror.multiplexingMode(CodeMirror.getMode({},'text/x-gfm'),{
    open:'{',close:'}',mode:CodeMirror.getMode({},'text/plain')})
  const state=CodeMirror.startState(mux), callbacks=[]
  for(const text of ['x-www.'.padEnd(49152,'b'),('{}'+'a'.repeat(47)+' www.').padEnd(49152,'b')]){
    const stream=new CodeMirror.StringStream(text)
    let count=0
    while(!stream.eol()) {
      stream.start=stream.pos
      mux.token(stream,state)
      if(++count>text.length*2) throw Error('GFM multiplex did not advance')
    }
    callbacks.push(count)
  }
  return JSON.stringify([[words,links,callbacks],runModeTranscript('text/x-gfm',demo),runModeTranscript('text/x-gfm',data.join('\n')),
    runModeTranscript({name:'gfm',gitHubSpice:false},data.join('\n'))])
}
