ADDON_UPSTREAM.push('addon/mode/simple.js', 'mode/wast/wast.js')
ADDON_CASES.runmode_wast = async () => {
  const get = async path => (await fetch('/.repos/codemirror5/' + path)).text()
  const [demo, harness, suite] = await Promise.all([
    get('mode/wast/index.html'), get('test/mode_test.js'), get('mode/wast/test.js'),
  ])
  const names = []
  const test = (name, run) => { run(); names.push(name) }
  new Function('test', 'Failure', harness)(test, Error)
  new Function('test', suite)(test)
  const mode = CodeMirror.getMode({indentUnit: 3}, 'text/webassembly')
  const state = CodeMirror.startState(mode)
  const step = (st,text,pos=0) => {
    const stream = new CodeMirror.StringStream(text,4)
    stream.start = stream.pos = pos
    const style = mode.token(stream,st)
    const indent = mode.indent(st,')')
    return [stream.pos, style, indent === CodeMirror.Pass ? 'pass' : indent]
  }
  const open = step(state, '\t(', 1)
  const copy = CodeMirror.copyState(mode,state)
  const closed = step(copy,')')
  const copiedDepths = [mode.indent(state,''), mode.indent(copy,'')]
  if (copiedDepths[0] !== 7 || copiedDepths[1] !== 0) throw Error('WAST indentation stack copy')
  const doc = new DOMParser().parseFromString(demo,'text/html')
  return JSON.stringify([
    names, open, closed, copiedDepths, step(state,'(;'), step(state,'x;)'), step(copy,'xxfunc',2),
    runModeTranscript('text/webassembly',doc.querySelector('textarea').value),
    runModeTranscript('wast','(module\n (func $test f32.const 0x8p/2 (; 👾\n ;) ))\nfuncé v128😀load v128Xload ;;tail'),
  ])
}
