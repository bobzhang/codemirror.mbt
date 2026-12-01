// Phase A step 7 (HANDOFF.md): keep the document code in editor/core free of
// editor and browser dependencies, so it can move to editor/model.
//
// Every production file in editor/core is classified as document code, a
// backend adapter (allowed to use JavaScript), or editor code. Document files
// must not mention editor or browser identifiers in code (comments and string
// literals are ignored). The remaining known uses are listed in ALLOWED with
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

// Identifiers document code must not use (as whole words, in code).
const FORBIDDEN = {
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
  "@js": /@js\b/g,
  "@mode": /@mode\b/g,
  ".cm": /\.cm\b/g,
  'extern "js"': /\bextern\s+"js"/g,
}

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

// Blank out comments and string literals, keeping line structure.
function codeOnly(src) {
  let out = ""
  for (const line of src.split("\n")) {
    // Multiline string lines (#| raw, $| interpolated) are string content.
    if (/^\s*[#$]\|/.test(line)) { out += "\n"; continue }
    let i = 0, code = ""
    while (i < line.length) {
      const c = line[i]
      if (c === "/" && line[i + 1] === "/") break
      if (c === '"' || c === "'") {
        let j = i + 1
        while (j < line.length && line[j] !== c) j += line[j] === "\\" ? 2 : 1
        code += " "
        i = j + 1
        continue
      }
      code += c
      i++
    }
    out += code + "\n"
  }
  return out
}

const problems = []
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

for (const f of DOCUMENT) {
  if (!present.includes(f)) continue
  const code = codeOnly(fs.readFileSync(path.join(core, f), "utf8"))
  const allowed = ALLOWED[f] || {}
  for (const [name, re] of Object.entries(FORBIDDEN)) {
    const count = (code.match(re) || []).length
    const limit = allowed[name] || 0
    if (count > limit) problems.push(`${f}: ${count} use(s) of ${name}, ${limit} allowed`)
    else if (count < limit) problems.push(`${f}: ${count} use(s) of ${name}, but ${limit} allowed; lower the allowance`)
  }
}

if (problems.length) {
  console.log("Document-code boundary check failed:")
  for (const p of problems) console.log("  " + p)
  process.exit(1)
}
console.log(`Document-code boundary OK: ${DOCUMENT.length} document files, ${Object.keys(ADAPTERS).length} adapters, ${EDITOR.length} editor files.`)
