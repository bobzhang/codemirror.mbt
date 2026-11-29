ADDON_UPSTREAM.push('mode/stex/stex.js', 'mode/rst/rst.js')
ADDON_CASES.runmode_rst = async place => {
  const response = await fetch('/.repos/codemirror5/mode/rst/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const tick = String.fromCharCode(96)
  const lines = [
    '=====', 'strong **a** and *em* and ' + tick.repeat(2) + '😀' + tick.repeat(2),
    '[name]_ [#abc]_ [4]_ [*]_ |sub|__ name_ ' + tick + 'a b' + tick + '_',
    ':math:' + tick+'x^2'+tick+' :role: '+tick+'text'+tick+':flag:',
    '.. |x| replace:: value', '.. _named: https://example.org/path',
    '.. [#note] Footnote 3.4', '  content', '  >>> def test():', '     return 7',
    '.. code:: python', '   value = "open"', '.. math::', '   x^2 = 1',
    'Example::', '  verbatim', 'normal  -12,345  +12 😀 http://a.bcd/x',
  ]
  const out = [
    runModeTranscript('text/x-rst',doc.querySelector('textarea').value),
    runModeTranscript('rst',lines.join('\r\n')),
    runModeTranscript({name:'rst',backdrop:'python'},'if 5: **x**'),
  ]
  const m = CodeMirror.getMode({indentUnit:2},'rst-base')
  function scan(state,line,pos=0,hidden=0) {
    const s=new CodeMirror.StringStream(line,4)
    s.start=s.pos=pos
    let stalled=0
    s.hideFirstChars(hidden,()=>{while(!s.eol()) {
      const before=s.pos,k=m.token(s,state)
      out.push([s.start,s.pos,k ?? null,CodeMirror.innerMode(m,state).mode.name])
      if(s.pos===before && ++stalled>8) throw Error('RST failed to advance')
      if(s.pos>before) stalled=0
      s.start=s.pos
    }})
  }
  const st=CodeMirror.startState(m)
  scan(st,'xx.. math::',2,2)
  const fork=CodeMirror.copyState(m,st)
  scan(st,'     x^2=1')
  scan(fork,'  \\alpha')
  scan(st,'xx  >>> if x:',2,2)
  scan(st,'   return value')
  scan(st,'😀' + tick + 'abc' + tick + '_',1,1)
  // MoonBit's editor forwards a blank line to its deepest TeX mode. The
  // pinned JavaScript overlay stops this callback at the RST base mode.
  const cm=CodeMirror(place,{mode:'text/x-rst',value:'.. math::\n  $x\n\n  y'})
  const before=cm.getTokenAt({line:1,ch:4},true).type
  const after=cm.getTokenAt({line:3,ch:3},true).type
  const expected=location.pathname.endsWith('baseline.html') ? 'variable-2' : null
  if(before!=='variable-2' || after!==expected) throw Error('RST TeX blank-line transition')
  // The same stream may be truncated by more than one multiplex layer.
  // Replace source text at an unchanged cut and then move the closing token.
  const cfg={indentUnit:2},plain=CodeMirror.getMode(cfg,'text/plain')
  const nested=CodeMirror.multiplexingMode(plain,{open:'[',close:']',
    mode:CodeMirror.multiplexingMode(plain,{open:'<',close:'>',mode:m})})
  const state=CodeMirror.startState(nested)
  const stream=new CodeMirror.StringStream('[<abcdef>]',4)
  function next(st,s){
    s.start=s.pos
    const k=nested.token(s,st)
    out.push([s.start,s.pos,k??null,s.string])
  }
  next(state,stream);next(state,stream);next(state,stream)
  const saved=CodeMirror.copyState(nested,state),forked=new CodeMirror.StringStream('[<abcdef>]',4)
  forked.pos=stream.pos;next(saved,forked)
  stream.string='[<abcde_>]';next(state,stream)
  stream.string='[<abcde_ more>]';next(state,stream)
  return JSON.stringify(out)
}
