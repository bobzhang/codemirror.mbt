ADDON_UPSTREAM.push('mode/xml/xml.js')
ADDON_CASES.runmode_xml = async () => {
  const response = await fetch('/.repos/codemirror5/mode/xml/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const sample = doc.querySelector('#code').value
  const mode = CodeMirror.getMode({indentUnit: 3}, {name: 'xml', htmlMode: true, alignCDATA: true})
  const state = CodeMirror.startState(mode, 2)
  const line = (state, text) => {
    const stream = new CodeMirror.StringStream(text, 4)
    const out = []
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream,state)
      if (stream.pos <= stream.start) throw new Error('No progress in XML test')
      out.push([stream.pos,style,mode.xmlCurrentTag(state)])
    }
    return [out,mode.xmlCurrentContext(state), ['x', '</ul>', '<li>', '<![CDATA['].map(s => {
      const result = mode.indent(state,s,'\t  '+s)
      return result === CodeMirror.Pass ? 'pass' : result
    })]
  }
  const begin = line(state, '\t<ul><li kind=')
  const copy = CodeMirror.copyState(mode,state)
  mode.skipAttribute(copy)
  const slashes = new CodeMirror.StringStream('<img src=data:,' + '/'.repeat(5000) + '>')
  const slashState = CodeMirror.startState(mode)
  let count = 0, final
  while (!slashes.eol()) {
    slashes.start = slashes.pos
    final = mode.token(slashes, slashState)
    if (slashes.start >= slashes.pos) throw Error('No progress in a trailing XML slash run')
    count++
  }
  return JSON.stringify([
    [count, slashes.pos, final],
    begin, line(copy, 'newattr=1>'), line(state, '"😀">'), line(copy, '<li>changed'),
    line(state, '</li></ul>'), line(copy, '<pre>'), line(copy, '</pre>'),
    runModeTranscript('text/xml',sample),
    runModeTranscript({name:'xml',htmlMode:true},sample),
    runModeTranscript('application/xml', [
      '<!DoCtYpE root [<!ELEMENT root (nested)>]>',
      '<?xml foo?>', '<root α="one', '  two" x="😀">', '<![CDATA[𐐀', ' ]]>',
      '&amp; &#42; &#xAb; &broken', '<!--nested', ' -->', '<𐐀/>', '</wrong>',
    ].join('\r\n')),
  ])
}
