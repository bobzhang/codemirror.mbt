// The page must finish loading the executable before upstream addons run.
function loadCodeMirrorDebug(directory) {
  const name = document.currentScript.dataset.program
  const script = document.createElement("script")
  script.src = directory + "/" + name + "/" + name + ".js?v=" + Date.now()
  document.write(script.outerHTML)
}
