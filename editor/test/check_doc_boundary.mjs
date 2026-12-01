// Phase A step 7 (HANDOFF.md): keep the document code in editor/core free of
// editor and browser dependencies, so it can move to editor/model.
//
// Every production file in editor/core is classified as document code, a
// backend adapter (allowed to use JavaScript), or editor code. Document files
// must not mention editor or browser identifiers in code, and adapters must
// not mention editor ones. Comments and string text are ignored, but the
// expressions in `\{...}` interpolations and `extern "js"` tags are checked,
// as are full package paths. The checker runs a self-test of samples first. The remaining known uses are listed in ALLOWED with
// exact counts: a new use fails, and so does removing one without updating
// the list, so the allowances only shrink.
//
// Run: node editor/test/check_doc_boundary.mjs

import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"

const core = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "core")

// Document code: moves to editor/model in Phase B.
const DOCUMENT = [
  "bidi.mbt", "change_measurement.mbt", "changes.mbt", "chunk.mbt", "doc.mbt",
  "doc_events.mbt", "doc_host.mbt", "doc_introspect.mbt", "doc_types.mbt",
  "doc_util.mbt", "document_data.mbt", "history.mbt", "line.mbt",
  "line_utils.mbt", "line_widget.mbt", "mark_text.mbt", "pos.mbt",
  "selection.mbt", "selection_updates.mbt", "spans.mbt",
]

// Backend adapters: JavaScript implementations the document code calls. They
// become per-backend files when the code moves.
const ADAPTERS = {
  "text_ops.mbt": "native JS string splitting, with portable twins",
  "view_node.mbt": "the DOM node handle and widget wrapper",
  "doc_backend.mbt": "line-class regexps and the zero-delay timer, with portable twins",
}

// Editor code: stays in core.
const EDITOR = [
  "browser.mbt", "commands.mbt", "contenteditable_input.mbt", "doc_host_editor.mbt",
  "dom_util.mbt", "drop_events.mbt", "editor.mbt", "editor_doc_methods.mbt",
  "editor_document.mbt", "events.mbt", "feature_detection.mbt", "focus.mbt",
  "gutters.mbt", "highlight.mbt", "highlight_worker.mbt", "indent.mbt",
  "input_common.mbt", "introspect.mbt", "key_events.mbt", "keymap.mbt",
  "line_render.mbt", "measure.mbt", "methods.mbt", "misc.mbt",
  "mouse_events.mbt", "movement.mbt", "operations.mbt", "options.mbt",
  "scroll_events.mbt", "scrollbars.mbt", "scrolling.mbt", "selection_draw.mbt",
  "textarea_input.mbt", "types.mbt", "update_display.mbt", "update_line.mbt",
  "update_lines.mbt", "view_tracking.mbt",
]

// Package aliases, read from core's moon.pkg so a renamed import is still
// caught. A package can also be named by its full path (`@bobzhang/codemirror/js`).
function aliasOf(pkgPath) {
  const pkg = fs.readFileSync(path.join(core, "moon.pkg"), "utf8")
  const m = pkg.match(new RegExp('"' + pkgPath.replace(/\//g, "\\/") + '"(?:\\s+@(\\w+))?'))
  if (!m) return null
  return m[1] || pkgPath.split("/").pop()
}
function packageRef(pkgPath) {
  const names = [pkgPath.replace(/\//g, "\\/")]
  const alias = aliasOf(pkgPath)
  if (alias) names.push(alias)
  return new RegExp("@(?:" + names.join("|") + ")\\b", "g")
}

// Identifiers document code must not use (as whole words, in code). Editor
// types stay in core; the JS and mode packages are JavaScript-only.
const EDITOR_TOKENS = {
  "Editor": /\bEditor\b/g,
  "EditorState": /\bEditorState\b/g,
  "Display": /\bDisplay\b/g,
  "DisplayUpdate": /\bDisplayUpdate\b/g,
  "Options": /\bOptions\b/g,
  "Operation": /\bOperation\b/g,
  "OpGroup": /\bOpGroup\b/g,
  "LineView": /\bLineView\b/g,
  "EvArg": /\bEvArg\b/g,
  "Handler": /\bHandler\b/g,
  ".cm": /\.cm\b/g,
  "@mode": packageRef("bobzhang/codemirror/mode"),
}
const JS_TOKENS = {
  "@js": packageRef("bobzhang/codemirror/js"),
  'extern "js"': /\bextern\s+"js"/g,
}
// Document files may use neither; adapters may use JavaScript but not editor
// types, since they move with the document code.
const FORBIDDEN_DOCUMENT = { ...EDITOR_TOKENS, ...JS_TOKENS }
const FORBIDDEN_ADAPTER = EDITOR_TOKENS

// Known uses, with exact counts and the plan that removes them.
const ALLOWED = {
  "doc.mbt": { "@mode": 8 },
  "line.mbt": { "@mode": 1 },
  "doc_types.mbt": { "@mode": 3, "Editor": 1 },
  "doc_host.mbt": { ".cm": 1 },
}
// Why: `@mode` is the mode dependency (Doc.mode, Doc.mode_option,
// Line.state_after) to decide before Phase B. `Editor` is the `Doc.cm` field
// and `.cm` is `Doc::host` reading it; both become a stored host plus a
// core-side editor lookup when Doc moves.

// The code in a string literal starting at `i` (just after the opening
// quote): the expressions of its `\{...}` interpolations. Returns the code and
// the index after the closing quote (or the end of the line).
function interpolations(line, i, quote) {
  let code = ""
  while (i < line.length && line[i] !== quote) {
    if (line[i] === "\\" && line[i + 1] === "{") {
      let depth = 1, j = i + 2
      while (j < line.length && depth > 0) {
        if (line[j] === "{") depth++
        else if (line[j] === "}") depth--
        if (depth > 0) code += line[j]
        j++
      }
      code += " "
      i = j
    } else {
      i += line[i] === "\\" ? 2 : 1
    }
  }
  return [code, i + 1]
}

// Keep only code: drop comments and string text, but keep the expressions in
// `\{...}` interpolations and the backend tag of `extern "js"`.
function codeOnly(src) {
  let out = ""
  for (const line of src.split("\n")) {
    // #| raw string lines have no code; $| lines can interpolate.
    if (/^\s*#\|/.test(line)) { out += "\n"; continue }
    const dollar = line.match(/^(\s*)\$\|/)
    if (dollar) {
      out += interpolations(line + "\n", dollar[0].length, "\n")[0] + "\n"
      continue
    }
    let i = 0, code = ""
    while (i < line.length) {
      const c = line[i]
      if (c === "/" && line[i + 1] === "/") break
      if (c === '"' && /\bextern\s*$/.test(code)) {
        const close = line.indexOf('"', i + 1)
        code += line.slice(i, close + 1)
        i = close + 1
        continue
      }
      if (c === '"' || c === "'") {
        const [inner, next] = interpolations(line, i + 1, c)
        code += " " + inner + " "
        i = next
        continue
      }
      code += c
      i++
    }
    out += code + "\n"
  }
  return out
}

function count(code, re) {
  return (code.match(re) || []).length
}

// The checker checks itself first: each sample must give these counts.
const SELF_TEST = [
  ['fn f(cm : Editor) -> Unit { () }', "Editor", 1],
  ['// an Editor in a comment\nlet s = "Editor @js .cm"', "Editor", 0],
  ['let s = "Editor @js .cm"', "@js", 0],
  ['extern "js" fn now() -> Double = "() => Date.now()"', 'extern "js"', 1],
  ['let s = "time: \\{@js.now()}"', "@js", 1],
  ['let s =\n  $|time: \\{@js.now()}\n  #|raw \\{@js.now()}', "@js", 1],
  ['let t = @bobzhang/codemirror/js.now()', "@js", 1],
  ['fn g(h : DocHandler) -> Unit { () }', "Handler", 0],
]

const problems = []
for (const [sample, name, expected] of SELF_TEST) {
  const got = count(codeOnly(sample), FORBIDDEN_DOCUMENT[name])
  if (got !== expected) problems.push(`self-test: ${JSON.stringify(sample)} has ${got} use(s) of ${name}, expected ${expected}`)
}
const isProduction = f => f.endsWith(".mbt") && !f.endsWith("_test.mbt") && !f.endsWith("_wbtest.mbt")
const present = fs.readdirSync(core).filter(isProduction).sort()
const classified = [...DOCUMENT, ...Object.keys(ADAPTERS), ...EDITOR]
const seen = new Set()
for (const f of classified) {
  if (seen.has(f)) problems.push(`${f} is classified twice`)
  seen.add(f)
  if (!present.includes(f)) problems.push(`${f} is listed but does not exist`)
}
for (const f of present) {
  if (!seen.has(f)) problems.push(`${f} is not classified as document, adapter or editor code`)
}

const scans = [
  ...DOCUMENT.map(f => [f, FORBIDDEN_DOCUMENT]),
  ...Object.keys(ADAPTERS).map(f => [f, FORBIDDEN_ADAPTER]),
]
for (const [f, forbidden] of scans) {
  if (!present.includes(f)) continue
  const code = codeOnly(fs.readFileSync(path.join(core, f), "utf8"))
  const allowed = ALLOWED[f] || {}
  for (const [name, re] of Object.entries(forbidden)) {
    const n = count(code, re)
    const limit = allowed[name] || 0
    if (n > limit) problems.push(`${f}: ${n} use(s) of ${name}, ${limit} allowed`)
    else if (n < limit) problems.push(`${f}: ${n} use(s) of ${name}, but ${limit} allowed; lower the allowance`)
  }
}

if (problems.length) {
  console.log("Document-code boundary check failed:")
  for (const p of problems) console.log("  " + p)
  process.exit(1)
}
console.log(`Document-code boundary OK: ${DOCUMENT.length} document files, ${Object.keys(ADAPTERS).length} adapters, ${EDITOR.length} editor files.`)
