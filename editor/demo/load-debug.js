// Parser-insert the debug executable before the test page loads upstream addons.
// A checkout can be served from its root, its editor directory, or a URL prefix.
(() => {
  const loader = document.currentScript
  const name = loader.dataset.program
  const attempt = Number(loader.dataset.attempt || 0)
  if (attempt && (name === "demo" ? document.querySelector("#editor .CodeMirror") : window.CodeMirror)) return

  const workspace = "_build/js/debug/build/bobzhang/codemirror"
  const roots = ["../" + workspace, "../../" + workspace, "../_build/js/debug/build"]
  const asset = document.createElement("script")
  asset.src = roots[attempt] + "/" + name + "/" + name + ".js?v=" + Date.now()
  document.write(asset.outerHTML)
  if (attempt + 1 < roots.length) {
    const next = loader.cloneNode(false)
    next.dataset.attempt = attempt + 1
    document.write(next.outerHTML)
  }
})()
