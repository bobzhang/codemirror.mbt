ADDON_UPSTREAM.push('mode/elm/elm.js')
ADDON_CASES.runmode_elm = async () => {
  const response = await fetch('/.repos/codemirror5/mode/elm/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const source = [
    'module Main exposing (main)', 'type alias A = Int',
    'add n = 012e- + 0x +++ _ -- done', '\tindent',
    '{- outer {- inside -}', 'still -} if x then y',
    'x = """a ""', '😀"""', 'shader = [glsl| vec4(', ') |] a',
    '"a" + \\" later " done', "'unterminated",
  ]
  const out = [
    runModeTranscript('text/x-elm', doc.querySelector('textarea').value),
    runModeTranscript('elm', source.join('\r\n')),
  ]
  const m = CodeMirror.getMode({}, 'text/x-elm')
  out.push(m.lineComment)
  function scan(state,text,pos=0,start=pos,hidden=0) {
    const s = new CodeMirror.StringStream(text,4)
    s.pos = pos; s.start = start
    s.hideFirstChars(hidden, () => {
      while (!s.eol()) {
        const before = s.pos, style = m.token(s,state)
        out.push([s.start,s.pos,style ?? null])
        if (s.pos <= before) throw Error('Elm failed to advance')
        s.start = s.pos
      }
    })
  }
  const st = CodeMirror.startState(m)
  scan(st,'xx{-',2,2,2)
  const fork = CodeMirror.copyState(m,st)
  scan(st,'{- deeper')
  scan(fork,'-} still -} if')
  scan(st,'-} tail -} as')
  scan(st,'xxexposing',2,2,2)
  scan(st,'xcase',3,1)
  for (const [open,close] of [['[glsl|','😀|] 1'],['"""','😀""" 0']]) {
    scan(st,open)
    scan(st,close,1,1)
  }
  return JSON.stringify(out)
}
