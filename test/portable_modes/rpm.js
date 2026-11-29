ADDON_UPSTREAM.push('mode/rpm/rpm.js')
ADDON_CASES.runmode_rpm = async () => {
  const response = await fetch('/.repos/codemirror5/mode/rpm/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({}, 'text/x-rpm-spec')
  const state = CodeMirror.startState(mode)
  const step = (mode, state, text, pos = 0, sol = 0) => {
    const stream = new CodeMirror.StringStream(text)
    stream.start = stream.pos = pos
    stream.lineStart = sol
    const style = mode.token(stream, state)
    return [stream.pos, style]
  }
  const opened = step(mode, state, '%ifarch')
  const copy = CodeMirror.copyState(mode, state)
  const changes = CodeMirror.getMode({}, 'text/x-rpm-changes')
  const run = 'x'.repeat(2048)
  const edited = run + '@d' + ' '.repeat(2046)
  const afterEdit = [
    step(changes, true, 'abcdefghijkl '),
    step(changes, true, 'abc@defghijk ', 1),
    step(changes, true, 'abcdefghijkl '),
    step(changes, true, 'abcdefghijkl@d', 2),
    step(changes, true, run + run),
    step(changes, true, edited),
    step(changes, true, edited, 2050),
  ]
  const mux = CodeMirror.multiplexingMode(CodeMirror.getMode({}, 'text/plain'),
    {open: '<', close: />$/, mode: changes})
  const embedded = CodeMirror.startState(mux)
  const stream = new CodeMirror.StringStream('<' + 'ab '.repeat(1024) + 'a@d>')
  let units = 0, addresses = 0
  while (!stream.eol()) {
    stream.start = stream.pos
    const style = mux.token(stream, embedded)
    if (stream.pos <= stream.start) throw new Error('No progress in multiplexed rpm-changes')
    if (style === 'string') addresses++
    units += stream.pos - stream.start
  }
  const threshold = [16,17].map(n => {
    const text = ('x'.repeat(n) + ' ').repeat(1024)
    const stream = new CodeMirror.StringStream(text)
    let count = 0
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = changes.token(stream,true)
      if (style != null || stream.pos !== stream.start + 1) throw new Error('Incorrect changelog word style')
      count += stream.pos - stream.start
    }
    return count
  })
  const anchored = CodeMirror.multiplexingMode(CodeMirror.getMode({}, 'text/plain'),
    {open: '<', close: /^END/, mode: changes})
  const nested = CodeMirror.startState(anchored), embeddedLine = new CodeMirror.StringStream('<xEND a@b')
  const boundaries=[]
  while(!embeddedLine.eol()){
    embeddedLine.start=embeddedLine.pos
    boundaries.push([anchored.token(embeddedLine,nested),embeddedLine.pos])
  }
  const hidden=[]
  for (let pos=0;pos<4;) {
    const [end,style]=step(changes,true,'0---',pos,1)
    hidden.push([end,style]);pos=end
  }
  return JSON.stringify([hidden,boundaries,afterEdit, [units, addresses], threshold,
    [opened, step(mode, copy, 'alphaev6'), step(mode, copy, '=='),
     step(mode, state, '=='), step(mode, state, 'xxName:', 2, 2),
     step(mode, state, '😀%prep', 1, 1), step(changes, true, '😀a@b', 1, 1)],
    runModeTranscript('text/x-rpm-spec', doc.querySelector('#code2').value),
    runModeTranscript('text/x-rpm-changes', doc.querySelector('#code').value),
    runModeTranscript('rpm-spec', [
      '%ifnarch 2', '>= 12 x86_64', '<= 12', '%attr(0775,', '42) ${name} $other',
      '%{?with-x:! yes} %elseX %endif#😀', '%pretransX %triggerpostunX', '😀#comment',
    ].join('\r\n')),
    runModeTranscript('rpm-changes', [
      '---', 'Fri May  7 12:34 UTC 2021 - a+b@c.de', '😀a@b x@',
    ].join('\r\n')),
  ])
}
