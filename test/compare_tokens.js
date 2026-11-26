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
      out.push(toks.join(" ") + "  @" + (ind === CodeMirror.Pass ? "P" : ind))
    }
  }
  return out.join("\n")
}
