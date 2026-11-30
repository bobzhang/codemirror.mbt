import assert from "node:assert/strict"

// Exercise the actual release page, including its mode selector and saved URLs.
export async function checkPagesDemo(browser, url) {
  const expected = {
    "text/x-moonbit": [["enum", "keyword"]],
    "javascript": [["fib", "def"]],
    "text/x-python": [["Circle", "def"]],
    "text/x-rustsrc": [["word_counts", "def"]],
    "text/x-go": [["package", "keyword"]],
    "text/x-haskell": [["module", "keyword"]],
    "text/x-ocaml": [["let", "keyword"]],
    "text/x-csrc": [["int", "type"]],
    "css": [["@media", "def"]],
    "htmlmixed": [["html", "tag"]],
    "text/x-markdown": [["**", "strong"]],
    "text/x-sql": [["SELECT", "keyword"]],
    "text/x-yaml": [["name", "atom"]],
    "text/x-sh": [["echo", "builtin"]],
    "text/typescript": [["Point", "type"]],
    "text/jsx": [["ul", "tag"], ["map", "property"]],
    "text/x-vue": [["{{ count }}", "meta mustache"], ["cursor", "property"]],
    "text/x-pug": [["'is-active'", "string property"], ["title", "attribute"]],
    "text/x-slim": [["article", "tag"], [".profile", "qualifier"]],
    "yaml-frontmatter": [["title", "atom"], ["#", "header header-1"]],
    "text/x-toml": [["[project]", "atom"]],
    "text/x-dockerfile": [["FROM", "keyword"]],
    "application/dart": [["String", "builtin"]],
  }
  const page = await browser.newPage()
  const errors = []
  page.on("pageerror", error => errors.push(error.message))
  try {
    await page.goto(url)
    const selector = page.locator("#mode")
    assert.equal(await selector.inputValue(), "text/x-moonbit")
    const options = await selector.locator("option").evaluateAll(nodes => nodes.map(n => n.value))
    for (const mode of Object.keys(expected)) assert.ok(options.includes(mode), mode)
    for (const mode of options) {
      await selector.selectOption(mode)
      const { active, tokens } = await page.locator(".CodeMirror").evaluate(wrapper => {
        const cm = wrapper.CodeMirror
        const tokens = []
        for (let i = 0; i < cm.lineCount(); i++)
          for (const t of cm.getLineTokens(i, true)) if (t.type) tokens.push([t.string, t.type])
        return { active: cm.getOption("mode"), tokens }
      })
      assert.equal(active, mode)
      assert.ok(tokens.length, mode)
      for (const [word, style] of expected[mode] || [])
        assert.ok(tokens.some(([w, s]) => w === word && s === style), `${mode}: ${word} (${style})`)
      assert.equal(new URL(page.url()).searchParams.get("mode"), mode === "text/x-moonbit" ? null : mode)
    }
    await selector.selectOption("text/x-pug")
    await page.selectOption("#theme", "dracula")
    await page.reload()
    assert.equal(await selector.inputValue(), "text/x-pug")
    assert.equal(await page.locator("#theme").inputValue(), "dracula")
    assert.equal(await page.locator(".CodeMirror").evaluate(w => w.CodeMirror.getLine(0)), "mixin profile(user)")
    assert.ok(await page.locator("#theme-dracula").evaluate(link => !!link.sheet))
    await page.locator(".CodeMirror textarea").press("x")
    const firstLineIs = text => document.querySelector(".CodeMirror").CodeMirror.getLine(0) === text
    await page.waitForFunction(firstLineIs, "xmixin profile(user)")
    await page.keyboard.press("ControlOrMeta+z")
    await page.waitForFunction(firstLineIs, "mixin profile(user)")
    await page.goto(new URL("?mode=constructor", url).href)
    assert.equal(await selector.inputValue(), "text/x-moonbit")
    assert.deepEqual(errors, [])
  } finally {
    await page.close()
  }
}
