// Headless run of the test pages, for CI (needs `playwright` and a built
// bundle; upstream CodeMirror 5 checked out in .repos/codemirror5).
//
//  1. The upstream test suite on test/baseline.html (upstream itself),
//     test/native.html (native modes and addons) and test/index.html
//     (upstream JS modes/addons on the MoonBit core). The port's pages may
//     only fail tests that upstream also fails in the same browser.
//  2. The addon scenarios of test/addon_cases.js, on native.html and on
//     baseline.html (with upstream's addon scripts); the transcripts must
//     match. Mismatching cases are retried once on fresh pages, since a few
//     depend on timers.
import { chromium } from "playwright"
import { spawn } from "node:child_process"
import { readdir } from "node:fs/promises"

const port = 8765
const base = `http://localhost:${port}/test/`
const server = spawn("python3", ["-m", "http.server", String(port)], { stdio: "ignore" })
const sleep = ms => new Promise(r => setTimeout(r, ms))
await sleep(1500)
// PW_CHANNEL=chrome uses an installed Chrome instead of Playwright's Chromium.
const browser = await chromium.launch(process.env.PW_CHANNEL ? { channel: process.env.PW_CHANNEL } : {})
let ok = true

async function newPage(url) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 1000 } })
  page.on("pageerror", e => console.log(`  [${url}] page error: ${e.message}`))
  await page.goto(base + url)
  return page
}

async function suite(name) {
  const page = await newPage(name)
  await page.waitForFunction(() => window.done === true, null, { timeout: 15 * 60 * 1000, polling: 1000 })
  const r = await page.evaluate(() => ({
    status: document.getElementById("status").textContent,
    total: tests.length,
    failures: [...document.querySelectorAll("#output dt")]
      .filter(dt => /fail|error/.test(dt.className)).map(dt => dt.textContent)
  }))
  await page.close()
  console.log(`${name}: ${r.total} tests, ${r.status}`)
  for (const f of r.failures) console.log(`  failed: ${f}`)
  return r
}

const baseline = await suite("baseline.html")
for (const name of ["native.html", "index.html"]) {
  const r = await suite(name)
  const extra = r.failures.filter(f => !baseline.failures.includes(f))
  if (r.total != baseline.total) { console.log(`  ${name}: ran ${r.total} tests, baseline ran ${baseline.total}`); ok = false }
  if (extra.length) { console.log(`  ${name}: failures not in baseline: ${extra.join(", ")}`); ok = false }
}

const modeFixtures = (await readdir(new URL("./portable_modes/", import.meta.url)))
  .filter(file => file.endsWith(".js")).sort().map(file => "portable_modes/" + file)

async function addonTranscript(url, names) {
  // The hash filter keeps the page's own test suite from running.
  const page = await newPage(url + "#__none__")
  const t = await page.evaluate(async ({names, modeFixtures}) => {
    for (const f of ["compare_tokens.js", "addon_cases.js", ...modeFixtures])
      (0, eval)(await (await fetch("/test/" + f + "?" + Date.now())).text())
    if (location.pathname.endsWith("baseline.html")) await loadUpstream(ADDON_UPSTREAM)
    return runAddonCases(names)
  }, {names, modeFixtures})
  await page.close()
  const out = new Map()
  for (const line of t.split("\n")) {
    const m = /^(\w+): /.exec(line)
    if (m) out.set(m[1], line)
  }
  return out
}

let native = await addonTranscript("native.html")
let upstream = await addonTranscript("baseline.html")
// A fixture exception on both pages is still a failed test.
const differs = k => native.get(k) !== upstream.get(k) || /^\w+: ERROR /.test(upstream.get(k))
let diff = [...upstream.keys()].filter(differs)
console.log(`addon cases: ${upstream.size} on baseline, ${native.size} native, ${diff.length} differing`)
if (diff.length) {
  console.log(`  retrying: ${diff.join(", ")}`)
  native = await addonTranscript("native.html", diff)
  upstream = await addonTranscript("baseline.html", diff)
  diff = diff.filter(differs)
  for (const k of diff) {
    console.log(`  native  : ${(native.get(k) || "(missing)").slice(0, 2000)}`)
    console.log(`  upstream: ${(upstream.get(k) || "(missing)").slice(0, 2000)}`)
    ok = false
  }
}
if (native.size == 0) ok = false

// JS Slim can pass a negative cursor to a MoonBit mode on tab-indented lines.
const mixedPage = await newPage("native.html#__none__")
for (const name of ["markdown", "slim"])
  await mixedPage.addScriptTag({url: "/.repos/codemirror5/mode/" + name + "/" + name + ".js"})
await mixedPage.evaluate(() => {
  for (const lines of [["css:", "    a", "\tx"], ["markdown:", "    ~~~cmake", "\tmessage(1)"]]) {
    const mode = CodeMirror.getMode({tabSize: 4, indentUnit: 2}, "slim")
    const state = CodeMirror.startState(mode)
    for (const line of lines) {
      const stream = new CodeMirror.StringStream(line, 4)
      while (!stream.eol()) {
        mode.token(stream, state)
        if (stream.pos <= stream.start || stream.pos > line.length)
          throw new Error("JS Slim returned an invalid token range on " + line)
        stream.start = stream.pos
      }
    }
  }
})
await mixedPage.close()

// A JS caller can leave start behind the buffer after advancing pos to zero.
// The native overlay rewinds to start before invoking Brainfuck.
const overlayPage = await newPage("native.html#__none__")
await overlayPage.evaluate(() => {
  const mode = CodeMirror.overlayMode(CodeMirror.getMode({}, "text/plain"),
    CodeMirror.getMode({}, "brainfuck"))
  const stream = new CodeMirror.StringStream("+", 4)
  stream.start = -1
  const style = mode.token(stream, CodeMirror.startState(mode))
  if (style !== "keyword" || stream.pos !== 1) throw new Error("Invalid overlay span")
})
await overlayPage.close()

await browser.close()
server.kill()
console.log(ok ? "OK" : "FAILED")
process.exit(ok ? 0 : 1)
