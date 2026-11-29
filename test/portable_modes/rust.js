ADDON_UPSTREAM.push('addon/mode/simple.js','mode/rust/rust.js')
ADDON_CASES.runmode_rust=async()=>{
  const source=await(await fetch('/.repos/codemirror5/mode/rust/index.html')).text()
  const demo=new DOMParser().parseFromString(source,'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({indentUnit:3},'text/x-rustsrc'),st=CodeMirror.startState(mode)
  const lines=['fn f(x: Option<i32>) {','\tlet  mut y = b\'x\';',' let mut; let x=0xffu16+2.5e-3f32;',
    '#![cfg(foo)] #[doc]','/* open','😀*/ br###"a','b"# Some(x) + macro!()','}',"let astral = '😀';"]
  const rows=[]
  for(const text of lines){
    const stream=new CodeMirror.StringStream(text,4),out=[]
    while(!stream.eol()){
      stream.start=stream.pos;const style=mode.token(stream,st)
      if(stream.pos<=stream.start)throw Error('Rust stalled')
      const d=mode.indent(st,'}}','}}')
      out.push([stream.pos,style,st.state,(st.indent||[]).slice(),d===CodeMirror.Pass?'pass':d])
    }
    rows.push(out)
  }
  return JSON.stringify([rows,runModeTranscript('text/rust',demo)])
}
