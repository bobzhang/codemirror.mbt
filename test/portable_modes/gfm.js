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
  const size=49152, callbacks=[]
  function readLine(mode,state,stream) {
    let count=0
    while(!stream.eol()) {
      stream.start=stream.pos
      mode.token(stream,state)
      if(++count>stream.string.length*2) throw Error('GFM did not advance')
    }
    return count
  }
  // A stale hostname miss previously searched over a million units for a slash
  // in these short runs. The output and the number of callbacks were unchanged.
  function boundedSearch(read) {
    const original=String.prototype.indexOf
    let visited=0
    try {
      String.prototype.indexOf=function(needle,from=0) {
        const index=original.call(this,needle,from)
        if(needle==='/') visited+=(index<0?this.length:index+1)-from
        return index
      }
      const count=read()
      if(visited>4096) throw Error('GFM slash search visited '+visited+' code units')
      return count
    } finally {String.prototype.indexOf=original}
  }
  const changed=('{}'+'a'.repeat(47)+' www.').padEnd(size,'b')
  for(const warm of [false,true]) {
    const state=CodeMirror.startState(mux)
    if(warm) readLine(mux,state,new CodeMirror.StringStream('x-www.'.padEnd(size,'b')))
    callbacks.push(boundedSearch(()=>readLine(mux,state,new CodeMirror.StringStream(changed))))
  }
  const gfm=CodeMirror.getMode({},'text/x-gfm'), replaced=('a'.repeat(48)+' www.').padEnd(size,'b')
  for(const first of [replaced,'a'.repeat(size)]) {
    const state=CodeMirror.startState(gfm), stream=new CodeMirror.StringStream(first)
    gfm.token(stream,state)
    stream.string=replaced
    callbacks.push(boundedSearch(()=>readLine(gfm,state,stream)))
  }
  // A slash without a valid hostname is also revisited one raw callback at
  // a time. Count actual code-unit reads to catch repeated hostname scans.
  const slash='a'.repeat(2048)+'/', raw=String.prototype.charCodeAt
  let reads=0
  try {
    String.prototype.charCodeAt=function(offset) { reads++; return raw.call(this,offset) }
    callbacks.push(readLine(gfm,CodeMirror.startState(gfm),new CodeMirror.StringStream(slash)))
  } finally {String.prototype.charCodeAt=raw}
  if(reads>slash.length*180) throw Error('GFM hostname scan read '+reads+' code units')
  const hostname='a'.repeat(512)+'.co/', rejected=hostname+'!'.repeat(2048)
  for(const changed of [false,true]) {
    const state=CodeMirror.startState(gfm), stream=new CodeMirror.StringStream(rejected)
    let bodyReads=0
    try {
      String.prototype.charCodeAt=function(offset) {
        if(this.length===rejected.length && offset>=hostname.length) bodyReads++
        return raw.call(this,offset)
      }
      gfm.token(stream,state)
      if(changed) stream.string=rejected.slice(0,-1)+'a'
      callbacks.push(readLine(gfm,state,stream))
    } finally {String.prototype.charCodeAt=raw}
    if(bodyReads>rejected.length*160) throw Error('GFM URL body scanned '+bodyReads+' units')
  }
  return JSON.stringify([[words,links,callbacks],runModeTranscript('text/x-gfm',demo),runModeTranscript('text/x-gfm',data.join('\n')),
    runModeTranscript({name:'gfm',gitHubSpice:false},data.join('\n'))])
}
