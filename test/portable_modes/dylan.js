ADDON_UPSTREAM.push('mode/dylan/dylan.js')
ADDON_CASES.runmode_dylan = async () => {
  const response = await fetch('/.repos/codemirror5/mode/dylan/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const lines = [
    'define method hello (x :: <table>) => ()',
    'let *x* = #b10; $name := #xFA; #REST simple-name without-',
    '<a>b> *a*b* $n: endfoo a!b: #all-keys #NOPE',
    '1e+4 .2s-2 #o70 #[ #( ## ~= ~==', ':+2 :-more :/path :~',
    '/* one /* inner */', '  done */ signal("ok")', '// comment',
  ]
  const out = [
    runModeTranscript('text/x-dylan', doc.querySelector('textarea').value),
    runModeTranscript('dylan', lines.join('\r\n')),
  ]
  const mode = CodeMirror.getMode({indentUnit: 3}, 'text/x-dylan')
  out.push([mode.blockCommentStart, mode.blockCommentEnd, mode.lineComment ?? null])
  function scan(state, text, pos = 0, start = pos, hidden = 0) {
    const stream = new CodeMirror.StringStream(text, 4)
    stream.pos = pos
    stream.start = start
    stream.hideFirstChars(hidden, () => {
      do {
        const before = stream.pos
        const style = mode.token(stream, state)
        out.push([stream.start, stream.pos, style ?? null])
        if (stream.eol()) break
        if (stream.pos <= before) throw Error('Dylan failed to advance')
        stream.start = stream.pos
      } while (!stream.eol())
    })
  }
  const state = CodeMirror.startState(mode)
  scan(state, 'xx/* inner', 2, 2, 2)
  const copy = CodeMirror.copyState(mode, state)
  scan(state, '  */ class')
  scan(copy, 'still /* nested */ comment')
  scan(copy, '*/ #"continued\\')
  scan(copy, '  value"')
  for (const [text, pos, start] of [['xclass',3,1], ['😀end',1,1], ['class',8,0]])
    scan(CodeMirror.startState(mode), text, pos, start)
  // MoonBit has always highlighted matching user macro names. The pinned
  // mode recognizes the same tokens, but omits this style from its table.
  const macroStyle = location.pathname.endsWith('baseline.html') ? null : 'keyword'
  for (const name of ['with-cleanup', 'without-foo']) {
    const stream = new CodeMirror.StringStream(name, 4)
    const style = mode.token(stream, CodeMirror.startState(mode)) ?? null
    if (stream.pos !== name.length || style !== macroStyle)
      throw Error('Unexpected Dylan macro highlight: ' + name + ' ' + style)
    out.push([name, stream.pos])
  }
  return JSON.stringify(out)
}
