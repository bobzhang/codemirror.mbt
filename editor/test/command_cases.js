// Editing-command fixtures: key sequences, commands and typed text run on the
// port (native.html) and on upstream CodeMirror 5 (baseline.html), recording
// the document after every step. They pin the behaviour that the portable
// command layer (editor/commands) must keep, and the same fixtures are meant to
// be replayed headlessly on every backend.
//
// Every fixture uses the pcDefault key map (whatever the platform),
// contenteditable input (so typed text goes through applyTextInput), and a
// fixed monospace font and viewport.

const COMMAND_KEY_CODES = {Backspace: 8, Tab: 9, Enter: 13, Esc: 27, PageUp: 33, PageDown: 34, End: 35, Home: 36,
  Left: 37, Up: 38, Right: 39, Down: 40, Delete: 46}

// A step is one of:
//   "Ctrl-Shift-Left"        a key chord (modifiers spelled like CodeMirror key names)
//   {type: "abc"}            typed text, one UTF-16 unit per keypress
//   {cmd: "goDocEnd"}        a command, through execCommand (unknown names fail)
//   {moveH: [1, "codepoint"]}  cm.moveH(dir, unit)
//   {sel: [[al, ac, hl, hc], ...], primary}  set the selections
//   {mark: [fl, fc, tl, tc], options}        mark text
//   {keyMap: {...}}          add a key map (values: command names, false, or "pass")
//   {fallthrough: "emacsy"}  set the last added key map's fallthrough, after use
//   {setCommand: ["insertTab", "<T>"]}  override a command to insert text
//   "undo" / "redo"
// Returns, for a key chord, whether the editor prevented the browser's
// default action (a disabled binding stops lookup without preventing it).
function commandStep(cm, step) {
  if (step === "undo") return cm.undo()
  if (step === "redo") return cm.redo()
  if (typeof step == "string") {
    const parts = step.split("-"), name = parts.pop()
    const mods = new Set(parts)
    const keyCode = COMMAND_KEY_CODES[name] || name.toUpperCase().charCodeAt(0)
    const e = {type: "keydown", keyCode, target: cm.getInputField(), defaultPrevented: false,
      shiftKey: mods.has("Shift"), ctrlKey: mods.has("Ctrl"), altKey: mods.has("Alt"), metaKey: mods.has("Cmd"),
      preventDefault() { this.defaultPrevented = true }, stopPropagation() {}}
    cm.triggerOnKeyDown(e)
    return e.defaultPrevented
  }
  if (step.type !== undefined) {
    // One keypress per UTF-16 unit, so an astral character arrives whole.
    for (let i = 0; i < step.type.length; i++) {
      const code = step.type.charCodeAt(i)
      const e = {type: "keypress", charCode: code, keyCode: code, target: cm.getInputField(),
        preventDefault() { this.defaultPrevented = true }, stopPropagation() {}}
      cm.triggerOnKeyPress(e)
    }
    return
  }
  if (step.cmd) {
    if (typeof CodeMirror.commands[step.cmd] != "function") throw new Error("unknown command " + step.cmd)
    return cm.execCommand(step.cmd)
  }
  if (step.moveH) return cm.moveH(step.moveH[0], step.moveH[1])
  if (step.sel) {
    const ranges = step.sel.map(([al, ac, hl, hc]) => ({anchor: CodeMirror.Pos(al, ac), head: CodeMirror.Pos(hl, hc)}))
    return cm.setSelections(ranges, step.primary || 0)
  }
  if (step.mark) {
    const [fl, fc, tl, tc] = step.mark
    return cm.markText(CodeMirror.Pos(fl, fc), CodeMirror.Pos(tl, tc), step.options || {})
  }
  if (step.fallthrough !== undefined) {
    cm._lastKeyMap.fallthrough = step.fallthrough
    return
  }
  if (step.setCommand) {
    const [name, text] = step.setCommand
    if (!(name in cm._savedCommands)) cm._savedCommands[name] = CodeMirror.commands[name]
    CodeMirror.commands[name] = cm => cm.replaceSelection(text)
    return
  }
  if (step.keyMap) {
    const map = {}
    for (const k in step.keyMap) {
      const v = step.keyMap[k]
      map[k] = v === "pass" ? () => CodeMirror.Pass : v
    }
    // Multi-stroke bindings need normalizing, as upstream documents.
    cm._lastKeyMap = CodeMirror.normalizeKeyMap(map)
    return cm.addKeyMap(cm._lastKeyMap)
  }
  throw new Error("unknown step " + JSON.stringify(step))
}

// Upstream's code-point motion stores the number -dir as a position's
// sticky side instead of "before"/"after"; nothing distinguishes it from no
// sticky side, so other values are recorded as null.
const stickySide = s => s == "before" || s == "after" ? s : null

function commandState(cm, prevented) {
  const ranges = cm.listSelections()
  const state = {
    value: cm.getValue(),
    sel: ranges.map(r => [r.anchor.line, r.anchor.ch, stickySide(r.anchor.sticky), r.head.line, r.head.ch, stickySide(r.head.sticky)]),
    primary: cm.getDoc().sel.primIndex,
    history: [cm.historySize().undo, cm.historySize().redo],
  }
  if (prevented !== undefined) state.prevented = prevented
  return state
}

// An editor for a fixture: plain text unless the fixture names a mode
// available on every backend (so the transcripts can be replayed
// headlessly), a fixed monospace font and viewport.
function commandEditor(place, fixture) {
  const cm = CodeMirror(place, Object.assign({value: fixture.value, mode: "text/plain", keyMap: "pcDefault",
    inputStyle: "contenteditable", indentUnit: 2, tabSize: 4}, fixture.options || {}))
  const wrapper = cm.getWrapperElement()
  wrapper.style.fontFamily = "monospace"
  wrapper.style.fontSize = "14px"
  wrapper.style.lineHeight = "20px"
  wrapper.style.width = "400px"
  cm.setSize(400, fixture.height || 300)
  cm.refresh()
  return cm
}

// The layout a headless replay needs to reproduce: the width of a character,
// the height of a line, and the page size vertical page motion uses.
window.commandMetrics = (place, fixture) => {
  const cm = commandEditor(place, fixture)
  const metrics = {charWidth: cm.defaultCharWidth(), lineHeight: cm.defaultTextHeight(),
    pageHeight: Math.min(cm.getWrapperElement().clientHeight, window.innerHeight || document.documentElement.clientHeight)}
  cm.getWrapperElement().remove()
  return metrics
}

function commandCase(fixture) {
  return place => {
    const cm = commandEditor(place, fixture)
    const wrapper = cm.getWrapperElement()
    cm._savedCommands = {}
    const out = []
    try {
      if (fixture.setup) for (const s of fixture.setup) commandStep(cm, s)
      out.push(commandState(cm))
      for (const step of fixture.steps) {
        const prevented = commandStep(cm, step)
        out.push(commandState(cm, typeof step == "string" && step != "undo" && step != "redo" ? prevented : undefined))
      }
    } finally {
      // Commands are shared by every editor: restore any the fixture replaced.
      for (const name in cm._savedCommands) CodeMirror.commands[name] = cm._savedCommands[name]
      wrapper.remove()
    }
    return JSON.stringify(out)
  }
}

window.COMMAND_FIXTURES = {
  // findPosH by character, word and group, with punctuation, astral
  // characters and line boundaries; Shift extends.
  horizontal_motion: {
    value: "foo.bar(baz) 😀x\n  qux_quux = 1;\n",
    setup: [{sel: [[0, 0, 0, 0]]}],
    steps: ["Right", "Ctrl-Right", "Ctrl-Right", "Ctrl-Right", "Ctrl-Right", "Ctrl-Right", "Ctrl-Right",
      "Right", "Right", "Ctrl-Left", "Ctrl-Left", "Shift-Ctrl-Left", "Shift-Right", "Left",
      {cmd: "goWordRight"}, {cmd: "goWordRight"}, {cmd: "goWordLeft"}, {cmd: "goCharRight"},
      {sel: [[0, 13, 0, 13]]}, {moveH: [1, "codepoint"]}, {moveH: [-1, "codepoint"]}, {moveH: [1, "char"]}, "End", "Right", "Home", "Left", "Ctrl-End", "Ctrl-Home"],
  },
  // Deleting by character and group, with a selection and across lines.
  horizontal_delete: {
    value: "alpha beta.gamma\n\tdelta 😀 eps",
    setup: [{sel: [[0, 11, 0, 11]]}],
    steps: ["Backspace", "Ctrl-Backspace", "Delete", "Ctrl-Delete", {sel: [[1, 1, 1, 4]]}, "Backspace",
      {sel: [[0, 0, 0, 0]]}, "End", "Delete", "Ctrl-Backspace", "Backspace", "End", "Backspace", "Backspace",
      "undo", "undo", "redo"],
  },
  // Vertical motion keeps the goal column across a short line, also with
  // several cursors; document start and end.
  vertical_motion: {
    value: "a long first line here\nshort\nanother long line here\n\tx\nend",
    setup: [{sel: [[0, 18, 0, 18]]}],
    steps: ["Down", "Down", "Down", "Up", "Up", "Shift-Down", "Shift-Down", "Down", "Ctrl-Home", "Down",
      {sel: [[0, 3, 0, 3], [2, 15, 2, 15]], primary: 1}, "Down", "Down", "Up", "Up", "Ctrl-End", "Up"],
  },
  // Page motion in a small viewport.
  page_motion: {
    value: Array.from({length: 40}, (_, i) => "line " + i).join("\n"),
    height: 100,
    setup: [{sel: [[0, 2, 0, 2]]}],
    steps: ["PageDown", "PageDown", "PageUp", "Shift-PageDown", "PageUp", "Ctrl-End", "PageUp"],
  },
  // Home and End: smart line start with indentation.
  line_start_end: {
    value: "    indented text\nplain\n\t\ttabbed",
    setup: [{sel: [[0, 10, 0, 10]]}],
    steps: ["Home", "Home", "Home", "End", "Shift-Home", "Down", "Home", "End", "Down", "Home", "Home"],
  },
  // Typing, Enter (newlineAndIndent), Tab and Shift-Tab, and undo grouping:
  // typed text merges, cursor motion splits history.
  editing_and_history: {
    value: "func f() {\n  return 1\n}",
    options: {mode: "text/x-go"},
    setup: [{sel: [[0, 14, 0, 14]]}],
    steps: ["Enter", {type: "let x"}, {type: " = 2"}, "Left", {type: "y"}, "undo", "undo", "redo",
      "End", "Enter", {type: "z"}, "Tab", {sel: [[1, 0, 2, 5]]}, "Tab", "Shift-Tab", "Shift-Tab", "undo", "redo"],
  },
  // Several cursors: typing, deleting and newlines at each, in reverse order.
  multi_cursor_editing: {
    value: "one\ntwo\nthree",
    setup: [{sel: [[0, 3, 0, 3], [1, 0, 1, 0], [2, 2, 2, 2]], primary: 1}],
    steps: [{type: "X"}, "Backspace", "Backspace", "Enter", {type: "ab😀"}, "Ctrl-Backspace", "undo", "undo", "redo",
      "Shift-Right", {type: "Q"}],
  },
  // An atomic mark is skipped as a unit by motion and deleted whole.
  atomic_marker: {
    value: "aaa[bbb]ccc\nnext",
    setup: [{mark: [0, 3, 0, 8], options: {atomic: true}}, {sel: [[0, 2, 0, 2]]}],
    steps: ["Right", "Right", "Left", "Left", "Shift-Right", "Shift-Right", "Right", "End", "Backspace",
      "Backspace", "Backspace", "Backspace", "undo"],
  },
  // A read-only editor moves but does not edit.
  read_only: {
    value: "fixed text\nline two",
    options: {readOnly: true},
    setup: [{sel: [[0, 5, 0, 5]]}],
    steps: [{type: "x"}, "Backspace", "Enter", "Ctrl-Right", "Down", "Shift-End",
      // Rejected input keeps Shift held: the next motion still extends.
      "Shift-Left", {type: "y"}, {cmd: "goCharLeft"}],
  },
  // Commands and key maps changed after use: an overridden insertTab is what
  // Tab (defaultTab) runs, and an added key map's new fallthrough applies.
  live_changes: {
    value: "ab\ncd",
    setup: [{sel: [[0, 0, 0, 0]]}, {keyMap: {"Ctrl-L": "goLineEnd"}}],
    steps: ["Tab", {setCommand: ["insertTab", "<T>"]}, "Tab", "Ctrl-L", "Ctrl-E", {fallthrough: "emacsy"}, "Ctrl-A",
      "Ctrl-E", "Ctrl-N"],
  },
  // Added key maps: a binding, a disabled key, a Pass that falls through,
  // and a two-key sequence.
  key_maps: {
    value: "abc def\nghi",
    setup: [{sel: [[0, 0, 0, 0]]}, {keyMap: {"Ctrl-L": "goLineEnd", "Ctrl-Right": false, "Ctrl-Left": "pass",
      "Ctrl-K Ctrl-D": "goDocEnd"}}],
    steps: ["Ctrl-L", "Ctrl-Left", "Ctrl-Right", "Ctrl-K", "Ctrl-D", "Ctrl-Home", "Ctrl-K", "Right"],
  },
}

// Upstream needs the Go mode script for the editing fixture.
ADDON_UPSTREAM.push('mode/go/go.js')

for (const name in COMMAND_FIXTURES)
  ADDON_CASES["command_" + name] = commandCase(COMMAND_FIXTURES[name])
