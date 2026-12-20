// Print CodeMirror 5's indentation rows for a sample, from the upstream
// modes pinned in .repos/codemirror5, without a browser:
//
//   node editor/test/cm5_indent_rows.mjs <mime-or-name> <sample> <mode.js>...
//
// Load every mode file the mode needs, dependencies first (for example
// mode/xml/xml.js before mode/htmlmixed/htmlmixed.js). Rows are
// `empty/actual`, as in portable/golden/indent_cm5_data_test.mbt, with an
// indent unit of 2 and a tab size of 4. As the fixture recorder does, each
// question replays a fresh mode from the first line, blank lines go to
// `blankLine`, and a token must advance the stream.
import fs from 'fs'
import path from 'path'
import { fileURLToPath } from 'url'

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '../../.repos/codemirror5')
const asModule = text => 'data:text/javascript,' + encodeURIComponent(text)
const misc = asModule(fs.readFileSync(path.join(root, 'src/util/misc.js'), 'utf8'))
const { default: StringStream } = await import(asModule(
  fs.readFileSync(path.join(root, 'src/util/StringStream.js'), 'utf8')
    .replace('"./misc.js"', JSON.stringify(misc))))

const modes = {}, mimes = {}
const Pass = { toString: () => 'CodeMirror.Pass' }
const CodeMirror = {
  Pass, StringStream,
  defineMode(name, factory) { modes[name] = factory },
  defineMIME(mime, spec) { mimes[mime] = spec },
  registerHelper() {}, registerGlobalHelper() {}, defineExtension() {},
  resolveMode(spec) {
    if (typeof spec == 'string') spec = mimes[spec] || { name: spec }
    else if (typeof spec.name == 'string' && mimes[spec.name])
      spec = Object.assign({}, mimes[spec.name], spec, { name: mimes[spec.name].name })
    return typeof spec == 'string' ? { name: spec } : spec
  },
  getMode(config, spec) {
    spec = CodeMirror.resolveMode(spec)
    const mode = modes[spec.name](config, spec)
    mode.name = mode.name || spec.name
    return mode
  },
  startState(mode, a, b) { return mode.startState ? mode.startState(a, b) : true },
  copyState(mode, state) {
    if (state === true) return state
    if (mode.copyState) return mode.copyState(state)
    const copy = {}
    for (const k in state) copy[k] = Array.isArray(state[k]) ? state[k].concat([]) : state[k]
    return copy
  },
  innerMode(mode, state) {
    while (mode.innerMode) {
      const info = mode.innerMode(state)
      if (!info || info.mode == mode) break
      state = info.state; mode = info.mode
    }
    return { mode, state }
  },
}

const [spec, sample, ...files] = process.argv.slice(2)
for (const file of files)
  new Function('CodeMirror', 'exports', 'module', 'define', fs.readFileSync(file, 'utf8'))(CodeMirror)
const config = { indentUnit: 2, tabSize: 4 }
const lines = fs.readFileSync(sample, 'utf8').split(/\r\n|\r|\n/)

function stateBefore(n) {
  const mode = CodeMirror.getMode(config, spec), state = CodeMirror.startState(mode, 0)
  for (let i = 0; i < n; i++) {
    if (lines[i] == '') {
      const inner = mode.blankLine ? mode : CodeMirror.innerMode(mode, state).mode
      if (inner.blankLine) inner.blankLine(inner == mode ? state : CodeMirror.innerMode(mode, state).state)
      continue
    }
    const stream = new StringStream(lines[i], 4, { lookAhead: k => lines[i + k] })
    while (!stream.eol()) {
      let tries = 0
      for (;;) {
        mode.token(stream, state)
        if (stream.pos > stream.start) break
        if (++tries > 10) throw Error(`mode failed to advance stream at line ${i + 1}`)
      }
      stream.start = stream.pos
    }
  }
  return [mode, state]
}

const answer = v => typeof v == 'number' ? String(v) : v === Pass ? 'P' : 'N'
console.log(lines.map((line, i) => {
  const [mode, state] = stateBefore(i)
  if (!mode.indent) return '-/-'
  const empty = answer(mode.indent(state, '', ''))
  if (/^\s*$/.test(line)) return empty + '/-'
  const [mode2, state2] = stateBefore(i)
  return empty + '/' + answer(mode2.indent(state2, line.slice(/^\s*/.exec(line)[0].length), line))
}).join('\n'))
