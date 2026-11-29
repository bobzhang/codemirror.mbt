ADDON_UPSTREAM.push('mode/ruby/ruby.js')
ADDON_CASES.runmode_ruby = async () => {
  const response = await fetch('/.repos/codemirror5/mode/ruby/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({indentUnit: 3}, 'text/x-ruby')
  const state = CodeMirror.startState(mode)
  const step = (st,text,pos=0,start=pos) => {
    const stream = new CodeMirror.StringStream(text,4)
    stream.pos=pos
    stream.start=start
    const style=mode.token(stream,st)
    const indent=mode.indent(st,'end')
    return [stream.pos,style,indent===CodeMirror.Pass?'pass':indent]
  }
  const open=step(state,'"before #@name')
  const copy=CodeMirror.copyState(mode,state)
  return JSON.stringify([
    [open,step(copy,'@name'),step(state,'@name'),step(copy,'end"'),step(state,'other"'),
      step(copy,'😀If',2,1),step(copy,'xclass',2,1)],
    runModeTranscript('text/x-ruby',doc.querySelector('#code').value),
    runModeTranscript('ruby',[
      'if cr =~ /(?: \\( #{RE_NOT}\\( | #{RE_NOT_PAR_OR}* #{RE_OPA_OR} )/x',
      'foo/=42', 'bar /= foo', 'y = <<-FOO', '   value', '  FOO',
      '?😀if %Q{😀#{X}y} $😀if', '0x03 0198 1_2.3e-1 :@name= @@foo@rest ->',
      '=begin', '  =end', '=end', 'def X.test', ' do |a,b|', '  a +', '  b', 'end',
    ].join('\r\n')),
  ])
}
