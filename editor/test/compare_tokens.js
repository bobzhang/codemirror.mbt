// Tokenizes sample texts with every given MIME type and returns a compact
// transcript, for comparing native modes against upstream (test/baseline.html).
window.tokenTranscript = function(mimes, text) {
  var out = []
  for (var mi = 0; mi < mimes.length; mi++) {
    var mode = CodeMirror.getMode({indentUnit: 2, tabSize: 4}, mimes[mi])
    var state = CodeMirror.startState(mode)
    var lines = text.split("\n")
    out.push("## " + mimes[mi])
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i], toks = []
      if (line == "" && mode.blankLine) mode.blankLine(state)
      var stream = new CodeMirror.StringStream(line, 4, {lookAhead: function(n) { return lines[i + n] }})
      while (!stream.eol()) {
        var style = mode.token(stream, state)
        toks.push(stream.current() + "|" + style)
        stream.start = stream.pos
      }
      var ind = mode.indent ? mode.indent(state, "", "") : null
      var next = (lines[i + 1] || "").replace(/^\s+/, "")
      var ind2 = mode.indent && next ? mode.indent(state, next, lines[i + 1]) : null
      out.push(toks.join(" ") + "  @" + (ind === CodeMirror.Pass ? "P" : ind) + "/" + (ind2 === CodeMirror.Pass ? "P" : ind2))
    }
  }
  return out.join("\n")
}

// Load upstream scripts (paths relative to .repos/codemirror5/), in order.
window.loadUpstream = async function(paths) {
  for (const p of paths) {
    await new Promise((resolve, reject) => {
      const s = document.createElement("script")
      s.src = "/.repos/codemirror5/" + p
      s.onload = resolve
      s.onerror = reject
      document.head.appendChild(s)
    })
  }
}

// Compare a transcript with one saved under `key` (by the other page).
window.diffTranscript = function(key, t) {
  const saved = localStorage.getItem(key)
  if (saved == null) { localStorage.setItem(key, t); return "saved " + t.length }
  localStorage.removeItem(key)
  const a = t.replace(/\|undefined/g, "|null").split("\n"), b = saved.replace(/\|undefined/g, "|null").split("\n")
  const diffs = []
  for (let i = 0; i < Math.max(a.length, b.length); i++)
    if (a[i] !== b[i]) diffs.push("this : " + a[i] + "\nsaved: " + b[i])
  return diffs.length ? diffs.length + " diffs\n" + diffs.slice(0, 5).join("\n\n") : "identical (" + a.length + " lines)"
}

// items: [spec, sampleKey] pairs.
window.transcriptOf = function(items) {
  return items.map(([spec, key]) => tokenTranscript([spec], SAMPLES[key])).join("\n")
}
