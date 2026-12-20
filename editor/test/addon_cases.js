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

ADDON_CASES.document_position_clipping = () => {
  const doc = CodeMirror.Doc("a😀\n\n尾", null, 7)
  const out = []
  function record() {
    for (const [line, ch] of [[6, 99], [7, 2], [7, null], [8, 5], [9, -1], [20, -1]]) {
      const p = doc.clipPos(CodeMirror.Pos(line, ch, "after"))
      out.push([p.line, p.ch, p.sticky])
    }
  }
  record()
  doc.replaceRange("x", CodeMirror.Pos(7, 1), CodeMirror.Pos(99, -1))
  record()
  doc.undo()
  record()
  return JSON.stringify(out)
}

ADDON_CASES.linked_readonly_after_undo = place => {
  const parent = CodeMirror(place, {value: "aaa\nbbb\nccc"})
  const slice = parent.getDoc().linkedDoc({from: 1, to: 2, sharedHist: true})
  const child = CodeMirror(place, {value: slice})
  const pos = CodeMirror.Pos
  parent.markText(pos(0, 0), pos(2, 3), {shared: true, readOnly: true})
  parent.setValue("X\nY")
  parent.undo()
  child.replaceRange("!", pos(2, 1))
  return JSON.stringify([parent.getValue(), child.firstLine(), child.getValue()])
}

ADDON_CASES.empty_widget_preserves_dom_parent = place => {
  const cm = CodeMirror(place, {value: "abc"})
  const holder = document.createElement("div")
  const widget = holder.appendChild(document.createElement("span"))
  const pos = CodeMirror.Pos(0, 1)
  const mark = cm.markText(pos, pos, {replacedWith: widget})
  return JSON.stringify([widget.parentNode === holder, Boolean(mark.find())])
}

ADDON_CASES.document_utf16_offsets = () => {
  const out = []
  for (const sep of ["\n", "\r\n", "😀!"]) {
    const doc = CodeMirror.Doc(["a😀", "", "中", ""].join(sep), null, 0, sep)
    function record() {
      for (let i = -1; i <= doc.getValue().length + 1; i++) {
        const p = doc.posFromIndex(i)
        out.push([p.line, p.ch, doc.indexFromPos(p)])
      }
      for (const [line, ch] of [[-1, 20], [0, -1], [1, 20], [8, -1]])
        out.push(doc.indexFromPos(CodeMirror.Pos(line, ch)))
    }
    record()
    doc.replaceRange("😀" + sep + "bc", CodeMirror.Pos(0, 1), CodeMirror.Pos(2, 1))
    record()
    doc.undo()
    record()
  }
  return JSON.stringify(out)
}

ADDON_CASES.selection_range_vertical_movement = place => {
  const out = []
  for (const importHistory of [false, true]) {
    const cm = CodeMirror(place, {value: "abcdef\nx\nabcdef"})
    cm.setCursor(0, 5)
    cm.execCommand("goLineDown")
    const range = cm.listSelections()[0]
    const goal = range.goalColumn
    out.push(cm.getCursor().ch, range === cm.doc.sel.primary(), typeof goal)
    cm.replaceRange("!", cm.getCursor())
    if (importHistory) cm.setHistory(JSON.parse(JSON.stringify(cm.getHistory())))
    cm.undo()
    out.push(cm.listSelections()[0].goalColumn === goal)
    cm.execCommand("goLineDown")
    out.push(cm.getCursor().line, cm.getCursor().ch)
  }
  return JSON.stringify(out)
}

ADDON_CASES.selection_cross_line_replace = place => {
  const out = []
  for (const selectionsMayTouch of [false, true]) {
    const cm = CodeMirror(place, {value: "a😀bc\nsecond\n尾😀end\nlast", selectionsMayTouch})
    const range = (line, anchor, head) => ({
      anchor: CodeMirror.Pos(line, anchor), head: CodeMirror.Pos(line, head)
    })
    const record = () => out.push([snapshot(cm), cm.getCursor().line, cm.getCursor().ch])
    cm.setSelections([range(3, 2, 1), range(0, 3, 1), range(0, 3, 4), range(1, 1, 4)], 0)
    record()
    cm.replaceRange("甲\n😀", CodeMirror.Pos(0, 3), CodeMirror.Pos(2, 3))
    record()
    cm.undo()
    record()
    cm.redo()
    record()
  }
  return JSON.stringify(out)
}

window.runAddonCaseResults = async function(names) {
  const out = []
  for (const name of names || Object.keys(ADDON_CASES)) {
    const place = document.createElement("div")
    document.body.appendChild(place)
    try { out.push({name, output: String(await ADDON_CASES[name](place))}) }
    catch (e) { out.push({name, error: String(e?.message ?? e)}) }
    finally { place.remove() }
  }
  return out
}
window.runAddonCases = async function(names) {
  return (await runAddonCaseResults(names)).map(r =>
    r.name + ": " + (r.error === undefined ? r.output : "ERROR " + r.error)).join("\n")
}
window.addonSleep = ms => new Promise(r => setTimeout(r, ms))

function closeBracketsCase(opts, value, setup, keys) {
  return place => {
    const cm = CodeMirror(place, Object.assign({value, autoCloseBrackets: true, mode: "text/plain"}, opts))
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
  const cm = CodeMirror(place, {value: "", autoCloseBrackets: true, mode: "text/plain"})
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
// A custom finder gets the position it was asked at, and its range is
// folded as it gave it (with the positions' stickiness).
ADDON_CASES.fold_custom_finder = place => {
  const cm = CodeMirror(place, {value: "abc\ndef\nghi\njkl", mode: "text/plain"})
  const out = []
  cm.on("fold", (c, f, t) => out.push(`fold ${rangeStr({from: f, to: t})} ${f.sticky} ${t.sticky}`))
  const rangeFinder = (cm, pos) => {
    out.push(`asked ${pos.line}:${pos.ch} ${pos.sticky}`)
    return pos.line == 1 ? null : {from: CodeMirror.Pos(pos.line, 1, "before"), to: CodeMirror.Pos(pos.line + 2, 1, "after")}
  }
  cm.foldCode(CodeMirror.Pos(0, 2, "after"), {rangeFinder})
  cm.foldCode(CodeMirror.Pos(1, 2, "before"), {rangeFinder, scanUp: true})
  cm.getAllMarks().forEach(m => m.clear())
  cm.foldCode(CodeMirror.Pos(1, 2, "before"), {rangeFinder, scanUp: true})
  out.push(cm.getAllMarks().map(m => rangeStr(m.find())).join(";"))
  return out.join(" | ")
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
// Folding with the mouse and commands: clicks on the fold gutter's markers
// and on a fold's widget, the cursor entering a fold, foldAll and
// unfoldAll. `native` highlights with the native JavaScript tokenizer where
// the page has it (native.html, where it must), and with the JavaScript mode
// elsewhere, so both highlighters are compared with upstream.
function foldClicksCase(native) {
  return async place => {
    const nativeMode = {name: "native", language: "javascript", like: "javascript"}
    const hasNative = CodeMirror.getMode({}, nativeMode).name == "native"
    if (native && !hasNative && location.pathname.endsWith("/native.html")) throw new Error("no native mode on native.html")
    const mode = native && hasNative ? nativeMode : "javascript"
    const cm = CodeMirror(place, {value: jsSample, mode, gutters: ["CodeMirror-foldgutter"]})
    cm.setOption("foldGutter", true)
    const marker = l => {
      const g = cm.lineInfo(l).gutterMarkers
      return g && g["CodeMirror-foldgutter"]
    }
    const markers = () => { const r = []; for (let l = 0; l < cm.lineCount(); l++) { const m = marker(l); r.push(m ? m.className.replace(/ CodeMirror-guttermarker-subtle/, "").replace("CodeMirror-foldgutter-", "") : "-") } return r.join(",") }
    const folds = () => cm.getAllMarks().filter(m => m.__isFold).map(m => rangeStr(m.find())).sort().join(";") || "none"
    // A mouse press on `el`, at the middle of line `line` (the markers have
    // no height without the addon's style sheet).
    const mousedown = (el, line) => {
      if (!el) throw new Error("nothing to click: " + out.join(" | "))
      const r = el.getBoundingClientRect(), c = cm.charCoords(CodeMirror.Pos(line, 0), "window")
      el.dispatchEvent(new MouseEvent("mousedown", {bubbles: true, cancelable: true, button: 0, clientX: r.left + r.width / 2, clientY: (c.top + c.bottom) / 2}))
    }
    const out = [markers()]
    const click = l => { mousedown(marker(l), l); out.push(`click ${l}: ${folds()} ${markers()}`) }
    click(0); click(0)
    click(1); click(0)
    // A click on a fold's widget unfolds it.
    mousedown(place.querySelector(".CodeMirror-foldmarker"), 0); out.push(`widget: ${folds()}`)
    // The cursor entering a fold unfolds it.
    cm.setCursor(2, 4); out.push(`cursor: ${folds()}`)
    cm.execCommand("foldAll"); out.push(`foldAll: ${folds()} ${markers()}`)
    cm.execCommand("unfoldAll"); out.push(`unfoldAll: ${folds()} ${markers()}`)
    return out.join(" | ")
  }
}
ADDON_CASES.fold_clicks = foldClicksCase(false)
ADDON_CASES.fold_clicks_native = foldClicksCase(true)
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
  const cm = CodeMirror(place, {value: "a  \nb\t\n  \nc", showTrailingSpace: true, mode: "css"})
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

// ---- search ----
function dialogEnter(cm, value, shift) {
  const inp = cm.getWrapperElement().querySelector(".CodeMirror-dialog input")
  if (!inp) return "no-dialog"
  inp.value = value
  inp.dispatchEvent(new KeyboardEvent("keydown", {keyCode: 13, shiftKey: !!shift, bubbles: true}))
  return "ok"
}
function dialogs(cm) { return cm.getWrapperElement().querySelectorAll(".CodeMirror-dialog").length }
function clickButton(cm, i) {
  const b = cm.getWrapperElement().querySelectorAll(".CodeMirror-dialog button")[i]
  if (!b) return "no-button"
  b.dispatchEvent(new MouseEvent("click", {bubbles: true}))
  return "ok"
}
function sel(cm) { return cm.listSelections().map(r => `${r.anchor.line}:${r.anchor.ch}-${r.head.line}:${r.head.ch}`).join(",") }
const searchText = "foo bar Foo\nbaz foo\nfoofoo\nlast foo"
ADDON_CASES.search_find = place => {
  const cm = CodeMirror(place, {value: searchText})
  const out = []
  cm.execCommand("find"); out.push(dialogs(cm), dialogEnter(cm, "foo"), sel(cm), dialogs(cm))
  out.push(cm.getWrapperElement().querySelectorAll(".cm-searching").length)
  cm.execCommand("findNext"); out.push(sel(cm))
  cm.execCommand("findNext"); out.push(sel(cm))
  cm.execCommand("findPrev"); out.push(sel(cm))
  cm.execCommand("clearSearch"); out.push(cm.getWrapperElement().querySelectorAll(".cm-searching").length)
  cm.setCursor(0, 0); cm.execCommand("find"); dialogEnter(cm, "/f(o+)/i"); out.push(sel(cm))
  cm.execCommand("findNext"); out.push(sel(cm))
  cm.execCommand("clearSearch")
  cm.setCursor(0, 0); cm.execCommand("find"); dialogEnter(cm, "Foo"); out.push(sel(cm))
  cm.execCommand("clearSearch")
  cm.setCursor(0, 0); cm.execCommand("find"); dialogEnter(cm, "a\\nb"); out.push(sel(cm))
  cm.execCommand("clearSearch")
  cm.setCursor(0, 0); cm.execCommand("find"); dialogEnter(cm, "zzz"); out.push(sel(cm))
  cm.execCommand("clearSearch")
  return out.join(" | ")
}
ADDON_CASES.search_persistent = place => {
  const cm = CodeMirror(place, {value: searchText})
  const out = []
  cm.execCommand("findPersistent"); out.push(dialogs(cm), dialogEnter(cm, "foo"), sel(cm), dialogs(cm))
  dialogEnter(cm, "foo"); out.push(sel(cm))
  dialogEnter(cm, "foo", true); out.push(sel(cm))
  dialogEnter(cm, "baz"); out.push(sel(cm))
  const inp = cm.getWrapperElement().querySelector(".CodeMirror-dialog input")
  inp.dispatchEvent(new KeyboardEvent("keydown", {keyCode: 27, bubbles: true})); out.push(dialogs(cm))
  cm.setSelection(CodeMirror.Pos(1, 4), CodeMirror.Pos(1, 7))
  cm.execCommand("findPersistentNext"); out.push(sel(cm), dialogs(cm))
  return out.join(" | ")
}
ADDON_CASES.search_replace = place => {
  const cm = CodeMirror(place, {value: searchText})
  const out = []
  cm.execCommand("replaceAll"); out.push(dialogEnter(cm, "foo")); out.push(dialogEnter(cm, "X\\tY")); out.push(JSON.stringify(cm.getValue()))
  cm.setValue(searchText)
  cm.execCommand("replaceAll"); dialogEnter(cm, "/f(o+)/"); dialogEnter(cm, "<$1|$2>"); out.push(JSON.stringify(cm.getValue()))
  cm.setValue(searchText); cm.setCursor(0, 0)
  cm.execCommand("replace"); dialogEnter(cm, "foo"); dialogEnter(cm, "Q")
  out.push(sel(cm), clickButton(cm, 0), JSON.stringify(cm.getValue()), sel(cm))
  out.push(clickButton(cm, 1), sel(cm))
  out.push(clickButton(cm, 2), JSON.stringify(cm.getValue()), dialogs(cm))
  return out.join(" | ")
}
ADDON_CASES.search_jump = place => {
  const cm = CodeMirror(place, {value: "a\nb\nc\nd\ne\nf\ng\nh\ni\nj"})
  const out = []
  for (const v of ["3:1", "50%", "+2", "-1", ":7", "+10%", "junk", ""]) {
    cm.execCommand("jumpToLine"); dialogEnter(cm, v); out.push(sel(cm))
    if (dialogs(cm)) cm.getWrapperElement().querySelector(".CodeMirror-dialog").remove()
  }
  out.push(CodeMirror.keyMap["default"]["Alt-G"])
  return out.join(" | ")
}
ADDON_CASES.search_highlighter = async place => {
  const cm = CodeMirror(place, {value: "foo bar foo\nfoofoo foo_x\nbar foo"})
  const count = () => cm.getWrapperElement().querySelectorAll(".cm-matchhighlight").length
  const out = []
  cm.setOption("highlightSelectionMatches", true); cm.focus()
  cm.setSelection(CodeMirror.Pos(0, 0), CodeMirror.Pos(0, 3)); await addonSleep(300); out.push(count())
  cm.setSelection(CodeMirror.Pos(0, 0), CodeMirror.Pos(0, 1)); await addonSleep(300); out.push(count())
  cm.setOption("highlightSelectionMatches", {showToken: /\w/, annotateScrollbar: true}); cm.focus()
  cm.setCursor(0, 1); await addonSleep(300); out.push(count())
  cm.setOption("highlightSelectionMatches", {wordsOnly: true, minChars: 1})
  cm.setSelection(CodeMirror.Pos(1, 0), CodeMirror.Pos(1, 3)); await addonSleep(300); out.push(count())
  cm.setSelection(CodeMirror.Pos(0, 4), CodeMirror.Pos(0, 7)); await addonSleep(300); out.push(count())
  cm.setOption("highlightSelectionMatches", false); out.push(count())
  return out.join(" | ")
}
ADDON_CASES.search_annotations = place => {
  const cm = CodeMirror(place, {value: searchText + "\n" + "x\n".repeat(30) + "foo"})
  cm.display.barWidth = 5
  const ann = cm.showMatchesOnScrollbar("foo", true, "my-match")
  const n1 = cm.getWrapperElement().querySelectorAll(".my-match").length
  ann.clear()
  const n2 = cm.getWrapperElement().querySelectorAll(".my-match").length
  const a = cm.annotateScrollbar("other")
  a.update([{from: CodeMirror.Pos(0, 0), to: CodeMirror.Pos(0, 1), id: "x"}, {from: CodeMirror.Pos(20, 0), to: CodeMirror.Pos(20, 1)}])
  const els = [...cm.getWrapperElement().querySelectorAll(".other")].map(e => e.getAttribute("annotation-id"))
  a.clear()
  return [n1, n2, JSON.stringify(els), a.options.className].join(" | ")
}
ADDON_UPSTREAM.push('addon/dialog/dialog.js', 'addon/search/searchcursor.js', 'addon/scroll/annotatescrollbar.js',
  'addon/search/matchesonscrollbar.js', 'addon/search/search.js', 'addon/search/jump-to-line.js',
  'addon/search/match-highlighter.js')

// ---- selection / display ----
function lineClasses(cm) {
  const r = []
  cm.eachLine(l => { r.push([l.wrapClass, l.bgClass, l.gutterClass].map(x => x || "-").join("/")) })
  return r.join(",")
}
ADDON_CASES.sel_activeLine = place => {
  const cm = CodeMirror(place, {value: "a\nb\nc\nd", styleActiveLine: true})
  const out = [lineClasses(cm)]
  cm.setCursor(2, 0); out.push(lineClasses(cm))
  cm.setSelections([{anchor: {line: 0, ch: 0}, head: {line: 0, ch: 0}}, {anchor: {line: 3, ch: 0}, head: {line: 3, ch: 1}}]); out.push(lineClasses(cm))
  cm.setOption("styleActiveLine", {nonEmpty: true}); out.push(lineClasses(cm))
  cm.setSelection({line: 1, ch: 0}, {line: 2, ch: 0}); out.push(lineClasses(cm))
  cm.setOption("styleActiveLine", false); out.push(lineClasses(cm))
  return out.join(" | ")
}
ADDON_CASES.sel_markSelection = place => {
  const cm = CodeMirror(place, {value: Array.from({length: 40}, (_, i) => "line " + i).join("\n"), styleSelectedText: true})
  const marks = () => cm.getAllMarks().filter(m => m.className == "CodeMirror-selectedtext").map(m => rangeStr(m.find())).join(";")
  const out = []
  cm.setSelection({line: 0, ch: 2}, {line: 3, ch: 1}); out.push(marks())
  cm.setSelection({line: 0, ch: 2}, {line: 30, ch: 1}); out.push(marks())
  cm.setSelection({line: 5, ch: 0}, {line: 30, ch: 1}); out.push(marks())
  cm.setSelection({line: 5, ch: 0}, {line: 20, ch: 1}); out.push(marks())
  cm.setSelection({line: 2, ch: 0}, {line: 25, ch: 1}); out.push(marks())
  cm.replaceRange("x", {line: 39, ch: 0}); out.push(marks())
  cm.setCursor(0, 0); out.push(marks())
  cm.setOption("styleSelectedText", "custom"); cm.setOption("styleSelectedText", false); out.push(cm.getAllMarks().length)
  return out.join(" | ")
}
ADDON_CASES.sel_pointer = async place => {
  const cm = CodeMirror(place, {value: "hello world", selectionPointer: "pointer"})
  cm.setSelection({line: 0, ch: 0}, {line: 0, ch: 5})
  await addonSleep(80)
  const r = cm.display.selectionDiv.firstChild && cm.display.selectionDiv.firstChild.getBoundingClientRect()
  if (r) cm.getWrapperElement().dispatchEvent(new MouseEvent("mousemove", {clientX: r.left + 2, clientY: r.top + 2, bubbles: true}))
  await addonSleep(80)
  const a = cm.display.lineDiv.style.cursor
  cm.setOption("selectionPointer", false)
  return [!!r, a, cm.display.lineDiv.style.cursor].join(" | ")
}
ADDON_CASES.display_placeholder = place => {
  const cm = CodeMirror(place, {value: "", placeholder: "Type here"})
  const ph = () => { const e = cm.getWrapperElement().querySelector(".CodeMirror-placeholder"); return (e ? e.textContent : "none") + "/" + /CodeMirror-empty/.test(cm.getWrapperElement().className) }
  const out = [ph()]
  cm.setValue("x"); out.push(ph())
  cm.setValue(""); out.push(ph())
  const span = document.createElement("b"); span.textContent = "node"
  cm.setOption("placeholder", span); out.push(ph())
  cm.setOption("placeholder", ""); out.push(ph())
  return out.join(" | ")
}
ADDON_CASES.display_rulers = place => {
  const cm = CodeMirror(place, {value: "abc", rulers: [10, {column: 20, className: "r2", color: "red", lineStyle: "dashed", width: "2px"}]})
  const rs = () => [...cm.getWrapperElement().querySelectorAll(".CodeMirror-ruler")].map(e => e.className + "@" + e.style.left + "/" + e.style.borderColor + "/" + e.style.borderLeftStyle + "/" + e.style.borderLeftWidth).join(";")
  const out = [rs(), !!cm.getWrapperElement().querySelector(".CodeMirror-rulers")]
  cm.setOption("rulers", [5]); out.push(rs())
  cm.setOption("rulers", []); out.push(rs(), !!cm.getWrapperElement().querySelector(".CodeMirror-rulers"))
  return out.join(" | ")
}
ADDON_CASES.display_fullscreen = place => {
  const cm = CodeMirror(place, {value: "abc"})
  cm.setSize(300, 100)
  const st = () => [cm.getWrapperElement().className.includes("CodeMirror-fullscreen"), cm.getWrapperElement().style.width, cm.getWrapperElement().style.height, document.documentElement.style.overflow].join("/")
  const out = [st()]
  cm.setOption("fullScreen", true); out.push(st())
  cm.setOption("fullScreen", false); out.push(st())
  return out.join(" | ")
}
ADDON_CASES.display_panel = place => {
  const cm = CodeMirror(place, {value: "a\nb\nc"})
  cm.setSize(null, 200)
  const mk = t => { const d = document.createElement("div"); d.textContent = t; d.style.height = "20px"; return d }
  const order = () => [...cm.getWrapperElement().parentNode.children].map(e => e.classList.contains("CodeMirror") ? "CM" : e.textContent).join(",")
  const out = []
  const p1 = cm.addPanel(mk("top"))
  const p2 = cm.addPanel(mk("bottom"), {position: "bottom"})
  const p3 = cm.addPanel(mk("after-top"), {position: "after-top"})
  const p4 = cm.addPanel(mk("before-bottom"), {position: "before-bottom"})
  out.push(order(), cm.getWrapperElement().style.height, p1.height, p1.cleared)
  const p5 = cm.addPanel(mk("replaced"), {replace: p1})
  out.push(order(), p1.cleared)
  const p6 = cm.addPanel(mk("before-p2"), {before: p2})
  out.push(order())
  cm.setSize(null, 300); out.push(cm.getWrapperElement().style.height)
  for (const p of [p2, p3, p4, p5, p6]) p.clear()
  out.push(cm.getWrapperElement().parentNode == place, cm.getWrapperElement().style.height)
  return out.join(" | ")
}
ADDON_UPSTREAM.push('addon/selection/active-line.js', 'addon/selection/mark-selection.js',
  'addon/selection/selection-pointer.js', 'addon/display/placeholder.js', 'addon/display/rulers.js',
  'addon/display/fullscreen.js', 'addon/display/panel.js', 'addon/display/autorefresh.js')

// ---- wrap / scroll / runmode ----
const longPara = "This is a fairly long paragraph of text that should be wrapped at some column by the hard wrap addon, with-some-hyphenated-words too.\nIt continues on a second line\n\nSecond paragraph here that is also quite long and needs to be wrapped properly okay."
ADDON_CASES.wrap_paragraph = place => {
  const cm = CodeMirror(place, {value: longPara})
  const out = []
  const r = cm.wrapParagraph(CodeMirror.Pos(0, 0), {column: 30})
  out.push(JSON.stringify(cm.getValue()), r && rangeStr(r))
  cm.setValue(longPara)
  out.push(rangeStr(cm.wrapRange(CodeMirror.Pos(0, 0), CodeMirror.Pos(3, 10), {column: 25, killTrailingSpace: false})), JSON.stringify(cm.getValue()))
  cm.setValue(longPara)
  out.push(rangeStr(cm.wrapParagraphsInRange(CodeMirror.Pos(0, 0), CodeMirror.Pos(3, 0), {column: 40})), JSON.stringify(cm.getValue()))
  cm.setValue("  indented text that goes on and on and on and on and on\n  more")
  cm.setCursor(0, 0); cm.execCommand("wrapLines"); out.push(JSON.stringify(cm.getValue()))
  cm.setValue("short\nlines\nhere"); out.push(String(cm.wrapParagraph(CodeMirror.Pos(0, 0), {column: 80})), JSON.stringify(cm.getValue()))
  cm.setValue("averyveryverylongwordwithoutanybreaks and more"); cm.wrapParagraph(CodeMirror.Pos(0, 0), {column: 10, forceBreak: false}); out.push(JSON.stringify(cm.getValue()))
  return out.join(" | ")
}
ADDON_CASES.scroll_pastEnd = place => {
  const cm = CodeMirror(place, {value: "a\nb\nc", scrollPastEnd: true})
  cm.setSize(null, 200); cm.refresh()
  const pad = () => cm.display.lineSpace.parentNode.style.paddingBottom
  const out = [pad()]
  cm.setValue("one"); out.push(pad())
  cm.setValue("one\ntwo"); out.push(pad())
  cm.setOption("scrollPastEnd", false); out.push(pad())
  return out.join(" | ")
}
ADDON_CASES.scroll_simple = place => {
  const cm = CodeMirror(place, {value: Array.from({length: 100}, (_, i) => "line " + i + " " + "x".repeat(i * 2)).join("\n"), scrollbarStyle: "simple"})
  cm.setSize(300, 200); cm.refresh()
  const w = cm.getWrapperElement()
  const bars = () => [...w.querySelectorAll(".CodeMirror-simplescroll-horizontal, .CodeMirror-simplescroll-vertical")].map(n => n.className + ":" + n.style.display).join(";")
  const out = [bars(), w.className.includes("CodeMirror-simplescroll")]
  cm.setOption("scrollbarStyle", "overlay"); out.push(w.querySelectorAll(".CodeMirror-overlayscroll-vertical").length, w.querySelectorAll(".CodeMirror-simplescroll-vertical").length)
  cm.setOption("scrollbarStyle", "native"); out.push(w.querySelectorAll(".CodeMirror-overlayscroll-vertical").length)
  return out.join(" | ")
}
ADDON_CASES.runmode = place => {
  const out = []
  CodeMirror.runMode("var x = 1;\n\tif (x) { y(); }", "javascript", (text, style, line, start) => out.push(JSON.stringify([text, style, line, start])))
  const pre = document.createElement("pre"); place.appendChild(pre)
  CodeMirror.runMode("a\tb = 'c'\n# x", "python", pre, {tabSize: 4})
  out.push(pre.innerHTML)
  const p2 = document.createElement("pre"); p2.setAttribute("data-lang", "css"); p2.textContent = "a { color: red }"; place.appendChild(p2)
  CodeMirror.colorize([p2])
  out.push(p2.innerHTML, p2.className)
  return out.join(" ")
}
ADDON_CASES.runmode_go_crlf = () => {
  const tokens = []
  CodeMirror.runMode("/* first\r\n\r\nlast */ 变量😀x++", "text/x-go", (text, style, line, start) => {
    tokens.push([text, style, line, start])
  })
  return JSON.stringify(tokens)
}
ADDON_CASES.runmode_diff_properties = () => {
  const tokens = []
  for (const [mime, source] of [
    ["text/x-diff", "+😀 \t\r\n-removed\n  "],
    ["text/x-properties", "k=😀x\r\nv:value\\\n\n  continued"],
    ["text/x-ini", "  [😀]#comment\n[unclosed"],
  ]) {
    CodeMirror.runMode(source, mime, (text, style, line, start) => {
      tokens.push([mime, text, style, line, start])
    })
  }
  return JSON.stringify(tokens)
}
ADDON_CASES.runmode_pascal = () => {
  const tokens = []
  const source = "BeGiN 42.0; NULL\r\n{😀\r  }end\n'a\\\n  b'\n😀end+𠮷"
  CodeMirror.runMode(source, "text/x-pascal", (text, style, line, start) => {
    tokens.push([text, style, line, start])
  })
  const mode = CodeMirror.getMode({indentUnit: 2}, "text/x-pascal")
  const state = CodeMirror.startState(mode)
  function scan(line, state) {
    const stream = new CodeMirror.StringStream(line)
    while (!stream.eol()) {
      const style = mode.token(stream, state)
      tokens.push([stream.current(), style, stream.start, stream.pos])
      stream.start = stream.pos
    }
  }
  scan("(* open", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("*)end", state)
  scan("still a comment *)", copy)
  return JSON.stringify(tokens)
}
function runModeTranscript(mime, source) {
  const tokens = []
  CodeMirror.runMode(source, mime, (text, style, line, start) => {
    tokens.push([text, style, line, start])
  })
  return JSON.stringify(tokens)
}
ADDON_CASES.runmode_cmake_multiplex = () => {
  CodeMirror.defineMode("cmake-delimiter-test", config => CodeMirror.multiplexingMode(
    CodeMirror.getMode(config, "text/plain"),
    {open: "<", close: /(?=>)/, mode: CodeMirror.getMode(config, "cmake"), parseDelimiters: true}))
  const tokens = []
  CodeMirror.runMode('<"x\n>', "cmake-delimiter-test", (text, style, line, start) => {
    tokens.push([text, style, line, start])
  })
  return JSON.stringify(tokens)
}
ADDON_CASES.runmode_fortran = () => runModeTranscript("text/x-fortran",
  'INTEGER :: Kind = 1.E+2\r\n.aNd..NEQV. .unknown. !😀\n"x\\\n\n  𠮷"END\n😀kind')
ADDON_CASES.runmode_cmake = () => runModeTranscript("text/x-cmake",
  "set (VAR ${HOME})\r\n\"x${A}\\$B\n\n 😀\"\n'a $NO'\nmessage(\"𠮷\")\n# comment")
ADDON_CASES.runmode_brainfuck = () => runModeTranscript("text/x-brainfuck",
  "[]+-<>.,\u00a0😀+\r\n#+ \n\n  +-\r+\n")
ADDON_CASES.runmode_idl = () => runModeTranscript("text/x-idl",
  'PRO 😀x, ABS(x)\r\nresult = -0x2F + .25D-2\nIF\u2003THEN\n"a""b"; 𠮷\nEND\n')
ADDON_CASES.runmode_idl_multiplex = () => {
  CodeMirror.defineMode("idl-delimiter-test", config => CodeMirror.multiplexingMode(
    CodeMirror.getMode(config, "text/plain"),
    {open: /@./, close: ";", mode: CodeMirror.getMode(config, "idl")}))
  return runModeTranscript("idl-delimiter-test", "@😀𠮷+;\n@😀IF;")
}
ADDON_CASES.runmode_troff = async () => {
  const response = await fetch("/.repos/codemirror5/mode/troff/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const manual = doc.querySelector("textarea#code").value
  return runModeTranscript("text/troff", manual + '\n😀name\\m[紫😀]x\r\n.\\\" comment')
}
ADDON_CASES.troff_hidden_prefix = () => {
  const mode = CodeMirror.getMode({}, "application/x-troff")
  const stream = new CodeMirror.StringStream("😀.SH NAME", 4)
  stream.start = stream.pos = 2
  const style = stream.hideFirstChars(2, () => mode.token(stream, CodeMirror.startState(mode)))
  return JSON.stringify([stream.start, stream.pos, stream.current(), style])
}
ADDON_CASES.runmode_protobuf = async place => {
  const response = await fetch("/.repos/codemirror5/mode/protobuf/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const proto2 = doc.querySelector("#code").value
  const proto3 = doc.querySelector("#code2").value
  const cm = CodeMirror(place, {mode: "text/x-protobuf"})
  // An embedding mode may temporarily shorten the line after setting the cursor.
  const stream = new CodeMirror.StringStream("rpc {")
  stream.start = stream.pos = 5
  stream.string = "rpc"
  const mode = cm.getMode()
  const style = mode.token(stream, CodeMirror.startState(mode))
  const sample = [proto2, proto3, 'MeSsAgE名 😀x = -.5D-2; //𠮷', '"a""b" 0xF 1E+'].join("\r\n")
  return JSON.stringify([[style, stream.pos], mode.fold, cm.getHelper(CodeMirror.Pos(0, 0), "hintWords"),
    runModeTranscript("text/x-protobuf", sample)])
}
ADDON_CASES.runmode_mathematica = async () => {
  const response = await fetch("/.repos/codemirror5/mode/mathematica/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const source = doc.querySelector("#mathematicaCode").value + '\r\n(* (* 😀\n  *)*)x:=_T\n"𠮷\n x"'
  CodeMirror.defineMode("mma-delimiters", config => CodeMirror.multiplexingMode(
    CodeMirror.getMode(config, "text/plain"), { open: "<", close: /(?=>)/, parseDelimiters: true,
      mode: CodeMirror.getMode(config, "mathematica") }))
  return JSON.stringify([runModeTranscript("text/x-mathematica", source + "\n__ ___n 😀"),
    runModeTranscript("mma-delimiters", "<>")])
}
ADDON_UPSTREAM.push('mode/mathematica/mathematica.js')
ADDON_CASES.runmode_gas = async () => {
  const response = await fetch("/.repos/codemirror5/mode/gas/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const source = doc.querySelector("#code").value + '\r\n/*𠮷\n\n*/ .WORD EAX r0 #12 @😀'
  return JSON.stringify(["text/x-gas", {name:"gas", architecture:"ARMv6"}, {name:"gas", architecture:"other"}]
    .map(spec => runModeTranscript(spec, source)))
}
ADDON_UPSTREAM.push('mode/gas/gas.js')
ADDON_CASES.runmode_http = async () => {
  const response = await fetch("/.repos/codemirror5/mode/http/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const sources = [doc.querySelector("#code").value, "GET /😀 HTTP/1.1\r\nX: 𠮷\n continuation\n\nbody",
    "HTTP/1.0 000404 no\rBad\u2028:name\r\n\r\n😀"]
  const mode = CodeMirror.getMode({}, "message/http")
  const headers = mode.startState()
  const start = new CodeMirror.StringStream("GET / HTTP/1.1")
  while (!start.eol()) { mode.token(start, headers); start.start = start.pos }
  const body = CodeMirror.copyState(mode, headers)
  mode.blankLine(body)
  const hidden = [headers, body].map(state => {
    const stream = new CodeMirror.StringStream("😀X: v")
    stream.start = stream.pos = 2
    const style = stream.hideFirstChars(2, () => mode.token(stream, state))
    return [stream.current(), style, stream.pos]
  })
  return JSON.stringify([hidden, ...sources.map(source => runModeTranscript("message/http", source))])
}
ADDON_UPSTREAM.push('mode/http/http.js')
ADDON_CASES.runmode_asciiarmor = async () => {
  const response = await fetch("/.repos/codemirror5/mode/asciiarmor/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const sample = '-----BEGIN A-----\r\nK: v\r\n\r\nY😀=\n-----END B-----\n-----END A-----'
  const mode = CodeMirror.getMode({}, "application/pgp")
  const state = mode.startState()
  const open = new CodeMirror.StringStream("😀-----BEGIN A-----")
  open.start = open.pos = 2
  const visible = mode.token(open, mode.startState())
  open.start = open.pos = 2
  const hidden = open.hideFirstChars(2, () => mode.token(open, state))
  mode.blankLine(state)
  const copy = CodeMirror.copyState(mode, state)
  const close = mode.token(new CodeMirror.StringStream("-----END A-----"), copy)
  const payload = [state, copy].map(s => mode.token(new CodeMirror.StringStream("YQ=="), s))
  return JSON.stringify([
    [visible, hidden, close, payload],
    runModeTranscript("application/pgp", doc.querySelector("#code").value),
    ...["application/pgp-encrypted", "application/pgp-keys", "application/pgp-signature"]
      .map(mime => runModeTranscript(mime, sample)),
  ])
}
ADDON_UPSTREAM.push('mode/asciiarmor/asciiarmor.js')
ADDON_CASES.runmode_toml = async () => {
  const response = await fetch("/.repos/codemirror5/mode/toml/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  return runModeTranscript("text/x-toml",
    doc.querySelector("#code").value + '\r\na = [[\n"𠮷\\"x",\n\nfalse]]\n"名"=😀 # note')
}
ADDON_UPSTREAM.push('mode/toml/toml.js')
ADDON_CASES.runmode_ntriples = async () => {
  const response = await fetch("/.repos/codemirror5/mode/ntriples/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "ntriples")
  const state = mode.startState()
  const source = new CodeMirror.StringStream("<s#anchor>")
  mode.token(source, state)
  source.start = source.pos
  const copy = CodeMirror.copyState(mode, state)
  const distinctCopy = copy !== null && typeof copy === "object" && copy !== state
  const fragmentStyle = mode.token(source, copy)
  const triples = doc.querySelector("#ntriples").value
  const quads = doc.querySelector("#nquads").value
  return JSON.stringify([
    [distinctCopy, source.current(), fragmentStyle],
    runModeTranscript("application/n-triples", triples),
    runModeTranscript("application/n-quads", quads),
    runModeTranscript("text/n-triples", '<😀#名> _:b "𠮷"@en .\r\n^>x😀\n😀.'),
  ])
}
ADDON_UPSTREAM.push('mode/brainfuck/brainfuck.js', 'mode/idl/idl.js', 'mode/troff/troff.js', 'mode/protobuf/protobuf.js', 'mode/ntriples/ntriples.js')
ADDON_UPSTREAM.push('mode/diff/diff.js', 'mode/properties/properties.js', 'mode/go/go.js', 'mode/pascal/pascal.js', 'mode/fortran/fortran.js', 'mode/cmake/cmake.js', 'mode/python/python.js', 'addon/wrap/hardwrap.js', 'addon/scroll/scrollpastend.js',
  'addon/scroll/simplescrollbars.js', 'addon/runmode/runmode.js', 'addon/runmode/colorize.js')

// ---- hint ----
function hintStr(r) {
  if (!r) return String(r)
  return JSON.stringify(r.list) + "@" + rangeStr(r)
}
ADDON_CASES.hint_providers = place => {
  const out = []
  let cm = CodeMirror(place, {value: "foobar foobaz fooquux\nfo other_thing", mode: "text/plain"})
  cm.setCursor(1, 2); out.push(hintStr(CodeMirror.hint.anyword(cm)))
  cm.setCursor(1, 2); out.push(hintStr(CodeMirror.hint.anyword(cm, {word: /[a-z]+/, list: ["x"]})))
  cm.setCursor(1, 2); out.push(hintStr(CodeMirror.hint.fromList(cm, {words: ["foo", "fob", "bar"]})))
  cm.getWrapperElement().remove()
  cm = CodeMirror(place, {value: "a { col\n  color: re;\n}\na:ho {}\n@media scr {}\n.b { x: 1 !imp }", mode: "css"})
  for (const [l, ch] of [[0, 7], [1, 11], [3, 4], [4, 10], [5, 14], [0, 3]]) { cm.setCursor(l, ch); out.push(hintStr(CodeMirror.hint.css(cm))) }
  cm.getWrapperElement().remove()
  const schema = {"!top": ["root"], "!attrs": {id: null, lang: ["en", "fr"]},
    root: {attrs: {kind: ["a", "b"], fn: function() { return ["x", "y"] }}, children: ["item", "group"]},
    item: {attrs: {value: null}}, group: {children: ["item"]}}
  cm = CodeMirror(place, {value: "<\n<root \n<root kind=\"\n<root kind=\"a\n<root><it\n<root><item></\n<root fn=\n<root la", mode: "xml"})
  for (const [l, ch] of [[0, 1], [1, 6], [2, 12], [3, 13], [4, 9], [5, 14], [6, 9], [7, 8]]) {
    cm.setCursor(l, ch); out.push(hintStr(CodeMirror.hint.xml(cm, {schemaInfo: schema})))
  }
  cm.setCursor(4, 9); out.push(hintStr(CodeMirror.hint.xml(cm, {schemaInfo: schema, matchInMiddle: true, quoteChar: "'"})))
  cm.getWrapperElement().remove()
  window.__hintGlobal = {alpha: 1, alphabet: {deep: [1]}, beta: "s"}
  cm = CodeMirror(place, {value: "function f(local1, local2) {\n  var local3 = 1;\n  loc\n  __hintGlobal.alp\n  __hintGlobal.alphabet.de\n  \"str\".ch\n  ret\n}", mode: "javascript"})
  for (const [l, ch] of [[2, 5], [3, 18], [4, 26], [5, 10], [6, 5]]) {
    cm.setCursor(l, ch); const r = CodeMirror.hint.javascript(cm, {useGlobalScope: l != 2 && l != 6, additionalContext: {locX: 1}})
    out.push(hintStr(r))
  }
  cm.getWrapperElement().remove()
  cm = CodeMirror(place, {value: "x = __hintGlobal.be\ny = __hintGlobal.", mode: "coffeescript"})
  for (const [l, ch] of [[0, 19], [1, 17]]) { cm.setCursor(l, ch); out.push(hintStr(CodeMirror.hint.coffeescript(cm))) }
  return out.join(" | ")
}
ADDON_CASES.hint_menu = async place => {
  const cm = CodeMirror(place, {value: "foobar foobaz fo", mode: "text/plain"})
  const out = [], events = []
  cm.on("startCompletion", () => events.push("start")); cm.on("endCompletion", () => events.push("end"))
  const menu = () => { const ul = document.querySelector(".CodeMirror-hints"); return ul ? [...ul.children].map(li => li.textContent + (li.className.includes("active") ? "*" : "")).join(",") : "none" }
  cm.setCursor(0, 16)
  cm.showHint({hint: CodeMirror.hint.anyword, completeSingle: false}); out.push(menu(), !!cm.state.completionActive)
  press(cm, [{key: "Down"}]); out.push(menu())
  press(cm, [{key: "Up"}, {key: "Up"}]); out.push(menu())
  press(cm, [{key: "Enter"}]); out.push(menu(), snapshot(cm), !!cm.state.completionActive)
  cm.setValue("abc ab"); cm.setCursor(0, 6)
  cm.showHint({hint: CodeMirror.hint.anyword}); out.push(menu(), snapshot(cm))
  cm.setValue("xa xb x"); cm.setCursor(0, 7)
  const data = {list: [{text: "xa1", displayText: "XA-1", className: "c1"}, "xb2"], from: CodeMirror.Pos(0, 6), to: CodeMirror.Pos(0, 7)}
  CodeMirror.on(data, "pick", c => events.push("pick:" + JSON.stringify(c)))
  CodeMirror.on(data, "select", c => events.push("select:" + JSON.stringify(c)))
  cm.showHint({hint: () => data}); out.push(menu(), document.querySelector(".CodeMirror-hints li").className)
  press(cm, [{key: "Down"}, {key: "Enter"}]); out.push(snapshot(cm))
  cm.setValue("q"); cm.setCursor(0, 1)
  const asyncHint = (c, cb) => setTimeout(() => cb({list: ["qq", "qr"], from: CodeMirror.Pos(0, 0), to: CodeMirror.Pos(0, 1)}), 10)
  asyncHint.async = true
  cm.showHint({hint: asyncHint, completeSingle: false})
  out.push(menu()); await addonSleep(50); out.push(menu())
  cm.closeHint(); out.push(menu(), !!cm.state.completionActive)
  cm.showHint({hint: CodeMirror.hint.fromList, words: ["qa", "qb"], customKeys: {Right: (cm, h) => h.moveFocus(1), Enter: "pick"}})
  out.push(menu()); press(cm, [{key: "Right"}, {key: "Enter"}]); out.push(snapshot(cm))
  cm.showHint({hint: CodeMirror.hint.fromList, words: ["qbz", "qby"], completeSingle: false}); press(cm, [{key: "Esc"}]); out.push(menu())
  return out.join(" | ") + " || " + events.join(",")
}
ADDON_CASES.hint_auto = place => {
  const out = []
  let cm = CodeMirror(place, {value: "SELECT * FR", mode: "text/x-sql", hintOptions: {completeSingle: false}})
  cm.setCursor(0, 11); cm.execCommand("autocomplete")
  const menu = () => { const ul = document.querySelector(".CodeMirror-hints"); return ul ? [...ul.children].map(li => li.textContent).join(",") : "none" }
  out.push(menu()); cm.closeHint(); cm.getWrapperElement().remove()
  cm = CodeMirror(place, {value: "<html><bo", mode: "text/html", hintOptions: {completeSingle: false}})
  cm.setCursor(0, 9); cm.showHint(); out.push(menu()); cm.closeHint(); cm.getWrapperElement().remove()
  cm = CodeMirror(place, {value: "zzz zzy z", mode: "text/plain", hintOptions: {completeSingle: false}})
  cm.setCursor(0, 9); cm.showHint(); out.push(menu()); cm.closeHint()
  out.push(Object.keys(CodeMirror.htmlSchema).length, JSON.stringify(CodeMirror.htmlSchema.a.attrs.target))
  return out.join(" | ")
}
ADDON_UPSTREAM.push('mode/coffeescript/coffeescript.js', 'addon/hint/show-hint.js', 'addon/hint/anyword-hint.js',
  'addon/hint/css-hint.js', 'addon/hint/xml-hint.js', 'addon/hint/html-hint.js', 'addon/hint/javascript-hint.js',
  'addon/hint/sql-hint.js')

// ---- lint ----
ADDON_CASES.lint = async place => {
  const anns = text => text.split("\n").flatMap((l, i) => l.includes("bad") ? [{from: CodeMirror.Pos(i, l.indexOf("bad")), to: CodeMirror.Pos(i, l.indexOf("bad") + 3), message: "bad word", severity: l.includes("warn") ? "warning" : undefined}] : [])
  const state = cm => {
    const marks = cm.getAllMarks().map(m => m.className + "@" + rangeStr(m.find()) + ":" + (m.__annotation && m.__annotation.message)).join(";")
    const gut = []; cm.eachLine(l => { const g = l.gutterMarkers && l.gutterMarkers["CodeMirror-lint-markers"]; gut.push(g ? g.className + (g.firstChild ? "/" + g.firstChild.className : "") : "-") })
    const lines = []; cm.eachLine(l => { lines.push(l.wrapClass || "-") })
    return marks + " # " + gut.join(",") + " # " + lines.join(",")
  }
  const out = [], updates = []
  let cm = CodeMirror(place, {value: "ok\nbad one\nwarn bad bad\n", gutters: ["CodeMirror-lint-markers"],
    lint: {getAnnotations: anns, highlightLines: true, delay: 10, onUpdateLinting: (a, byLine) => updates.push(a.length + "/" + byLine.length),
           formatAnnotation: a => Object.assign({}, a, {message: a.message.toUpperCase()})}})
  out.push(state(cm))
  cm.replaceRange("bad ", CodeMirror.Pos(0, 0)); await addonSleep(60); out.push(state(cm))
  cm.setOption("lint", false); out.push(state(cm))
  const asyncLint = (text, cb) => setTimeout(() => cb(anns(text)), 5); asyncLint.async = true
  cm.setOption("lint", {getAnnotations: asyncLint, lintOnChange: false}); await addonSleep(30); out.push(state(cm))
  cm.setOption("lint", false)
  cm.setOption("lint", text => Promise.resolve(anns(text))); await addonSleep(10); out.push(state(cm))
  cm.setValue("bad"); cm.performLint(); await addonSleep(10); out.push(state(cm))
  cm.getWrapperElement().remove()
  window.jsonlint = {parse(t) { if (t.includes("x")) this.parseError("Parse error on x", {loc: {first_line: 1, first_column: 2, last_line: 1, last_column: 3}}) }}
  cm = CodeMirror(place, {value: "{x}", mode: "application/json", lint: true}); out.push(state(cm)); cm.getWrapperElement().remove()
  window.CSSLint = {verify(t, o) { return {messages: [{line: 1, col: 2, message: "css issue " + JSON.stringify(o), type: "warning"}]} }}
  cm = CodeMirror(place, {value: "a {}", mode: "css", lint: {options: {rule: 1}}}); out.push(state(cm)); cm.getWrapperElement().remove()
  delete window.jsonlint; delete window.CSSLint
  return out.join(" | ") + " || " + updates.join(",")
}
ADDON_UPSTREAM.push('addon/lint/lint.js', 'addon/lint/javascript-lint.js', 'addon/lint/css-lint.js',
  'addon/lint/html-lint.js', 'addon/lint/json-lint.js', 'addon/lint/yaml-lint.js', 'addon/lint/coffeescript-lint.js')

// ---- mode addons ----
ADDON_CASES.mode_addons = async place => {
  const out = []
  const toks = (cm, n) => { const r = []; for (let l = 0; l < cm.lineCount(); l++) r.push(cm.getLineTokens(l).map(t => t.string + "|" + t.type).join(" ")); return r.join(" / ") }
  CodeMirror.defineMode("addontest-overlay", config => CodeMirror.overlayMode(CodeMirror.getMode(config, "javascript"), {
    token(stream) { if (stream.match(/^TODO/)) return "todo"; while (stream.next() != null && !stream.match("TODO", false)) {} return null }
  }, true))
  let cm = CodeMirror(place, {value: "var x = 1; // TODO fix\nTODO", mode: "addontest-overlay"})
  out.push(toks(cm)); cm.getWrapperElement().remove()
  CodeMirror.defineMode("addontest-multi", config => CodeMirror.multiplexingMode(CodeMirror.getMode(config, "text/html"),
    {open: "<<", close: ">>", mode: CodeMirror.getMode(config, "text/plain"), delimStyle: "delimit", innerStyle: "inner"},
    {open: /\{\{/, close: /\}\}/, mode: CodeMirror.getMode(config, "javascript"), parseDelimiters: true}))
  cm = CodeMirror(place, {value: "<b>x</b> << plain >> {{ a + 1 }}\n{{\nb }}", mode: "addontest-multi"})
  out.push(toks(cm)); cm.getWrapperElement().remove()
  CodeMirror.defineSimpleMode("addontest-simple", {
    start: [
      {regex: /"(?:[^\\]|\\.)*?(?:"|$)/, token: "string"},
      {regex: /(function)(\s+)([a-z$][\w$]*)/, token: ["keyword", null, "variable-2"]},
      {regex: /(?:if|for|return)\b/, token: "keyword"},
      {regex: /\d+/i, token: m => m[0].length > 1 ? "number big" : "number"},
      {regex: /\/\*/, token: "comment", next: "comment"},
      {regex: /[\{\[\(]/, indent: true},
      {regex: /[\}\]\)]/, dedent: true},
      {regex: /[a-z$][\w$]*/, token: "variable"}
    ],
    comment: [{regex: /.*?\*\//, token: "comment", next: "start"}, {regex: /.*/, token: "comment"}],
    meta: {dontIndentStates: ["comment"], lineComment: "//", fold: "brace"}
  })
  cm = CodeMirror(place, {value: "function foo(a) {\n  return \"s\" + 12 + 3;\n  /* c\n  c */ if x\n}", mode: "addontest-simple"})
  out.push(toks(cm))
  const m = cm.getMode(); out.push(m.lineComment, m.fold, cm.getModeAt(CodeMirror.Pos(0, 0)).name)
  const ind = []; for (let l = 0; l < cm.lineCount(); l++) ind.push(cm.getStateAfter(l) && m.indent(cm.getStateAfter(l), "", ""))
  out.push(ind.join(","))
  cm.getWrapperElement().remove()
  let err = "none"; try { CodeMirror.simpleMode({}, {foo: []}) } catch (e) { err = e.message } out.push(err)
  err = "none"; try { CodeMirror.simpleMode({}, {start: [{regex: /a/, next: "nope"}]}) } catch (e) { err = e.message } out.push(err)
  const calls = []
  CodeMirror.requireMode("javascript", () => calls.push("js"))
  CodeMirror.requireMode({name: "addontest-simple"}, () => calls.push("simple"))
  CodeMirror.requireMode("addontest-missing", () => calls.push("missing"), {loadMode: (file, cb) => { calls.push("load:" + file); CodeMirror.defineMode("addontest-missing", () => ({token(s) { s.skipToEnd() }})); cb() }})
  CodeMirror.requireMode("addontest-missing2", () => calls.push("missing2"), {path: m => "/x/" + m + ".js", loadMode: (file, cb) => { calls.push("load:" + file); cb() }})
  out.push(calls.join(","), CodeMirror.modeURL)
  return out.join(" | ")
}
ADDON_UPSTREAM.push('addon/mode/overlay.js', 'addon/mode/multiplex.js', 'addon/mode/simple.js', 'addon/mode/loadmode.js')
// A mode's electricInput is the regexp object the mode supplied, and typing
// text that completes it re-indents the line.
ADDON_CASES.electric_input_identity = place => {
  const out = []
  const simpleRe = /^\s*\}$/
  CodeMirror.defineSimpleMode("addontest-electric-simple", {
    start: [{regex: /\{/, indent: true}, {regex: /\}/, dedent: true}, {regex: /./, token: "variable"}],
    meta: {electricInput: simpleRe}
  })
  const jsRe = /^\s*end$/g
  CodeMirror.defineMode("addontest-electric-js", config => ({
    startState: () => ({depth: 0}),
    token(stream, state) {
      if (stream.match(/^begin\b/)) { state.depth++; return "keyword" }
      if (stream.match(/^end\b/)) { state.depth = Math.max(0, state.depth - 1); return "keyword" }
      stream.next(); return null
    },
    indent(state, textAfter) { return config.indentUnit * (state.depth - (/^\s*end/.test(textAfter) ? 1 : 0)) },
    electricInput: jsRe
  }))
  for (const [name, re, value, keys] of [
    ["addontest-electric-simple", simpleRe, "{\n  x\n      ", ["}"]],
    ["addontest-electric-js", jsRe, "begin\n  x\n      en", ["d", {key: "Enter"}, "e", "n", "d"]],
  ]) {
    // With contenteditable input, a keypress goes through applyTextInput,
    // which checks electricInput; the textarea's synthetic keypress does not.
    const cm = CodeMirror(place, {value, mode: name, indentUnit: 2, inputStyle: "contenteditable"})
    const mode = cm.getMode()
    out.push([name, mode.electricInput === re, mode.electricInput === CodeMirror.getMode({}, name).electricInput])
    cm.setCursor(2, value.split("\n")[2].length)
    const steps = []
    for (const k of keys) { press(cm, [k]); steps.push(JSON.stringify(cm.getValue())) }
    out.push(steps.join(" "), re.lastIndex)
    cm.getWrapperElement().remove()
  }
  const js = CodeMirror.getMode({}, "javascript").electricInput
  out.push(js instanceof RegExp, js.source, js === CodeMirror.getMode({}, "javascript").electricInput)
  return JSON.stringify(out)
}

// ---- merge ----
// A small deterministic stand-in for the diff_match_patch library (character
// LCS diff), so both pages diff the same way.
if (!window.diff_match_patch) {
  window.DIFF_DELETE = -1; window.DIFF_INSERT = 1; window.DIFF_EQUAL = 0
  window.diff_match_patch = function() {}
  diff_match_patch.prototype.diff_main = function(a, b) {
    const n = a.length, m = b.length, w = m + 1
    const t = new Uint16Array((n + 1) * w)
    for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--)
      t[i * w + j] = a[i] == b[j] ? t[(i + 1) * w + j + 1] + 1 : Math.max(t[(i + 1) * w + j], t[i * w + j + 1])
    const out = []
    const add = (op, ch) => { const l = out[out.length - 1]; if (l && l[0] == op) l[1] += ch; else out.push([op, ch]) }
    let i = 0, j = 0
    while (i < n || j < m) {
      if (i < n && j < m && a[i] == b[j]) { add(0, a[i]); i++; j++ }
      else if (j >= m || (i < n && t[(i + 1) * w + j] >= t[i * w + j + 1])) add(-1, a[i++])
      else add(1, b[j++])
    }
    return out
  }
  diff_match_patch.prototype.diff_cleanupSemantic = function() {}
}

function mergeState(mv) {
  const out = []
  const eds = [["edit", mv.editor()]]
  if (mv.leftOriginal()) eds.push(["left", mv.leftOriginal()])
  if (mv.rightOriginal()) eds.push(["right", mv.rightOriginal()])
  for (const [name, cm] of eds) {
    const lines = []
    cm.eachLine(l => { lines.push([l.bgClass, l.wrapClass, l.textClass].filter(x => x).join("+")) })
    const marks = cm.getAllMarks().map(m => { const r = m.find(); return (m.className || (m.replacedWith ? "W" : "?")) + "@" + (r ? posRange(r.from, r.to) : "-") })
    out.push(name + "[" + lines.join(",") + "] {" + marks.sort().join(",") + "}")
  }
  if (mv.right) out.push("R " + JSON.stringify(mv.rightChunks()))
  if (mv.left) out.push("L " + JSON.stringify(mv.leftChunks()))
  const wrap = mv.wrap
  out.push("copy " + wrap.querySelectorAll(".CodeMirror-merge-copy").length + "/" + wrap.querySelectorAll(".CodeMirror-merge-copy-reverse").length +
           " path " + wrap.querySelectorAll("path").length + " spacer " + wrap.querySelectorAll(".CodeMirror-merge-spacer").length)
  return out.join(" ; ")
}
function posRange(a, b) { return a.line + ":" + a.ch + "-" + b.line + ":" + b.ch }

const MERGE_ORIG = "one\ntwo\nthree\nfour\nfive\nsix\nseven\neight\nnine\nten\neleven\ntwelve"
const MERGE_EDIT = "one\ntwo!\nthree\nfive\nsix\nseven\nSEVEN and a half\neight\nnine\nten\neleven\ntwelve\nthirteen"

ADDON_CASES.merge_two_pane = async place => {
  const out = []
  const mv = CodeMirror.MergeView(place, {value: MERGE_EDIT, orig: MERGE_ORIG, mode: "text/plain", lineNumbers: true})
  out.push(mergeState(mv))
  const ed = mv.editor()
  ed.setCursor(0, 0)
  ed.execCommand("goNextDiff"); out.push(ed.getCursor().line)
  ed.execCommand("goNextDiff"); out.push(ed.getCursor().line)
  ed.execCommand("goNextDiff"); out.push(ed.getCursor().line)
  ed.execCommand("goPrevDiff"); out.push(ed.getCursor().line)
  let diffs = 0
  ed.on("updateDiff", d => { diffs++; out.push("diff " + JSON.stringify(d).length) })
  ed.replaceRange("TWO", {line: 1, ch: 0}, {line: 1, ch: 4})
  await addonSleep(350)
  out.push(mergeState(mv))
  // Revert the first chunk with its copy button
  const btn = mv.wrap.querySelector(".CodeMirror-merge-copy")
  btn.dispatchEvent(new MouseEvent("click", {bubbles: true}))
  await addonSleep(350)
  out.push(ed.getValue().split("\n").slice(0, 3).join("/"))
  mv.setShowDifferences(false)
  out.push(mergeState(mv))
  mv.setShowDifferences(true)
  out.push(mergeState(mv), diffs)
  out.push(typeof mv.right.orig.getValue, mv.right.type, mv.options.orig.length, mv.edit === ed)
  return out.join(" | ")
}

ADDON_CASES.merge_three_pane_align = async place => {
  const out = []
  const mv = CodeMirror.MergeView(place, {value: MERGE_EDIT, origLeft: MERGE_ORIG.replace("four\n", ""), orig: MERGE_ORIG,
    mode: "text/plain", connect: "align", allowEditingOriginals: true, revertButtons: true})
  out.push(mergeState(mv), mv.aligners.length)
  const h = [mv.editor(), mv.leftOriginal(), mv.rightOriginal()].map(cm => cm.getScrollInfo().height)
  out.push(h[0] == h[1] && h[1] == h[2])
  mv.rightOriginal().replaceRange("", {line: 0, ch: 0}, {line: 2, ch: 0})
  await addonSleep(350)
  out.push(mergeState(mv), mv.aligners.length)
  const rev = mv.wrap.querySelector(".CodeMirror-merge-copybuttons-right .CodeMirror-merge-copy-reverse")
  if (rev) { rev.dispatchEvent(new MouseEvent("click", {bubbles: true})); await addonSleep(350) }
  out.push(mv.rightOriginal().getValue().split("\n").slice(0, 3).join("/"))
  return out.join(" | ")
}

ADDON_CASES.merge_collapse = async place => {
  const out = []
  const calls = []
  const orig = Array.from({length: 30}, (_, i) => "line " + i).join("\n")
  const edit = orig.replace("line 3\n", "line three\n").replace("line 25", "line XXV")
  const mv = CodeMirror.MergeView(place, {value: edit, orig, mode: "text/plain", collapseIdentical: 3,
    onCollapse: (v, line, size, mark) => calls.push(line + "+" + size + ":" + typeof v.editor + ":" + typeof mark.clear)})
  out.push(calls.join(","), mergeState(mv))
  const w = mv.wrap.querySelector(".CodeMirror-merge-collapsed-widget")
  w.dispatchEvent(new MouseEvent("click", {bubbles: true}))
  out.push(mergeState(mv))
  return out.join(" | ")
}

ADDON_CASES.merge_revert_handler = async place => {
  const out = []
  const mv = CodeMirror.MergeView(place, {value: "a\nb\nc", orig: "a\nB\nc\nd", mode: "text/plain", ignoreWhitespace: true,
    chunkClassLocation: ["background", "gutter"],
    revertChunk: (v, from, fFrom, fTo, to, tFrom, tTo) => out.push("revert " + posRange(fFrom, fTo) + " " + posRange(tFrom, tTo) + " " + (from === v.rightOriginal()))})
  out.push(mergeState(mv))
  for (const b of mv.wrap.querySelectorAll(".CodeMirror-merge-copy")) b.dispatchEvent(new MouseEvent("click", {bubbles: true}))
  const d = mv.editor().getDoc()
  mv.editor().swapDoc(CodeMirror.Doc("a\nc\nd", "text/plain"))
  out.push(mergeState(mv))
  return out.join(" | ")
}
ADDON_UPSTREAM.push('addon/merge/merge.js')

// ---- tern ----
// A fake Tern server: logs what the glue sends and answers with canned data.
function fakeTern(log, answers) {
  window.tern = {Server: function(opts) {
    log.push("server " + Object.keys(opts).join(",") + " " + JSON.stringify(opts.plugins) + " async=" + opts.async + " defs=" + JSON.stringify(opts.defs))
    this.getFile = opts.getFile
    this.addFile = (name, text) => log.push("add " + name + " " + JSON.stringify(text))
    this.delFile = name => log.push("del " + name)
    this.request = (body, c) => {
      log.push("req " + JSON.stringify(body))
      const q = body.query
      if (!q) return c(null)
      const a = answers[q.type]
      const r = typeof a == "function" ? a(q) : a
      if (r && r.error) c(r.error)
      else c(null, r)
    }
  }}
}
function ternTips() {
  const tips = [...document.querySelectorAll(".CodeMirror-Tern-tooltip")]
  const s = tips.map(t => t.className + ":" + t.innerHTML).join(" / ")
  tips.forEach(t => t.remove())
  return s
}

ADDON_CASES.tern_basic = async place => {
  const out = [], log = []
  fakeTern(log, {
    type: q => q.preferFunction ? {type: "fn(a: number, b: {x: [string]}, ?) -> bool", exprName: "f", guess: true}
                                : {type: "number", doc: "A number", url: "http://example.com/x"},
    documentation: {type: "string", doc: "Some docs"},
    completions: q => ({start: {line: q.end.line, ch: q.end.ch - 1}, end: q.end, completions: [
      {name: "foo", type: "fn(a: number) -> string", doc: "Foo doc"}, {name: "bar", type: "number"},
      {name: "baz", type: "?", displayName: "Baz!"}, {name: "arr", type: "[string]"}, {name: "obj", type: "{}"}]}),
    definition: {file: "[doc]", start: {line: 0, ch: 4}, end: {line: 0, ch: 5}, context: "x = 1;", contextOffset: 0},
    refs: {refs: [{file: "[doc]", start: {line: 0, ch: 4}, end: {line: 0, ch: 5}}, {file: "other", start: {line: 0, ch: 0}, end: {line: 0, ch: 1}},
                  {file: "[doc]", start: {line: 3, ch: 0}, end: {line: 3, ch: 1}}]},
    rename: q => ({changes: [{file: "[doc]", start: {line: 0, ch: 4}, end: {line: 0, ch: 5}, text: q.newName},
                             {file: "[doc]", start: {line: 3, ch: 0}, end: {line: 3, ch: 1}, text: q.newName}, {file: "nope", start: {line: 0, ch: 0}, end: {line: 0, ch: 0}, text: "z"}]})
  })
  const cm = CodeMirror(place, {value: "var x = 1;\nfunction f(a, b) {}\nf(1, \nx + 1", mode: "javascript"})
  const opts = {defs: [{"!name": "d"}], plugins: {node: {}}, queryOptions: {type: {depth: 2}}}
  const ts = new CodeMirror.TernServer(opts)
  out.push(JSON.stringify(opts.plugins), typeof ts.getHint, ts.getHint.async, Object.keys(ts.docs).length)
  ts.request(cm, "type", (e, d) => out.push("cb " + e + " " + JSON.stringify(d)))
  out.push(Object.keys(ts.docs).join(","), JSON.stringify(ts.docs["[doc]"].changed), ts.docs["[doc]"].doc === cm.getDoc())
  cm.replaceRange("y", {line: 1, ch: 9}, {line: 1, ch: 10})
  await addonSleep(10)
  out.push(JSON.stringify(ts.docs["[doc]"].changed))
  cm.setSelection(CodeMirror.Pos(0, 4), CodeMirror.Pos(0, 5))
  ts.request(cm, {type: "type", fullDocs: true}, (e, d) => out.push("cb2 " + JSON.stringify(d)), {line: 0, ch: 2})
  // Argument hints
  cm.setCursor(2, 5)
  ts.updateArgHints(cm)
  out.push(ts.activeArgHints && ts.activeArgHints.className + ":" + ts.activeArgHints.innerHTML, JSON.stringify(ts.cachedArgHints && Object.assign({}, ts.cachedArgHints, {doc: !!ts.cachedArgHints.doc})))
  cm.setCursor(2, 2); ts.updateArgHints(cm)
  out.push(ts.activeArgHints && ts.activeArgHints.querySelector(".CodeMirror-Tern-farg-current") && ts.activeArgHints.querySelector(".CodeMirror-Tern-farg-current").textContent)
  await addonSleep(40)
  cm.setCursor(0, 0)
  out.push(ts.activeArgHints)
  // Completion
  cm.setCursor(3, 1)
  ts.complete(cm)
  await addonSleep(10)
  const ul = document.querySelector(".CodeMirror-hints")
  out.push(ul ? [...ul.children].map(li => li.textContent + "=" + li.className).join(",") : "none")
  out.push(ternTips())
  press(cm, [{key: "Down"}])
  out.push(ternTips())
  press(cm, [{key: "Enter"}])
  out.push(cm.getLine(3))
  // Type and docs tooltips
  cm.setCursor(0, 4)
  ts.showType(cm, null, () => out.push("shown"))
  out.push(ternTips())
  ts.showDocs(cm, {line: 0, ch: 1})
  out.push(ternTips())
  // Definitions
  cm.setCursor(3, 1)
  ts.jumpToDef(cm)
  out.push(sel(cm), JSON.stringify(ts.jumpStack))
  ts.jumpBack(cm)
  out.push(sel(cm), ts.jumpStack.length)
  cm.setCursor(3, 0); cm.replaceRange(" ", {line: 3, ch: 0}); cm.setCursor(3, 0)
  ts.jumpToDef(cm)
  out.push(dialogEnter(cm, "x"), sel(cm))
  // Refs and rename
  cm.setCursor(0, 4)
  ts.selectName(cm)
  out.push(sel(cm))
  cm.setCursor(0, 4)
  ts.rename(cm)
  out.push(dialogEnter(cm, "zz"), cm.getValue())
  cm.setCursor(2, 4)
  ts.rename(cm)
  out.push(ternTips())
  ts.hideDoc(cm)
  ts.delDoc("[doc]")
  out.push(Object.keys(ts.docs).length)
  ts.destroy()
  out.push(log.join("\n  "))
  return out.join(" | ")
}

ADDON_CASES.tern_options = async place => {
  const out = [], log = []
  fakeTern(log, {
    type: q => ({type: "fn() -> " + q.file}),
    definition: q => ({url: "about:blank#nope"}),
    documentation: {error: "boom"},
    completions: q => ({start: {line: 0, ch: 2}, end: {line: 0, ch: 2}, guess: true, completions: [{name: "k", type: "string", doc: "K"}]})
  })
  const lines = []
  for (let i = 0; i < 300; i++) lines.push(i % 40 == 5 ? "  function g" + i + "() {" : i % 40 == 30 ? "  }" : "    v" + i + ";")
  const cm = CodeMirror(place, {value: lines.join("\n"), mode: "javascript"})
  const cm2 = CodeMirror(place, {value: "a[\"\"]", mode: "javascript"})
  const ts = new CodeMirror.TernServer({
    fileFilter: (v, name, doc) => v.length + ":" + name + ":" + (doc === cm.getDoc() || doc === cm2.getDoc()),
    responseFilter: (doc, query, req, err, data) => { out.push("filter " + doc.name + " " + JSON.stringify(query) + " " + req.files.length); return data },
    showError: (c, msg) => out.push("error " + (c === cm || c === cm2) + " " + msg),
    completionTip: d => "tip:" + d.doc,
    typeTip: d => "TT " + d.type,
    getFile: (name, c) => { out.push("getFile " + name); c("text of " + name) },
    switchToDoc: (name, doc) => out.push("switch " + name)
  })
  ts.addDoc("main.js", cm.getDoc())
  ts.addDoc("two.js", cm2.getDoc())
  out.push(Object.keys(ts.docs).join(","))
  ts.server.getFile("main.js", t => out.push("gf " + t))
  ts.server.getFile("lib.js", t => out.push("gf " + t))
  cm.replaceRange("x", {line: 150, ch: 4})
  cm2.replaceRange("b", {line: 0, ch: 0})
  await addonSleep(10)
  cm.setCursor(150, 2)
  ts.request(cm, "type", (e, d) => out.push("cb " + JSON.stringify(d)))
  ts.showType(cm)
  out.push(ternTips())
  ts.showDocs(cm)
  ts.jumpToDef(cm)
  cm2.setCursor(0, 3)
  ts.complete(cm2)
  await addonSleep(10)
  const ul = document.querySelector(".CodeMirror-hints")
  out.push(ul ? [...ul.children].map(li => li.textContent + "=" + li.className).join(",") : "none", ternTips())
  press(cm2, [{key: "Enter"}])
  out.push(cm2.getValue())
  ts.delDoc(cm2)
  ts.delDoc(cm2.getDoc())
  ts.delDoc(42)
  out.push(Object.keys(ts.docs).join(","))
  out.push(log.map(l => l.length > 300 ? l.slice(0, 300) + "..." : l).join("\n  "))
  return out.join(" | ")
}
ADDON_UPSTREAM.push('addon/tern/tern.js')

// ---- continuecomment ----
ADDON_CASES.continuecomment = place => {
  const out = []
  const run = (opts, value, cursors, keys) => {
    const cm = CodeMirror(place, Object.assign({value, mode: "javascript", continueComments: true}, opts))
    cm.setSelections(cursors.map(([l, c]) => ({anchor: {line: l, ch: c}, head: {line: l, ch: c}})))
    for (const k of keys || [{key: "Enter"}]) {
      if (k == "Ctrl-J") cm.triggerOnKeyDown({type: "keydown", keyCode: 74, ctrlKey: true, target: cm.getInputField(), preventDefault() {}, stopPropagation() {}})
      else press(cm, [k])
    }
    const r = JSON.stringify(cm.getValue()) + "@" + sel(cm)
    cm.getWrapperElement().remove()
    return r
  }
  out.push(run({}, "/* foo", [[0, 6]]))
  out.push(run({}, "  /**\n   * bar", [[1, 8]]))
  out.push(run({}, "  /**\n   * bar", [[1, 5]]))
  out.push(run({}, "x = 1; /* foo", [[0, 13]]))
  out.push(run({indentWithTabs: true, tabSize: 4}, "\t\tx = 1; /* foo", [[0, 15]]))
  out.push(run({}, "x /* c */", [[0, 9]]))
  out.push(run({}, "// hello", [[0, 8]]))
  out.push(run({}, "// hello\n// next", [[0, 8]]))
  out.push(run({}, "  //   abc def", [[0, 10]]))
  out.push(run({}, "// x", [[0, 0]]))
  out.push(run({}, "x = 1; // tail", [[0, 14]]))
  out.push(run({}, "var a = 1", [[0, 3]]))
  out.push(run({continueComments: {continueLineComment: false}}, "// abc def", [[0, 5]]))
  out.push(run({continueComments: {continueLineComment: false}}, "/* abc", [[0, 6]]))
  out.push(run({continueComments: "Ctrl-J"}, "// abc def", [[0, 5]], ["Ctrl-J"]))
  out.push(run({continueComments: {key: "Ctrl-J"}}, "// abc def", [[0, 5]], [{key: "Enter"}]))
  out.push(run({}, "// a b\n// c d", [[0, 4], [1, 4]]))
  out.push(run({}, "// a b\nvar x", [[0, 4], [1, 4]]))
  out.push(run({mode: "python"}, "# comment here", [[0, 5]]))
  out.push(run({mode: "css"}, "/* css\n * more", [[1, 7]]))
  const cm = CodeMirror(place, {value: "// abc def", mode: "javascript", continueComments: true})
  cm.setOption("continueComments", false)
  cm.setCursor(0, 5); press(cm, [{key: "Enter"}]); out.push(JSON.stringify(cm.getValue()))
  cm.setOption("continueComments", "Enter")
  cm.setCursor(0, 5); press(cm, [{key: "Enter"}]); out.push(JSON.stringify(cm.getValue()))
  return out.join(" | ")
}
ADDON_UPSTREAM.push('mode/python/python.js', 'addon/comment/continuecomment.js')

// The highlighting pipeline with a JS-defined stateful mode, so that only the
// editor's machinery is compared: tokens and their states, line styles and
// classes as rendered, blank lines, a line over maxHighlightLength, opaque and
// additive overlays, an edit that changes later lines' state, and a mode change.
ADDON_CASES.highlight_pipeline = place => {
  CodeMirror.defineMode("addontest-hl", () => ({
    startState: () => ({depth: 0, inStr: false, blanks: 0}),
    copyState: s => ({depth: s.depth, inStr: s.inStr, blanks: s.blanks}),
    blankLine: s => { s.blanks++; return "line-blank" },
    token(stream, s) {
      if (s.inStr) {
        if (stream.skipTo('"')) { stream.next(); s.inStr = false } else stream.skipToEnd()
        return "string"
      }
      if (stream.eatSpace()) return null
      if (stream.match('"')) { s.inStr = true; return "string" }
      if (stream.match(/^begin\b/)) { s.depth++; return "keyword" }
      if (stream.match(/^end\b/)) { s.depth = Math.max(0, s.depth - 1); return "keyword" }
      if (stream.match(/^#cls\b/)) return "line-foo comment"
      if (stream.match(/^#bg\b/)) return "line-background-bar line-background-bar"
      if (stream.match(/^\d+/)) return "number"
      stream.match(/^\w+/) || stream.next()
      return "variable-" + Math.min(s.depth, 3)
    }
  }))
  const value = ["begin x 1", "  \"open", "  still\" y", "", "#cls z", "#bg w begin", "end end q",
    "aaaa bbbb cccc dddd eeee ffff gggg hhhh", "begin tail"].join("\n")
  const cm = CodeMirror(place, {value, mode: "addontest-hl", maxHighlightLength: 30})
  const out = []
  const tok = t => [t.start, t.end, t.string, t.type, t.state.depth, t.state.inStr]
  const dom = () => [...cm.getWrapperElement().querySelectorAll(".CodeMirror-code > div")].map(d => {
    const pre = d.querySelector("pre")
    return [d.className, pre.className, [...pre.querySelectorAll("span > span")].map(s => s.className + ":" + s.textContent).join(",")]
  })
  for (let l = 0; l < cm.lineCount(); l++) {
    out.push(["tokens", l, cm.getLineTokens(l).map(tok), cm.getLineTokens(l, true).length])
    const mid = Math.floor(cm.getLine(l).length / 2)
    out.push(["at", l, tok(cm.getTokenAt(CodeMirror.Pos(l, mid))), tok(cm.getTokenAt(CodeMirror.Pos(l, mid), true)),
      cm.getTokenTypeAt(CodeMirror.Pos(l, mid)), JSON.stringify(cm.getStateAfter(l))])
  }
  out.push(["dom", dom()])
  const opaque = {token(stream) { if (stream.match(/^[xyz]\b/)) return "ovl"; stream.next(); return null }}
  cm.addOverlay(opaque, {opaque: true})
  out.push(["opaque", dom(), cm.getTokenTypeAt(CodeMirror.Pos(0, 7)), cm.getLineTokens(0).map(tok)])
  cm.removeOverlay(opaque)
  cm.addOverlay({token(stream) { if (stream.match(/^\d/)) return "digit"; stream.next(); return null }})
  out.push(["additive", dom(), cm.getTokenTypeAt(CodeMirror.Pos(0, 8))])
  cm.replaceRange("begin ", CodeMirror.Pos(0, 0))
  cm.replaceRange("\"", CodeMirror.Pos(4, 0))
  for (let l = 0; l < cm.lineCount(); l++)
    out.push(["edited", l, cm.getLineTokens(l).map(tok), JSON.stringify(cm.getStateAfter(l, true))])
  out.push(["edited dom", dom()])
  cm.setOption("mode", "null")
  out.push(["null", cm.getLineTokens(1).map(t => [t.string, t.type]), dom().slice(0, 3)])
  cm.getWrapperElement().remove()
  return JSON.stringify(out)
}

// indentLine and indentSelection read their request by type: a number is a
// column offset, a name asks for that, null means "add" (indentSelection) or
// the smartIndent default (indentLine), and any other string, numeric or
// not, removes the indentation.
ADDON_CASES.indent_requests = place => {
  const cm = CodeMirror(place, {value: "function f() {\n  a\nb\n  \n}\n\tc", mode: "javascript", indentUnit: 2})
  const out = []
  const step = (label, f) => { f(); out.push([label, cm.getValue(), cm.listSelections().map(r => [r.head.line, r.head.ch])]) }
  step("number", () => cm.indentLine(1, 2))
  step("negative", () => cm.indentLine(1, -3))
  step("numeric string", () => cm.indentLine(1, "2"))
  step("other string", () => cm.indentLine(5, "2px"))
  step("NaN", () => { cm.indentLine(5, 3); cm.indentLine(5, NaN) })
  step("huge outdent", () => { cm.indentLine(5, 3); cm.indentLine(5, -1e21) })
  step("-Infinity", () => { cm.indentLine(5, 3); cm.indentLine(5, -Infinity) })
  step("boxed name", () => { cm.setSelection(CodeMirror.Pos(5, 0), CodeMirror.Pos(5, 1)); cm.indentSelection(new String("add")) })
  step("foreign boxed name", () => {
    const frame = document.createElement("iframe")
    place.appendChild(frame)
    cm.indentSelection(new frame.contentWindow.String("add"))
    frame.remove()
  })
  step("array name", () => cm.indentSelection(["add"]))
  step("huge outdent of a wide line", () => { cm.indentLine(5, 30000); cm.indentLine(5, -Infinity) })
  step("true", () => cm.indentLine(2, true))
  step("false", () => cm.indentLine(2, false))
  step("null smart", () => cm.indentLine(2))
  step("blank", () => cm.indentLine(3, "add"))
  step("blank aggressive", () => cm.indentLine(3, "add", true))
  step("prev", () => cm.indentLine(5, "prev"))
  step("cursor in indent", () => { cm.setCursor(1, 0); cm.indentLine(1, 0) })
  step("smart off", () => { cm.setOption("smartIndent", false); cm.indentLine(2) })
  step("tabs", () => { cm.setOption("indentWithTabs", true); cm.setOption("tabSize", 2); cm.indentLine(2, 3) })
  step("selection number", () => { cm.setSelection(CodeMirror.Pos(0, 0), CodeMirror.Pos(5, 1)); cm.indentSelection(2) })
  step("selection string", () => cm.indentSelection("2"))
  step("selection null", () => cm.indentSelection(null))
  step("selection smart", () => cm.indentSelection("smart"))
  cm.getWrapperElement().remove()
  return JSON.stringify(out)
}

// An empty electricChars defers to electricInput; a nonempty one decides on
// its own, even when the typed text matches electricInput.
ADDON_CASES.electric_chars_precedence = place => {
  const out = []
  for (const [name, chars] of [["addontest-electric-empty", ""], ["addontest-electric-q", "q"]]) {
    CodeMirror.defineMode(name, config => ({
      startState: () => ({depth: 0}),
      token(stream, state) {
        const ch = stream.next()
        if (ch == "{") state.depth++
        else if (ch == "}") state.depth = Math.max(0, state.depth - 1)
        return null
      },
      indent(state, textAfter) { return config.indentUnit * (state.depth - (/^\}/.test(textAfter) ? 1 : 0)) },
      electricChars: chars,
      electricInput: /^\s*\}$/
    }))
    const cm = CodeMirror(place, {value: "{\n  x\n      ", mode: name, indentUnit: 2, inputStyle: "contenteditable"})
    cm.setCursor(2, 6)
    const steps = []
    for (const k of ["}", {key: "Enter"}, "q"]) { press(cm, [k]); steps.push(cm.getValue()) }
    out.push([name, steps])
    cm.getWrapperElement().remove()
  }
  return JSON.stringify(out)
}

// isWordChar compares strings in JavaScript's code-unit order, so a string
// that starts below U+0080 but has a cased character is not a word.
ADDON_CASES.is_word_char_strings = () =>
  JSON.stringify(["a", "é", "-é", "é-", "ab", "\u0080", "\u0080a", "-", "日本", "ß", " ", ""].map(s => CodeMirror.isWordChar(s)))

// With showToken and annotateScrollbar, the token is escaped into a regexp
// for the scrollbar marks: one backslash per metacharacter. "axb" sits on
// lines of its own, so a pattern that let "." match anything would add marks.
ADDON_CASES.search_highlighter_escaped_token = async place => {
  const cm = CodeMirror(place, {value: "a.b x a.b\n" + "x\n".repeat(15) + "axb\n" + "x\n".repeat(15) + "a.b\n" + "x\n".repeat(15) + "axb"})
  cm.display.barWidth = 5
  cm.setOption("highlightSelectionMatches", {showToken: /[\w.]/, annotateScrollbar: true}); cm.focus()
  cm.setCursor(0, 1); await addonSleep(300)
  const marks = cm.getWrapperElement().querySelectorAll(".CodeMirror-selection-highlight-scrollbar").length
  const tokens = cm.getWrapperElement().querySelectorAll(".cm-matchhighlight").length
  cm.setOption("highlightSelectionMatches", false)
  return [marks, tokens].join(" | ")
}
