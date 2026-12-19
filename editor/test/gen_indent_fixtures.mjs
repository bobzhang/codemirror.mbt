// Record CodeMirror 5's smart indentation of every golden sample
// (portable/golden/corpus) and write it as
// portable/golden/indent_cm5_data_test.mbt. Native indentation is measured
// against these frozen answers, so they must not need the old modes to run.
//
// Upstream CodeMirror 5 (pinned in .repos/codemirror5) is the reference. The
// one exception is MoonBit, which upstream lacks: it is recorded from this
// project's own mode, through the editor bundle (test/native.html).
//
// For each line the recorder asks the mode, with the state before the line:
//   - `indent(state, "", "")`: Enter at the end of the previous line;
//   - `indent(state, after, line)`: re-indenting the line, where `after` is
//     the line without its leading whitespace (skipped for a blank line).
// Each question gets a fresh mode and state, replayed from the first line,
// because asking can change the state (upstream Go writes into its context)
// and `copyState` shares what it changes.
//
// Run from the repository root (needs .repos/codemirror5 and Playwright):
//   node editor/test/gen_indent_fixtures.mjs
import { chromium } from "playwright"
import { execFileSync, spawn } from "node:child_process"
import { readFileSync, readdirSync, writeFileSync } from "node:fs"

// The CodeMirror 5 spec for each golden language, and the name of the mode
// it must resolve to (so that a missing script or a wrong MIME type fails).
const specs = {
  "objective-c++": ["text/x-objectivec++", "clike"],
  apl: ["text/apl", "apl"],
  asciiarmor: ["application/pgp", "asciiarmor"],
  asn1: ["text/x-ttcn-asn", "asn.1"],
  asterisk: ["text/x-asterisk", "asterisk"],
  brainfuck: ["text/x-brainfuck", "brainfuck"],
  clike: ["text/x-csrc", "clike"],
  cpp: ["text/x-c++src", "clike"],
  csharp: ["text/x-csharp", "clike"],
  java: ["text/x-java", "clike"],
  kotlin: ["text/x-kotlin", "clike"],
  scala: ["text/x-scala", "clike"],
  dart: ["application/dart", "clike"],
  glsl: ["x-shader/x-vertex", "clike"],
  nesc: ["text/x-nesc", "clike"],
  "objective-c": ["text/x-objectivec", "clike"],
  squirrel: ["text/x-squirrel", "clike"],
  ceylon: ["text/x-ceylon", "clike"],
  clojure: ["text/x-clojure", "clojure"],
  cmake: ["text/x-cmake", "cmake"],
  cobol: ["text/x-cobol", "cobol"],
  coffeescript: ["text/x-coffeescript", "coffeescript"],
  commonlisp: ["text/x-common-lisp", "commonlisp"],
  crystal: ["text/x-crystal", "crystal"],
  css: ["text/css", "css"],
  scss: ["text/x-scss", "css"],
  less: ["text/x-less", "css"],
  gss: ["text/x-gss", "css"],
  cypher: ["application/x-cypher-query", "cypher"],
  d: ["text/x-d", "d"],
  diff: ["text/x-diff", "diff"],
  django: ["text/x-django", "django"],
  dockerfile: ["text/x-dockerfile", "dockerfile"],
  dtd: ["application/xml-dtd", "dtd"],
  dylan: ["text/x-dylan", "dylan"],
  ebnf: ["text/x-ebnf", "ebnf"],
  ecl: ["text/x-ecl", "ecl"],
  eiffel: ["text/x-eiffel", "eiffel"],
  elm: ["text/x-elm", "elm"],
  erlang: ["text/x-erlang", "erlang"],
  factor: ["text/x-factor", "factor"],
  fcl: ["text/x-fcl", "fcl"],
  forth: ["text/x-forth", "forth"],
  fortran: ["text/x-fortran", "fortran"],
  gas: ["text/x-gas", "gas"],
  gfm: ["text/x-gfm", "gfm"],
  gherkin: ["text/x-feature", "gherkin"],
  go: ["text/x-go", "go"],
  groovy: ["text/x-groovy", "groovy"],
  haml: ["text/x-haml", "haml"],
  handlebars: ["text/x-handlebars-template", "handlebars"],
  "haskell-literate": ["text/x-literate-haskell", "haskell-literate"],
  haskell: ["text/x-haskell", "haskell"],
  haxe: ["text/x-haxe", "haxe"],
  hxml: ["text/x-hxml", "hxml"],
  htmlembedded: [{ name: "htmlembedded" }, "htmlembedded"],
  ejs: ["application/x-ejs", "htmlembedded"],
  erb: ["application/x-erb", "htmlembedded"],
  jsp: ["application/x-jsp", "htmlembedded"],
  aspx: ["application/x-aspx", "htmlembedded"],
  htmlmixed: ["text/html", "htmlmixed"],
  http: ["message/http", "http"],
  idl: ["text/x-idl", "idl"],
  javascript: ["text/javascript", "javascript"],
  typescript: ["application/typescript", "javascript"],
  json: ["application/json", "javascript"],
  jsonld: ["application/ld+json", "javascript"],
  jinja2: ["text/jinja2", "jinja2"],
  jsx: ["text/jsx", "jsx"],
  tsx: ["text/typescript-jsx", "jsx"],
  julia: ["text/x-julia", "julia"],
  livescript: ["text/x-livescript", "livescript"],
  lua: ["text/x-lua", "lua"],
  markdown: ["text/x-markdown", "markdown"],
  mathematica: ["text/x-mathematica", "mathematica"],
  mbox: ["application/mbox", "mbox"],
  mirc: ["text/mirc", "mirc"],
  mllike: ["text/x-ocaml", "mllike"],
  fsharp: ["text/x-fsharp", "mllike"],
  sml: ["text/x-sml", "mllike"],
  ml: [{ name: "mllike" }, "mllike"],
  modelica: ["text/x-modelica", "modelica"],
  moonbit: ["text/x-moonbit", "moonbit", "port"],
  mscgen: ["text/x-mscgen", "mscgen"],
  xu: ["text/x-xu", "mscgen"],
  msgenny: ["text/x-msgenny", "mscgen"],
  mumps: ["text/x-mumps", "mumps"],
  nginx: ["text/x-nginx-conf", "nginx"],
  nsis: ["text/x-nsis", "nsis"],
  ntriples: ["application/n-triples", "ntriples"],
  octave: ["text/x-octave", "octave"],
  oz: ["text/x-oz", "oz"],
  pascal: ["text/x-pascal", "pascal"],
  pegjs: [{ name: "pegjs" }, "pegjs"],
  perl: ["text/x-perl", "perl"],
  php: ["application/x-httpd-php", "php"],
  pig: ["text/x-pig", "pig"],
  powershell: ["application/x-powershell", "powershell"],
  properties: ["text/x-properties", "properties"],
  protobuf: ["text/x-protobuf", "protobuf"],
  pug: ["text/x-pug", "pug"],
  puppet: ["text/x-puppet", "puppet"],
  python: ["text/x-python", "python"],
  python2: [{ name: "python", version: 2 }, "python"],
  cython: ["text/x-cython", "python"],
  q: ["text/x-q", "q"],
  r: ["text/x-rsrc", "r"],
  rpm: ["text/x-rpm-spec", "rpm-spec"],
  "rpm-changes": ["text/x-rpm-changes", "rpm-changes"],
  rst: ["text/x-rst", "rst"],
  ruby: ["text/x-ruby", "ruby"],
  rust: ["text/x-rustsrc", "rust"],
  sas: ["text/x-sas", "sas"],
  sass: ["text/x-sass", "sass"],
  scheme: ["text/x-scheme", "scheme"],
  shell: ["text/x-sh", "shell"],
  sieve: ["application/sieve", "sieve"],
  slim: ["text/x-slim", "slim"],
  smalltalk: ["text/x-stsrc", "smalltalk"],
  smarty: ["text/x-smarty", "smarty"],
  solr: ["text/x-solr", "solr"],
  soy: ["text/x-soy", "soy"],
  sparql: ["application/sparql-query", "sparql"],
  spreadsheet: ["text/x-spreadsheet", "spreadsheet"],
  sql: ["text/x-sql", "sql"],
  mysql: ["text/x-mysql", "sql"],
  mariadb: ["text/x-mariadb", "sql"],
  sqlite: ["text/x-sqlite", "sql"],
  postgres: ["text/x-pgsql", "sql"],
  mssql: ["text/x-mssql", "sql"],
  plsql: ["text/x-plsql", "sql"],
  hive: ["text/x-hive", "sql"],
  cassandra: ["text/x-cassandra", "sql"],
  gql: ["text/x-gql", "sql"],
  greenplum: ["text/x-gpsql", "sql"],
  sparksql: ["text/x-sparksql", "sql"],
  esper: ["text/x-esper", "sql"],
  trino: ["text/x-trino", "sql"],
  stex: ["text/x-stex", "stex"],
  stylus: ["text/x-styl", "stylus"],
  swift: ["text/x-swift", "swift"],
  tcl: ["text/x-tcl", "tcl"],
  textile: ["text/x-textile", "textile"],
  tiddlywiki: ["text/x-tiddlywiki", "tiddlywiki"],
  tiki: ["text/tiki", "tiki"],
  toml: ["text/x-toml", "toml"],
  tornado: ["text/x-tornado", "tornado"],
  troff: ["text/troff", "troff"],
  "ttcn-cfg": ["text/x-ttcn-cfg", "ttcn-cfg"],
  ttcn: ["text/x-ttcn", "ttcn"],
  turtle: ["text/turtle", "turtle"],
  twig: ["text/x-twig", "twig"],
  vb: ["text/x-vb", "vb"],
  vbscript: ["text/vbscript", "vbscript"],
  velocity: ["text/velocity", "velocity"],
  verilog: ["text/x-verilog", "verilog"],
  tlv: ["text/x-tlv", "verilog"],
  vhdl: ["text/x-vhdl", "vhdl"],
  vue: ["text/x-vue", "vue"],
  wast: ["text/webassembly", "wast"],
  webidl: ["text/x-webidl", "webidl"],
  xml: ["application/xml", "xml"],
  xquery: ["application/xquery", "xquery"],
  yacas: ["text/x-yacas", "yacas"],
  "yaml-frontmatter": [{ name: "yaml-frontmatter" }, "yaml-frontmatter"],
  yaml: ["text/x-yaml", "yaml"],
  z80: ["text/x-z80", "z80"],
  ez80: ["text/x-ez80", "z80"],
}

// test/native.html loads the debug bundle; build it, so it never runs a stale one.
execFileSync("moon", ["build", "--target", "js"], { stdio: "inherit" })
// The upstream revision CI pins (.github/workflows/ci.yml); a different
// checkout would record a different reference.
const pinned = readFileSync(".github/workflows/ci.yml", "utf8").match(/codemirror5 ([0-9a-f]{40})/)[1]
const checkout = execFileSync("git", ["-C", ".repos/codemirror5", "rev-parse", "HEAD"], { encoding: "utf8" }).trim()
if (checkout != pinned) throw new Error(`.repos/codemirror5 is at ${checkout}, CI pins ${pinned}`)

// FNV-1a over the UTF-16 code units of `text`, as indent_cm5_test.mbt
// recomputes it: an edited sample must be recorded again.
const fingerprint = text => {
  let h = 0x811c9dc5
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 0x01000193) >>> 0
  return h
}

const corpus = JSON.parse(execFileSync("moon",
  ["-C", "editor", "run", "tools/golden_corpus", "--target", "js"],
  { encoding: "utf8", stdio: ["ignore", "pipe", "inherit"], maxBuffer: 64 << 20 }))
const missing = corpus.map(c => c[0]).filter(name => !(name in specs))
const extra = Object.keys(specs).filter(name => !corpus.some(c => c[0] == name))
if (missing.length || extra.length)
  throw new Error(`spec table out of date: missing ${missing}, extra ${extra}`)

// Every upstream mode, then the addons modes need at definition time.
const upstreamScripts = [
  "addon/mode/overlay.js", "addon/mode/multiplex.js", "addon/mode/simple.js",
  "mode/meta.js",
  ...readdirSync(".repos/codemirror5/mode", { withFileTypes: true })
    .filter(d => d.isDirectory()).map(d => `mode/${d.name}/${d.name}.js`).sort(),
]

// Runs in the page: answers for one sample, as [mode name, has indent, rows].
function record([spec, expect, text]) {
  const CM = window.CodeMirror
  const lines = text.split(/\r\n?|\n/)
  const config = () => Object.assign({}, CM.defaults, { indentUnit: 2, tabSize: 4 })
  // A fresh mode and state, run over lines [0, n), as CodeMirror's
  // highlighter runs them (src/line/highlight.js: callBlankLine, readToken).
  const before = n => {
    const mode = CM.getMode(config(), spec)
    const state = CM.startState(mode)
    for (let i = 0; i < n; i++) {
      const line = lines[i]
      const oracle = { lookAhead: k => lines[i + k], baseToken: () => null }
      const stream = new CM.StringStream(line, 4, oracle)
      if (line == "") {
        if (mode.blankLine) mode.blankLine(state)
        else if (mode.innerMode) {
          const inner = CM.innerMode(mode, state)
          if (inner.mode.blankLine) inner.mode.blankLine(inner.state)
        }
      }
      while (!stream.eol()) {
        let moved = false
        for (let tries = 0; tries < 10 && !moved; tries++) {
          mode.token(stream, state)
          moved = stream.pos > stream.start
        }
        if (!moved) throw new Error(`${mode.name} did not advance on line ${i + 1}`)
        stream.start = stream.pos
      }
    }
    return { mode, state }
  }
  const answer = x => x === CM.Pass ? "P" : typeof x == "number" ? String(x) : "N"
  const probe = before(0)
  if (probe.mode.name != expect)
    throw new Error(`${JSON.stringify(spec)} resolved to ${probe.mode.name}, not ${expect}`)
  if (!probe.mode.indent) return [probe.mode.name, false, lines.map(() => "-/-")]
  const rows = lines.map((line, n) => {
    const after = line.replace(/^\s*/, "")
    let first = before(n)
    const empty = answer(first.mode.indent(first.state, "", ""))
    let actual = "-"
    if (after != "") {
      first = before(n)
      actual = answer(first.mode.indent(first.state, after, line))
    }
    return `${empty}/${actual}`
  })
  return [probe.mode.name, true, rows]
}

// Serve this checkout on loopback only, on a port the OS picks.
const server = spawn("python3", ["-u", "-m", "http.server", "0", "--bind", "127.0.0.1"],
  { stdio: ["ignore", "pipe", "ignore"] })
let browser
const results = new Map()
try {
  const port = await new Promise((resolve, reject) => {
    let out = ""
    server.stdout.on("data", d => {
      out += d
      const m = out.match(/port (\d+)/)
      if (m) resolve(Number(m[1]))
    })
    server.on("exit", code => reject(new Error(`http.server exited (${code})`)))
    setTimeout(() => reject(new Error("http.server did not start")), 10000)
  })
  browser = await chromium.launch(process.env.PW_CHANNEL ? { channel: process.env.PW_CHANNEL } : {})
  for (const source of ["upstream", "port"]) {
    const page = await browser.newPage()
    const errors = []
    page.on("pageerror", e => errors.push(String(e)))
    const url = source == "upstream" ? "test/baseline.html" : "test/native.html"
    await page.goto(`http://127.0.0.1:${port}/${url}#__none__`)
    // Wait for the page's own scripts: baseline.html defines runHarness last.
    await page.waitForFunction(source == "upstream"
      ? () => typeof window.runHarness == "function"
      : () => window.CodeMirror && window.CodeMirror.getMode)
    if (source == "upstream") {
      await page.evaluate(async scripts => {
        for (const src of scripts) await new Promise((resolve, reject) => {
          const s = document.createElement("script")
          s.src = "/.repos/codemirror5/" + src
          s.onload = resolve
          s.onerror = () => reject(new Error("cannot load " + src))
          document.head.appendChild(s)
        })
      }, upstreamScripts)
    }
    for (const [name, text] of corpus) {
      const [spec, expect, from = "upstream"] = specs[name]
      if (from != source) continue
      results.set(name, await page.evaluate(record, [spec, expect, text]))
    }
    if (errors.length) throw new Error(`${url}: ${errors.join("; ")}`)
    await page.close()
  }
} finally {
  if (browser) await browser.close()
  server.kill()
}

const str = s => JSON.stringify(s)
let mbt = `// Generated by editor/test/gen_indent_fixtures.mjs: CodeMirror 5's smart
// indentation of every golden sample, from upstream CodeMirror 5 at
// ${pinned}.
// Do not edit by hand; rerun the generator.
// See indent_cm5_test.mbt for what the rows mean.

///|
let cm5_indentation : Array[Cm5Indentation] = [
`
for (const [name, text] of corpus) {
  const [spec, , from = "upstream"] = specs[name]
  const [mode, hasIndent, rows] = results.get(name)
  if (rows.length != text.split(/\r\n?|\n/).length) throw new Error(`${name}: line count`)
  mbt += `  {
    language: ${str(name)},
    fingerprint: ${fingerprint(text)},
    spec: ${str(typeof spec == "string" ? spec : JSON.stringify(spec))},
    mode: ${str(mode)},
    source: ${from == "port" ? "Port" : "Upstream"},
    has_indent: ${hasIndent},
    rows: [${rows.map(str).join(", ")}],
  },
`
}
mbt += "]\n"
const out = "portable/golden/indent_cm5_data_test.mbt"
writeFileSync(out, mbt)
execFileSync("moon", ["fmt", out], { stdio: "inherit" })
console.log(`recorded ${results.size} languages, ${[...results.values()].reduce((n, r) => n + r[2].length, 0)} lines`)
