import assert from "node:assert/strict"

// Fold and unfold `mode`'s sample with `highlighter` checked: with the mouse
// on the fold gutter and on a fold's widget, and with Ctrl-Q at the cursor.
// `range` is the sample's first fold, `from-to` as `line:ch`.
async function checkFolding(page, mode, highlighter, range) {
  await page.locator("#mode").selectOption(mode)
  await page.locator(`input[value="${highlighter}"]`).check()
  const editor = page.locator(".CodeMirror")
  const state = () => editor.evaluate(w => {
    const cm = w.CodeMirror
    return {
      folds: cm.getAllMarks().filter(m => m.__isFold).map(m => {
        const {from, to} = m.find()
        return `${from.line}:${from.ch}-${to.line}:${to.ch}`
      }),
      language: cm.getOption("mode").language || null,
    }
  })
  assert.equal((await state()).language, highlighter === "native" ? mode : null)
  const opener = page.locator(".CodeMirror-foldgutter-open").first()
  await opener.waitFor()
  // The line of the first fold marker, from the gutter's own line number.
  const line = await editor.evaluate((w, marker) => {
    const cm = w.CodeMirror
    for (let l = 0; l < cm.lineCount(); l++) {
      const g = cm.lineInfo(l).gutterMarkers
      if (g && g["CodeMirror-foldgutter"] === marker) return l
    }
    return -1
  }, await opener.elementHandle())
  assert.equal(line, Number(range.split(":")[0]), `${highlighter}: the first fold marker's line`)
  const widgets = page.locator(".CodeMirror-foldmarker")
  await opener.click()
  assert.deepEqual((await state()).folds, [range], `${highlighter}: gutter click folds`)
  assert.equal(await widgets.count(), 1)
  await page.locator(".CodeMirror-foldgutter-folded").first().click()
  assert.deepEqual((await state()).folds, [], `${highlighter}: gutter click unfolds`)
  await opener.click()
  await widgets.first().click()
  assert.deepEqual((await state()).folds, [], `${highlighter}: widget click unfolds`)
  await editor.evaluate((w, line) => { w.CodeMirror.focus(); w.CodeMirror.setCursor(line, 0) }, line)
  await page.keyboard.press("Control+q")
  assert.deepEqual((await state()).folds, [range], `${highlighter}: Ctrl-Q folds`)
  await page.keyboard.press("Control+q")
  assert.deepEqual((await state()).folds, [], `${highlighter}: Ctrl-Q unfolds`)
}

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
  // With the native highlighter, which the page starts with: the native
  // language of each sample that has one, and what it highlights.
  const native = {
    "text/x-moonbit": ["moonbit", [["enum", "keyword"], ["# Evaluator", "header"], ["*multiplication*", "em"]]],
    "javascript": ["javascript", [["fib", "def"], ["/\\d+/g", "string-2"]]],
    "text/x-python": ["python", [["Circle", "type"], ["@property", "meta"]]],
    "text/x-rustsrc": ["rust", [["word_counts", "def"]]],
    "text/x-go": ["go", [["package", "keyword"]]],
    "text/x-haskell": ["haskell", [["quicksort", "def"]]],
    "text/x-ocaml": ["ocaml", [["fold_left", "def"]]],
    "text/x-csrc": ["c", [["main", "def"]]],
    "css": ["css", [["@media", "keyword"], ["max-width", "property"]]],
    "htmlmixed": ["htmlmixed", [["h1", "tag"], ["class", "attribute"], ["color", "property"], ['"hi"', "string"]]],
    "text/x-markdown": ["markdown", [["**strong**", "strong"], ["console", "variable"]]],
    "text/x-typst": ["typst", [["= Falling bodies ", "header"], ["#let", "keyword"], ["row", "def"], ["*half of*", "strong"], ["integral", "variable"], ["print", "builtin"]]],
    "text/x-sql": ["sql", [["SELECT", "keyword"]]],
    "text/x-yaml": ["yaml", [["name", "property"]]],
    "text/x-sh": ["shell", [["echo", "builtin"]]],
    "text/typescript": ["typescript", [["Point", "type"]]],
    "text/jsx": ["jsx", [["<ul>", "tag"]]],
    "text/x-vue": ["vue", [["{{ count }}", "meta"], ["import", "keyword"], ["cursor", "property"]]],
    "text/x-pug": ["pug", [["mixin", "keyword"], ["'is-active'", "string"], ["title", "attribute"]]],
    "text/x-slim": ["slim", [["article", "tag"], ["bio", "property"], ["teal", "atom"]]],
    "yaml-frontmatter": ["yaml-frontmatter", [["title", "property"], ["# On the trail", "header"], ["**blue markers**", "strong"]]],
    "text/x-toml": ["toml", [["project", "header"]]],
    "text/x-dockerfile": ["dockerfile", [["FROM", "keyword"]]],
    "application/dart": ["dart", [["String", "builtin"]]],
  }
  // Languages CodeMirror 5 has no mode for, which stay native, and the mode
  // each borrows its comment syntax from.
  const nativeOnly = { "text/x-typst": "text/x-jasmin" }
  const page = await browser.newPage()
  const errors = []
  page.on("pageerror", error => errors.push(error.message))
  try {
    await page.goto(url)
    const selector = page.locator("#mode")
    assert.equal(await selector.inputValue(), "text/x-moonbit")
    const options = await selector.locator("option").evaluateAll(nodes => nodes.map(n => n.value))
    for (const mode of Object.keys(expected)) assert.ok(options.includes(mode), mode)
    const checked = () => page.locator('input[name="hl"]:checked').inputValue()
    const visit = async (mode, highlighter) => {
      await selector.selectOption(mode)
      const { active, tokens } = await page.locator(".CodeMirror").evaluate(wrapper => {
        const cm = wrapper.CodeMirror
        const tokens = []
        for (let i = 0; i < cm.lineCount(); i++)
          for (const t of cm.getLineTokens(i, true)) if (t.type) tokens.push([t.string, t.type])
        return { active: cm.getOption("mode"), tokens }
      })
      assert.ok(tokens.length, mode)
      const params = new URL(page.url()).searchParams
      assert.equal(params.get("mode"), mode === "text/x-moonbit" ? null : mode)
      assert.equal(params.get("highlighter"), highlighter === "cm" ? "cm" : null)
      let want = expected[mode] || []
      if (native[mode] && (highlighter === "native" || nativeOnly[mode])) {
        const [language, words] = native[mode]
        assert.deepEqual(active, { name: "native", language, like: nativeOnly[mode] || mode })
        want = words
      } else {
        assert.equal(active, mode)
      }
      assert.equal(await checked(), active === mode ? "cm" : "native", mode)
      assert.equal(await page.locator('input[value="native"]').isDisabled(), !native[mode], mode)
      assert.equal(await page.locator('input[value="cm"]').isDisabled(), mode in nativeOnly, mode)
      for (const [word, style] of want)
        assert.ok(tokens.some(([w, s]) => w === word && s === style), `${highlighter} ${mode}: ${word} (${style})`)
    }
    for (const mode of options) await visit(mode, "native")
    await checkFolding(page, "javascript", "native", "1:17-5:0")
    await selector.selectOption("text/x-moonbit")
    await page.locator('input[value="cm"]').check()
    for (const mode of options) await visit(mode, "cm")
    await checkFolding(page, "javascript", "cm", "1:17-5:0")
    await selector.selectOption("text/x-pug")
    await page.selectOption("#theme", "dracula")
    await page.reload()
    assert.equal(await selector.inputValue(), "text/x-pug")
    assert.equal(await page.locator("#theme").inputValue(), "dracula")
    assert.equal(await checked(), "cm")
    assert.equal(await page.locator(".CodeMirror").evaluate(w => w.CodeMirror.getLine(0)), "mixin profile(user)")
    assert.ok(await page.locator("#theme-dracula").evaluate(link => !!link.sheet))
    await page.locator(".CodeMirror textarea").press("x")
    const firstLineIs = text => document.querySelector(".CodeMirror").CodeMirror.getLine(0) === text
    await page.waitForFunction(firstLineIs, "xmixin profile(user)")
    await page.keyboard.press("ControlOrMeta+z")
    await page.waitForFunction(firstLineIs, "mixin profile(user)")
    // Back to native highlighting, which edits re-highlight.
    await selector.selectOption("javascript")
    await page.locator('input[value="native"]').check()
    await page.locator(".CodeMirror").evaluate(w => { w.CodeMirror.focus(); w.CodeMirror.setCursor(0, 0) })
    await page.keyboard.type("/* ")
    // CodeMirror re-highlights the lines below an edit in the background.
    await page.waitForFunction(() => {
      const cm = document.querySelector(".CodeMirror").CodeMirror
      return cm.getTokenTypeAt({ line: cm.lineCount() - 2, ch: 1 }) === "comment"
    })
    await page.goto(new URL("?mode=constructor", url).href)
    assert.equal(await selector.inputValue(), "text/x-moonbit")
    assert.deepEqual(errors, [])
  } finally {
    await page.close()
  }
}
