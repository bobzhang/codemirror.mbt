ADDON_UPSTREAM.push('mode/sass/sass.js')
ADDON_CASES.runmode_sass = async () => {
  const response = await fetch('/.repos/codemirror5/mode/sass/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const source = [
    '.panel, #main', '\tcolor: red', '\tfont:', '\t  size: 14px',
    'background: url( mixed/path.png)', 'outline: #abc !important',
    '=theme($name)', '  @if true', '    @extend .switch',
    '    width: -2.5em', '@else if false', '+theme(blue)',
    'p::before', '  content: "x#{$theme}😀"', '  // first', '\tmore', 'stop',
    '/* start', '  body */ x: auto', '@function', '  @return null',
  ]
  const out = [
    runModeTranscript('text/x-sass', doc.querySelector('textarea').value),
    runModeTranscript('sass', source.join('\r\n')),
  ]
  const m = CodeMirror.getMode({indentUnit:3}, 'text/x-sass')
  out.push([m.fold, m.lineComment, m.blockCommentStart, m.blockCommentEnd])
  function scan(st,line,pos=0,start=pos,hidden=0) {
    const stream = new CodeMirror.StringStream(line,4)
    stream.pos=pos; stream.start=start
    let stalled=0
    stream.hideFirstChars(hidden,()=>{while (!stream.eol()) {
      const before=stream.pos, style=m.token(stream,st)
      out.push([stream.start,stream.pos,style ?? null,m.indent(st,'')])
      if (stream.pos===before && ++stalled>3) throw Error('Sass failed to advance')
      if (stream.pos>before) stalled=0
      stream.start=stream.pos
    }})
  }
  const st=CodeMirror.startState(m)
  scan(st,'xx\t.comment',2,2,2)
  scan(st,'xx\t// note',2,2,2)
  const fork=CodeMirror.copyState(m,st)
  scan(st,'xx\t\tbody',2,2,2)
  scan(fork,'xx\tcolor: red',2,2,2)
  scan(st,'xxwidth: url( path.png)',2,2,2)
  scan(st,'content: "open')
  const literal=CodeMirror.copyState(m,st)
  scan(st,'a#{$x}z" tail')
  scan(literal,'😀" tail',1,1)
  scan(st,'xxcolor: RED',3,2)
  return JSON.stringify(out)
}
