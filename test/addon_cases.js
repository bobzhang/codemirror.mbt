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

window.runAddonCases = function(names) {
  const out = []
  for (const name of names || Object.keys(ADDON_CASES)) {
    const place = document.createElement("div")
    document.body.appendChild(place)
    try { out.push(name + ": " + ADDON_CASES[name](place)) }
    catch (e) { out.push(name + ": ERROR " + e.message) }
    place.remove()
  }
  return out.join("\n")
}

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
