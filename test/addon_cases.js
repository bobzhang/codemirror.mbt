// Scripted addon scenarios, run on native.html (native addons) and on
// baseline.html (upstream addon scripts) to compare their results.
window.ADDON_CASES = {}

// Type keys into an editor: strings are typed character by character,
// {key: "Backspace"} etc. press a named key.
function press(cm, keys) {
  const codes = {Backspace: 8, Enter: 13, Tab: 9, Delete: 46, Left: 37, Right: 39, Up: 38, Down: 40, Esc: 27}
  for (const k of keys) {
    if (typeof k == "string") {
      for (const ch of k) {
        const e = {type: "keypress", charCode: ch.charCodeAt(0), keyCode: ch.charCodeAt(0), target: cm.getInputField(),
                   preventDefault() { this.defaultPrevented = true }, stopPropagation() {}}
        cm.triggerOnKeyPress(e)
        if (!e.defaultPrevented) cm.replaceSelection(ch)
      }
    } else {
      cm.triggerOnKeyDown({type: "keydown", keyCode: codes[k.key], target: cm.getInputField(), shiftKey: !!k.shift, ctrlKey: !!k.ctrl,
                           altKey: !!k.alt, metaKey: !!k.meta, preventDefault() { this.defaultPrevented = true }, stopPropagation() {}})
    }
  }
}
window.addonPress = press

function snapshot(cm) {
  return JSON.stringify({value: cm.getValue(),
    sel: cm.listSelections().map(r => [r.anchor.line, r.anchor.ch, r.head.line, r.head.ch])})
}
window.addonSnapshot = snapshot

window.runAddonCases = async function(names) {
  const out = []
  for (const name of names || Object.keys(ADDON_CASES)) {
    const place = document.createElement("div")
    document.body.appendChild(place)
    try { out.push(name + ": " + await ADDON_CASES[name](place)) }
    catch (e) { out.push(name + ": ERROR " + e.message) }
    place.remove()
  }
  return out.join("\n")
}
window.addonSleep = ms => new Promise(r => setTimeout(r, ms))

function closeBracketsCase(opts, value, setup, keys) {
  return place => {
    const cm = CodeMirror(place, Object.assign({value, autoCloseBrackets: true}, opts))
    setup(cm)
    const steps = []
    for (const k of keys) { press(cm, [k]); steps.push(snapshot(cm)) }
    return steps.join(" | ")
  }
}

ADDON_CASES.closebrackets_basic = closeBracketsCase({}, "", cm => {}, ["(", "a", ")", "[", "{", {key: "Backspace"}, {key: "Backspace"}, "'", "x", "'", "\""])
ADDON_CASES.closebrackets_surround = closeBracketsCase({}, "foo bar", cm => cm.setSelection({line: 0, ch: 0}, {line: 0, ch: 3}), ["(", "[", "\""])
ADDON_CASES.closebrackets_explode = closeBracketsCase({mode: "javascript"}, "function f() ", cm => cm.setCursor(0, 13), ["{", {key: "Enter"}, "x"])
ADDON_CASES.closebrackets_word = closeBracketsCase({}, "abc def", cm => cm.setCursor(0, 3), ["'", "(", ")"])
ADDON_CASES.closebrackets_triples = closeBracketsCase({mode: "python", autoCloseBrackets: {pairs: "()[]{}''\"\"", triples: "'\""}}, "", cm => {}, ["\"", "\"", "\"", "x"])
ADDON_CASES.closebrackets_multi = closeBracketsCase({}, "a\nb\nc", cm => cm.setSelections([{anchor: {line: 0, ch: 1}, head: {line: 0, ch: 1}}, {anchor: {line: 1, ch: 1}, head: {line: 1, ch: 1}}]), ["(", ")", {key: "Backspace"}])
ADDON_CASES.closebrackets_string_pairs = closeBracketsCase({autoCloseBrackets: "<>()"}, "", cm => {}, ["<", "(", "[", ">"])
ADDON_CASES.closebrackets_off = place => {
  const cm = CodeMirror(place, {value: "", autoCloseBrackets: true})
  cm.setOption("autoCloseBrackets", false)
  press(cm, ["("])
  return snapshot(cm)
}

// ---- fold ----
function rangeStr(r) { return r ? `${r.from.line}:${r.from.ch}-${r.to.line}:${r.to.ch}` : String(r) }
function finderCase(finder, mode, value) {
  return place => {
    const cm = CodeMirror(place, {value, mode})
    const out = []
    for (let l = 0; l < cm.lineCount(); l++) {
      const len = cm.getLine(l).length
      for (const ch of [0, len >> 1, len]) out.push(rangeStr(CodeMirror.fold[finder](cm, CodeMirror.Pos(l, ch))))
    }
    return out.join(" ")
  }
}
const jsSample = "function f(a, b) {\n  if (a) {\n    return [1,\n      2];\n  }\n  // { not a brace\n  return \"{\" + b;\n}\nimport {x} from 'y';\nimport z from 'w';\nfoo();\n/* block\n   comment */\nvar o = {\n};"
ADDON_CASES.fold_brace = finderCase("brace", "javascript", jsSample)
ADDON_CASES.fold_braceParen = finderCase("brace-paren", "javascript", jsSample + "\ncall(\n  1,\n  2)")
ADDON_CASES.fold_import = finderCase("import", "javascript", jsSample)
ADDON_CASES.fold_comment = finderCase("comment", "javascript", jsSample)
ADDON_CASES.fold_include = finderCase("include", "text/x-csrc", "#include <a.h>\n#include <b.h>\n#include \"c.h\"\nint x;\n#include <d.h>")
ADDON_CASES.fold_indent = finderCase("indent", "python", "def f(x):\n    if x:\n        return 1\n    # comment\n\n    return 2\nclass A:\n\tpass\nz = 1")
ADDON_CASES.fold_markdown = finderCase("markdown", "markdown", "# Title\ntext\n## Sub\nmore\n\nSetext\n======\nbody\n### Deep\nx\n# Next\ny")
ADDON_CASES.fold_xml = finderCase("xml", "xml", "<root>\n  <a href=\"x\">\n    <b/>\n    <c>text</c>\n  </a>\n  <!-- <d> -->\n  <e\n    attr=\"1\">\n  </e>\n</root>")
ADDON_CASES.fold_auto = finderCase("auto", "javascript", jsSample)
ADDON_CASES.fold_code = place => {
  const cm = CodeMirror(place, {value: jsSample, mode: "javascript"})
  const out = [], events = []
  cm.on("fold", (c, f, t) => events.push("fold " + rangeStr({from: f, to: t})))
  cm.on("unfold", (c, f, t) => events.push("unfold " + rangeStr({from: f, to: t})))
  cm.foldCode(CodeMirror.Pos(0, 0))
  out.push(cm.isFolded(CodeMirror.Pos(0, 18)), cm.getAllMarks().length, cm.getAllMarks()[0] && cm.getAllMarks()[0].__isFold)
  cm.foldCode(CodeMirror.Pos(0, 0))
  out.push(cm.isFolded(CodeMirror.Pos(0, 18)), cm.getAllMarks().length)
  cm.foldCode(1, {rangeFinder: CodeMirror.fold.brace, widget: "...", minFoldSize: 1})
  out.push(cm.getAllMarks().map(m => rangeStr(m.find()) + " " + (m.replacedWith && m.replacedWith.textContent)).join(";"))
  cm.foldCode(CodeMirror.Pos(1, 0), null, "fold")
  out.push(cm.getAllMarks().length)
  cm.foldCode(CodeMirror.Pos(1, 0), null, "unfold")
  out.push(cm.getAllMarks().length)
  cm.execCommand("foldAll")
  out.push(cm.getAllMarks().map(m => rangeStr(m.find())).join(";"))
  cm.execCommand("unfoldAll")
  out.push(cm.getAllMarks().length)
  cm.setCursor(2, 4); cm.execCommand("fold"); out.push(cm.getAllMarks().length)
  cm.setCursor(2, 4); cm.execCommand("unfold"); out.push(cm.getAllMarks().length)
  cm.foldCode(CodeMirror.Pos(5, 0), {scanUp: true}); out.push(cm.getAllMarks().map(m => rangeStr(m.find())).join(";"))
  cm.setOption("foldOptions", {widget: (from, to) => "<" + (to.line - from.line) + ">"})
  cm.execCommand("unfoldAll"); cm.foldCode(CodeMirror.Pos(0, 0))
  out.push(cm.getAllMarks().map(m => m.replacedWith && m.replacedWith.textContent).join(";"))
  out.push(typeof cm.foldOption(null, "rangeFinder"), cm.foldOption({minFoldSize: 3}, "minFoldSize"), cm.foldOption(null, "scanUp"))
  return out.join(" | ") + " || " + events.join(", ")
}
ADDON_CASES.fold_gutter = async place => {
  const cm = CodeMirror(place, {value: jsSample, mode: "javascript", gutters: ["CodeMirror-foldgutter"], foldGutter: true})
  const markers = () => { const r = []; cm.eachLine(l => { const g = l.gutterMarkers && l.gutterMarkers["CodeMirror-foldgutter"]; r.push(g ? g.className : "-") }); return r.join(",") }
  const out = [markers()]
  cm.replaceRange("\n", CodeMirror.Pos(0, 0)); await addonSleep(700); out.push(markers())
  cm.foldCode(CodeMirror.Pos(1, 0)); out.push(markers())
  const gutter = cm.getGutterElement().querySelector(".CodeMirror-foldgutter")
  cm.setOption("foldGutter", {indicatorOpen: "open-x", minFoldSize: 2}); out.push(markers())
  cm.setOption("foldGutter", false); out.push(markers())
  return out.join(" | ")
}
ADDON_CASES.fold_tags = place => {
  const cm = CodeMirror(place, {value: "<a>\n  <b x=\"1\"><c/></b>\n  <d>\n    text\n  </d>\n</a>", mode: "xml"})
  const t = r => r ? (r.tag + "@" + rangeStr(r)) : String(r)
  const out = []
  for (const [l, ch] of [[0, 1], [1, 4], [1, 11], [1, 13], [2, 3], [3, 4], [4, 3], [5, 2]]) {
    const m = CodeMirror.findMatchingTag(cm, CodeMirror.Pos(l, ch))
    out.push(m ? `${m.at}:${t(m.open)}/${t(m.close)}` : String(m))
    const e = CodeMirror.findEnclosingTag(cm, CodeMirror.Pos(l, ch))
    out.push(e ? `${t(e.open)}~${t(e.close)}` : String(e))
  }
  out.push(t(CodeMirror.scanForClosingTag(cm, CodeMirror.Pos(2, 5), "d")))
  out.push(t(CodeMirror.scanForClosingTag(cm, CodeMirror.Pos(0, 3), "a", 3)))
  return out.join(" ")
}

// ---- edit ----
function typeCase(opts, value, cursor, keys) {
  return place => {
    const cm = CodeMirror(place, Object.assign({value}, opts))
    if (cursor) cm.setCursor(cursor[0], cursor[1])
    const steps = []
    for (const k of keys) {
      if (typeof k == "function") k(cm)
      else press(cm, [k])
      steps.push(snapshot(cm))
    }
    return steps.join(" | ")
  }
}
const cmd = name => cm => cm.execCommand(name)
ADDON_CASES.closetag_html = typeCase({mode: "text/html", autoCloseTags: true}, "", null, ["<", "d", "i", "v", ">", "<", "b", ">", "x", "<", "/", "<", "/"])
ADDON_CASES.closetag_indent = typeCase({mode: "text/html", autoCloseTags: true}, "<body>\n</body>", [0, 6], [{key: "Enter"}, "<", "u", "l", ">", "<", "b", "r", ">"])
ADDON_CASES.closetag_xml = typeCase({mode: "xml", autoCloseTags: {emptyTags: ["e"], whenClosing: true}}, "", null, ["<", "a", ">", "<", "e", ">", "<", "b", " ", "x", "=", "\"", "1", "\"", ">", cmd("closeTag")])
ADDON_CASES.closetag_existing = typeCase({mode: "xml", autoCloseTags: true}, "<a></a>", [0, 2], [">"])
ADDON_CASES.closetag_noOpening = typeCase({mode: "xml", autoCloseTags: {whenOpening: false}}, "", null, ["<", "a", ">", "<", "/"])
ADDON_CASES.closetag_mixed = typeCase({mode: "text/html", autoCloseTags: true}, "<script>\nvar x = 1;\n", [2, 0], ["<", "/"])
ADDON_CASES.matchtags = place => {
  const cm = CodeMirror(place, {value: "<a>\n  <b>x</b>\n  <c/>\n  <d>\n</a>", mode: "xml", matchTags: {bothTags: true}})
  const out = []
  for (const [l, ch] of [[0, 1], [1, 3], [1, 8], [2, 3], [3, 3], [4, 2]]) {
    cm.setCursor(l, ch)
    out.push(cm.getAllMarks().map(m => m.className + "@" + rangeStr(m.find())).join(";"))
  }
  cm.setCursor(1, 3); cm.execCommand("toMatchingTag"); out.push(snapshot(cm))
  cm.setOption("matchTags", false); out.push(cm.getAllMarks().length)
  return out.join(" | ")
}
const md = name => cm => cm.execCommand("newlineAndIndentContinueMarkdownList")
ADDON_CASES.continuelist = place => {
  const out = []
  for (const [value, cursor] of [["- item", [0, 6]], ["1. one\n2. two\n3. three", [0, 6]], ["> quote", [0, 7]], ["- ", [0, 2]], ["* [x] done", [0, 10]], ["plain", [0, 5]], ["  10) ten\n  11) eleven\n    - sub\n  12) twelve", [0, 9]], ["> - a", [0, 5]], ["- item", [0, 0]]]) {
    const cm = CodeMirror(place, {value, mode: "markdown"})
    cm.setCursor(cursor[0], cursor[1])
    md()(cm)
    out.push(snapshot(cm))
    cm.getWrapperElement().remove()
  }
  const cm = CodeMirror(place, {value: "x = 1", mode: "javascript"}); cm.setCursor(0, 5); md()(cm); out.push(snapshot(cm))
  return out.join(" | ")
}
ADDON_CASES.trailingspace = place => {
  const cm = CodeMirror(place, {value: "a  \nb\t\n  \nc", showTrailingSpace: true})
  const out = []
  for (let l = 0; l < 4; l++) out.push(JSON.stringify(cm.getLineTokens(l).map(t => t.string + "|" + t.type)))
  out.push(cm.getWrapperElement().querySelectorAll(".cm-trailingspace").length)
  cm.setOption("showTrailingSpace", false)
  out.push(cm.getWrapperElement().querySelectorAll(".cm-trailingspace").length)
  return out.join(" ")
}

// Upstream scripts to load on baseline.html for these cases
// (`await loadUpstream(ADDON_UPSTREAM)`).
window.ADDON_UPSTREAM = ['mode/javascript/javascript.js', 'mode/css/css.js', 'mode/clike/clike.js',
  'mode/python/python.js', 'mode/xml/xml.js', 'mode/htmlmixed/htmlmixed.js', 'mode/markdown/markdown.js',
  'mode/sql/sql.js',
  'addon/fold/foldcode.js', 'addon/fold/brace-fold.js', 'addon/fold/comment-fold.js',
  'addon/fold/indent-fold.js', 'addon/fold/markdown-fold.js', 'addon/fold/xml-fold.js',
  'addon/fold/foldgutter.js', 'addon/edit/closebrackets.js', 'addon/edit/closetag.js',
  'addon/edit/matchtags.js', 'addon/edit/continuelist.js', 'addon/edit/trailingspace.js']
