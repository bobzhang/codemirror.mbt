ADDON_UPSTREAM.push('mode/vhdl/vhdl.js')
ADDON_CASES.runmode_vhdl = async () => {
  const src = await (await fetch('/.repos/codemirror5/mode/vhdl/index.html')).text()
  const demo = new DOMParser().parseFromString(src, 'text/html').querySelector('textarea').value
  const mode = CodeMirror.getMode({indentUnit:3}, {name:'vhdl', multiLineStrings:true})
  const st = CodeMirror.startState(mode, 2)
  function line(state, text, from=0, pos=0) {
    const stream = new CodeMirror.StringStream(text,4), rows=[]
    stream.start=from
    stream.pos=pos
    while(!stream.eol()) {
      const style=mode.token(stream,state)
      rows.push([stream.pos,style,mode.indent(state,'word'),mode.indent(state,')')])
      if(stream.pos <= stream.start) throw Error('VHDL stalled')
      stream.start=stream.pos
    }
    return rows
  }
  const rows=['\t(foo','  when is',')','if IF If iF','x := "😀','open"; if \'1\'','ArChItEcTuRe $x 32.1 =+:( --😀'].map(t=>line(st,t))
  rows.push(line(st,'pacKage',0,4),line(st,'😀if'),line(st,'('))
  const copy=CodeMirror.copyState(mode,st)
  rows.push(line(copy,' inner'),line(st,')'))
  return JSON.stringify([rows,runModeTranscript('text/x-vhdl',demo),runModeTranscript('vhdl','Entity demo Is\n\t(clk);\nend ENTITY;')])
}
