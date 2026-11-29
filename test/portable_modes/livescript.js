ADDON_UPSTREAM.push('mode/livescript/livescript.js')
ADDON_CASES.runmode_livescript = async () => {
  const response=await fetch('/.repos/codemirror5/mode/livescript/index.html')
  const doc=new DOMParser().parseFromString(await response.text(),'text/html')
  const src=[
    'import all Lib', 'for own value of data', 'typeof!x if : key RegExp on-x yes no',
    'foo.  if @x :: y # comment', '2r1 36rABC 0xFA 1e+3_x .2',
    's = """doc','body""" .property', "/[a/b]\\//gi // here", '  # comment','end //g?',
    '<[ hello world ]> +++ unknown', "'unclosed", "  end' then",
  ]
  const out=[runModeTranscript('text/x-livescript',doc.querySelector('textarea').value),
    runModeTranscript('livescript',src.join('\r\n'))]
  const m=CodeMirror.getMode({indentUnit:3},'text/x-livescript')
  function scan(st,line,pos=0,hidden=0){
    const s=new CodeMirror.StringStream(line,4);s.start=s.pos=pos
    s.hideFirstChars(hidden,()=>{while(!s.eol()){
      const before=s.pos, k=m.token(s,st)
      out.push([s.start,s.pos,k,m.indent(st,'next')])
      if(s.pos<=before)throw Error('LiveScript failed to advance')
      s.start=s.pos
    }})
  }
  const st=CodeMirror.startState(m)
  scan(st,'xx\t"quoted',2,2)
  const fork=CodeMirror.copyState(m,st)
  scan(st,'xxend"->',2,2);scan(fork,'other\\" still')
  scan(fork,'close" if');scan(st,'xx\tthen',3,2)
  scan(st,'😀value',1,1)
  for (const line of ['/a' + '[a]'.repeat(1024) + '/g', '/[\\\u2028 '.repeat(1024), "'" + '\\\u2028'.repeat(1024)]) {
    let count = 0, end = 0
    CodeMirror.runMode(line, 'livescript', text => { count++; end += text.length })
    out.push([count, end])
  }
  return JSON.stringify(out)
}
