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

async function addonTranscript(url, names) {
  // The hash filter keeps the page's own test suite from running.
  const page = await newPage(url + "#__none__")
  const t = await page.evaluate(async names => {
    for (const f of ["compare_tokens.js", "addon_cases.js"])
      (0, eval)(await (await fetch("/test/" + f + "?" + Date.now())).text())
    if (location.pathname.endsWith("baseline.html")) await loadUpstream(ADDON_UPSTREAM)
    return runAddonCases(names)
  }, names)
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
let diff = [...upstream.keys()].filter(k => native.get(k) !== upstream.get(k))
console.log(`addon cases: ${upstream.size} on baseline, ${native.size} native, ${diff.length} differing`)
if (diff.length) {
  console.log(`  retrying: ${diff.join(", ")}`)
  native = await addonTranscript("native.html", diff)
  upstream = await addonTranscript("baseline.html", diff)
  diff = diff.filter(k => native.get(k) !== upstream.get(k))
  for (const k of diff) {
    console.log(`  native  : ${(native.get(k) || "(missing)").slice(0, 2000)}`)
    console.log(`  upstream: ${(upstream.get(k) || "(missing)").slice(0, 2000)}`)
    ok = false
  }
}
if (native.size == 0) ok = false

// index.html also supports unmodified JS Slim and Markdown wrapping a
// MoonBit mode. Compare that composition with the same JS wrapper and the
// pinned upstream inner mode, including its pre-buffer cursor on a tab.
const mixedPage = await newPage("index.html#__none__")
async function checkSlimFence(language, code) {
  const source = "markdown:\n    ~~~" + language + "\n\t" + code
  const scan = () => mixedPage.evaluate(source => {
    const tokens = []
    CodeMirror.runMode(source, "slim", (text, style, line, start) => {
      tokens.push([text, style, line, start])
    }, {tabSize: 4})
    return JSON.stringify(tokens)
  }, source)
  const actual = await scan()
  await mixedPage.addScriptTag({url: "/.repos/codemirror5/mode/" + language + "/" + language + ".js"})
  const expected = await scan()
  if (actual !== expected) {
    console.log("JS Slim / " + language + ": " + actual + " differs from " + expected)
    ok = false
  }
}
await checkSlimFence("cmake", "message(1)")
await mixedPage.close()

await browser.close()
server.kill()
console.log(ok ? "OK" : "FAILED")
process.exit(ok ? 0 : 1)
