// Record CodeMirror 5's code folding on every golden sample
// (portable/golden/corpus) and write it as
// portable/golden/fold_cm5_data_test.mbt. The portable fold finders
// (bobzhang/codemirror-lang/syntax/fold/cm5) are measured against these
// frozen answers.
//
// Upstream CodeMirror 5 (pinned in .repos/codemirror5), with its fold addon,
// is the reference. The one exception is MoonBit, which upstream lacks: it is
// recorded from this project's own mode and fold addon, through the editor
// bundle (test/native.html), and only its folds are kept.
//
// For each line, at its start, middle and end, the recorder asks each
// finder the port has (`CodeMirror.fold.brace`, ...) that applies (one
// upstream's getHelpers finds somewhere in the sample) and keeps the
// ranges found. (`auto` tries the mode's helpers in turn, so its answers follow
// from these and the helpers recorded for the mode; MoonBit records `auto`
// itself, from the port.) It also records what the finders read of the editor, so the
// test can replay them exactly whatever tokenizer it has:
//   - getTokenTypeAt and getTokenAt, at each position a finder asked;
//   - getModeAt, at each position a finder asked and each position the
//     finders were asked at: the mode's name, helper type, `fold` property
//     and block comment delimiters, and the fold helpers getHelpers finds
//     for it.
//
// Run from the repository root (needs .repos/codemirror5 and Playwright):
//   node test/gen_fold_fixtures.mjs
import { execFileSync } from "node:child_process"
import { writeFileSync } from "node:fs"
import { fingerprint, pinnedRevision, readCorpus, specs, upstreamModeScripts, withPages } from "./golden_upstream.mjs"

const pinned = pinnedRevision()
const corpus = readCorpus()

// The finders the port has, in the order they are recorded.
const finders = ["brace", "brace-paren", "import", "include", "comment", "indent", "markdown"]

// Runs in the page: what CodeMirror 5 folds in one sample.
function record([spec, expect, text, portable, facts]) {
  const CM = window.CodeMirror
  const place = document.createElement("div")
  document.body.appendChild(place)
  const cm = CM(place, { value: text, mode: spec, tabSize: 4, indentUnit: 2 })
  const name = cm.getMode().name
  if (name != expect) throw new Error(`${JSON.stringify(spec)} resolved to ${name}, not ${expect}`)
  const key = p => `${p.line}:${p.ch}`
  const styles = new Map(), tokens = new Map(), modeAt = new Map(), modes = []
  const helperName = f => Object.keys(CM.fold).find(n => CM.fold[n] === f && n != "auto" && n != "combine")
  const modeIndex = (mode, pos) => {
    const fold = mode.fold
    const entry = JSON.stringify([
      // (An inner mode can be nameless.)
      String(mode.name ?? ""),
      mode.helperType || null,
      typeof fold == "string" ? [fold] : Array.isArray(fold) ? fold.filter(n => typeof n == "string") : null,
      mode.blockCommentStart && mode.blockCommentEnd ? [mode.blockCommentStart, mode.blockCommentEnd] : null,
      cm.getHelpers(pos, "fold").map(helperName),
    ])
    let i = modes.indexOf(entry)
    if (i < 0) { i = modes.length; modes.push(entry) }
    return i
  }
  // The finders that apply: the helpers upstream finds anywhere in the
  // sample (from each line's start, middle and end).
  const applicable = new Set()
  for (let line = 0; line < cm.lineCount(); line++) {
    const len = cm.getLine(line).length
    for (const ch of [0, len >> 1, len])
      for (const f of cm.getHelpers(CM.Pos(line, ch), "fold")) applicable.add(helperName(f))
  }
  const finders = portable.filter(f => f == "auto" || applicable.has(f))
  if (facts) {
    // Record what the finders read, but not what CodeMirror reads itself
    // (getModeAt asks getTokenAt).
    let depth = 0
    const wrap = (method, keep) => {
      const original = cm[method].bind(cm)
      cm[method] = (pos, ...rest) => {
        depth++
        try {
          const answer = original(pos, ...rest)
          if (depth == 1) keep(pos, answer)
          return answer
        } finally { depth-- }
      }
    }
    wrap("getTokenTypeAt", (pos, type) => styles.set(key(pos), type || null))
    wrap("getTokenAt", (pos, t) => tokens.set(key(pos), [t.start, t.end, t.type || null]))
    wrap("getModeAt", (pos, mode) => modeAt.set(key(pos), modeIndex(mode, pos)))
  }
  // A finder's ranges on a line: one row when it found the same range at
  // every position asked, else one row per position where it found one.
  const folds = []
  const sampled = new Set()
  for (let line = 0; line < cm.lineCount(); line++) {
    const len = cm.getLine(line).length
    const columns = [...new Set([0, len >> 1, len])]
    for (const ch of columns) sampled.add(key(CM.Pos(line, ch)))
    // The mode at each position asked, for `auto`'s helpers there.
    if (facts) for (const ch of columns) cm.getModeAt(CM.Pos(line, ch))
    for (const finder of finders) {
      const found = columns.map(ch => {
        const r = CM.fold[finder](cm, CM.Pos(line, ch))
        return r ? `${key(r.from)}-${key(r.to)}` : null
      })
      if (found.every(r => r !== null && r == found[0])) folds.push(`${finder} ${line} ${found[0]}`)
      else columns.forEach((ch, i) => { if (found[i] !== null) folds.push(`${finder} ${line}:${ch} ${found[i]}`) })
    }
  }
  place.remove()
  // The most common mode is the default; only the others are listed.
  const counts = modes.map((_, i) => [...modeAt.values()].filter(m => m == i).length)
  const common = counts.indexOf(Math.max(...counts))
  return {
    mode: name,
    finders,
    folds,
    modes: modes.map(JSON.parse),
    common,
    // Every answer off the sampled columns is listed, so that replaying can
    // tell a position upstream was asked at from one it never was.
    modeAt: [...modeAt].filter(([k, m]) => m != common || !sampled.has(k)).map(([k, m]) => `${k} ${m}`),
    styles: [...styles].map(([k, s]) => s === null ? k : `${k} ${s}`),
    tokens: [...tokens].map(([k, [start, end, type]]) => `${k} ${start} ${end}` + (type === null ? "" : ` ${type}`)),
  }
}

const upstreamScripts = [
  ...upstreamModeScripts,
  "addon/fold/foldcode.js", "addon/fold/brace-fold.js", "addon/fold/comment-fold.js",
  "addon/fold/indent-fold.js", "addon/fold/markdown-fold.js", "addon/fold/xml-fold.js",
]
const results = new Map()
await withPages(upstreamScripts, async (source, page) => {
  for (const [name, text] of corpus) {
    const [spec, expect, from = "upstream"] = specs[name]
    if (from != source) continue
    const port = source == "port"
    results.set(name, await page.evaluate(record, [spec, expect, text, port ? [...finders, "auto"] : finders, !port]))
  }
})

const str = s => JSON.stringify(s)
const strs = a => `[${a.map(str).join(", ")}]`
const opt = (v, f) => v === null ? "None" : `Some(${f(v)})`
let mbt = `// Generated by test/gen_fold_fixtures.mjs: CodeMirror 5's code folding of
// every golden sample, from upstream CodeMirror 5 at
// ${pinned}.
// Do not edit by hand; rerun the generator.
// See fold_cm5_test.mbt for what the rows mean.

///|
let cm5_folds : Array[Cm5Folds] = [
`
for (const [name, text] of corpus) {
  const [spec, , from = "upstream"] = specs[name]
  const r = results.get(name)
  const mode = ([name, helperType, fold, comment, helpers]) => `{
        name: ${str(name)},
        helper_type: ${opt(helperType, str)},
        fold: ${opt(fold, strs)},
        block_comment: ${opt(comment, ([s, e]) => `(${str(s)}, ${str(e)})`)},
        helpers: ${strs(helpers)},
      }`
  mbt += `  {
    language: ${str(name)},
    fingerprint: ${fingerprint(text)},
    spec: ${str(typeof spec == "string" ? spec : JSON.stringify(spec))},
    mode: ${str(r.mode)},
    source: ${from == "port" ? "Port" : "Upstream"},
    finders: ${strs(r.finders)},
    folds: ${strs(r.folds)},
    modes: [${r.modes.map(mode).join(", ")}],
    common_mode: ${r.common < 0 ? 0 : r.common},
    mode_at: ${strs(r.modeAt)},
    styles: ${strs(r.styles)},
    tokens: ${strs(r.tokens)},
  },
`
}
mbt += "]\n"
const out = "portable/golden/fold_cm5_data_test.mbt"
writeFileSync(out, mbt)
execFileSync("moon", ["fmt", out], { stdio: "inherit" })
const count = key => [...results.values()].reduce((n, r) => n + r[key].length, 0)
console.log(`recorded ${results.size} languages: ${count("folds")} folds, ${count("styles")} styles, ${count("tokens")} tokens`)
