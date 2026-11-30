ADDON_UPSTREAM.push("mode/mscgen/mscgen.js")
ADDON_CASES.runmode_mscgen = async () => {
  const response = await fetch("/.repos/codemirror5/mode/mscgen/index.html")
  const html = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = []
  const source = [
    "msc XU { AutoMore ONce xnote note_ watermark WordWrapEntities true!",
    "<<=>> <-> <=> <<>> ::= = =>> X- -X . ||| --- ...",
    "[ arctextbgcolour TITLE idurl id url activate activation ]", "# 😀", "// λ",
    '"escaped\\"string" A;', '"open', '{/* open both', '*/still string"', "/* interrupted * text */", "*/",
  ].join("\r\n")
  for (const dialect of ["mscgen", "xu", "msgenny"]) {
    const mime = "text/x-" + dialect
    out.push(runModeTranscript(mime, html.querySelector("#" + dialect + "-code").value))
    out.push(runModeTranscript(mime, source))
    const mode = CodeMirror.getMode({}, mime)
    const state = CodeMirror.startState(mode)
    out.push([mode.name, mode.lineComment, mode.blockCommentStart, mode.blockCommentEnd])
    function scan(line, st, pos=0, start=pos, hidden=0, once=false) {
      const s = new CodeMirror.StringStream(line, 4)
      s.pos=pos; s.start=start
      s.hideFirstChars(hidden, () => { do {
        const before=s.pos
        out.push([s.start, mode.token(s,st), s.pos])
        if (once || s.eol()) break
        if (s.pos <= before) throw Error("mscgen cursor did not advance")
        s.start = s.pos
      } while (!s.eol()) })
    }
    scan('xx"open', state, 2, 0, 2)
    const copy = CodeMirror.copyState(mode, state)
    scan(' close" note', state)
    scan('/* block', copy)
    scan('*/still open"', copy)
    scan('[', state)
    const other = CodeMirror.startState(mode)
    scan('label]', other)
    scan('label', state)
    scan('😀note',state,1,0,1,true)
    scan('msc',state,6,0,0,true)
  }
  return JSON.stringify(out)
}
