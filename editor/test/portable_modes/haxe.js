ADDON_UPSTREAM.push('mode/haxe/haxe.js')
ADDON_CASES.runmode_haxe = async () => {
  const doc=new DOMParser().parseFromString(await(await fetch('/.repos/codemirror5/mode/haxe/index.html')).text(),'text/html')
  const source=['package demo;', 'import foo.Bar;', 'class Main {',
    '  public static function f(a:Int):Int {','\tvar local = a + 1;',
    '    switch (local) { case 2: trace(local); default: return a; }',
    '    return ~/a\\/b/gim.test("a/b") ? 1.23..2 : 0xff;', '  }','}',
    '@:build(call()) #if js', '/* open','comment */ var val = "ソ😀";',
    'var e = 2e+3 + 4e+ + -3.14;']
  const flags=["-D test", "--each", "'open", "#comment", "end' 🪐", "-cpp out"]
  const out=[runModeTranscript("text/x-haxe",doc.querySelector('#code-haxe').value),
    runModeTranscript("text/x-hxml",doc.querySelector('#code-hxml').value),
    runModeTranscript("haxe",source.join('\r\n')),runModeTranscript("hxml",flags.join('\n'))]
  for(const spec of ['haxe','hxml',{name:'haxe',localVars:{name:'outer'},globalVars:{name:'Main'}}]){
    const m=CodeMirror.getMode({indentUnit:3},spec)
    out.push([m.lineComment,m.blockCommentStart,m.blockCommentEnd,m.electricChars])
    let state=CodeMirror.startState(m,5)
    function scan(text,pos=0,start=pos,hide=0) {
      const s=new CodeMirror.StringStream(text,4);s.pos=pos;s.start=start
      s.hideFirstChars(hide,()=>{while(!s.eol()){
        let before=s.pos,k=m.token(s,state)
        out.push([s.start,s.pos,k??null,...(m.indent?['','}','{','case x','default_'].map(t=>m.indent(state,t)):[])])
        if(s.pos<=before)throw Error('Haxe did not advance')
        s.start=s.pos
      }})
    }
    for(const line of spec==='hxml'?flags:source)scan(line)
    scan('xx\tcall(outer,',2,2,2)
    const copy=CodeMirror.copyState(m,state)
    scan('  other);');state=copy;scan('  😀);')
    scan('xFoo',2,1,1);scan('😀outer',1,1)
  }
  return JSON.stringify(out)
}
