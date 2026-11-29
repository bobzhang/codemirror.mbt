ADDON_UPSTREAM.push("mode/apl/apl.js")
ADDON_CASES.runmode_apl = async () => {
  const response = await fetch("/.repos/codemirror5/mode/apl/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "text/apl"), state = CodeMirror.startState(mode)
  const s = new CodeMirror.StringStream("😀+x")
  s.start = s.pos = 2
  const plus = mode.token(s, state), copy = CodeMirror.copyState(mode, state)
  mode.token(new CodeMirror.StringStream("arg"), state)
  const forms = [mode.token(new CodeMirror.StringStream("⊢"), state), mode.token(new CodeMirror.StringStream("⊢"), copy)]
  return JSON.stringify([plus, s.pos, forms, runModeTranscript("text/apl", doc.querySelector("textarea").value +
    "\r\nx←⍬\n'😀' +⌿¯42.2 \u2218. ⍝𠮷\n\\x")])
}
