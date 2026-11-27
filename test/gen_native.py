# Generates native.html: the upstream test page, minus the upstream JS files
# for modes that are ported natively to MoonBit, so that the upstream mode
# tests exercise the MoonBit implementations.
import os, re
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(here)
native = sorted(d for d in os.listdir(os.path.join(root, "modes"))
                if os.path.isdir(os.path.join(root, "modes", d)))
s = open(os.path.join(here, "index.html")).read()
for m in native:
    s = s.replace('<script src="../.repos/codemirror5/mode/%s/%s.js"></script>' % (m, m), "")
# Addons ported natively: every addon/**/*.mbt file names the upstream
# script it ports ("port of addon/<dir>/<name>.js").
native_addons = set()
for dirpath, _, files in os.walk(os.path.join(root, "addon")):
    for f in files:
        if f.endswith(".mbt"):
            for m in re.finditer(r"port of\s*(?://\s*)?addon/([\w./-]+?)\.js", open(os.path.join(dirpath, f)).read()):
                native_addons.add(m.group(1))
for a in sorted(native_addons):
    s = s.replace('<script src="../.repos/codemirror5/addon/%s.js"></script>' % a, "")
print("native addons:", sorted(native_addons))
# Upstream's legacy rule makes the first defined mode the default; there,
# css.js is the first mode script loaded, so keep that default.
marker = "</script>\n<script src=\"../.repos/codemirror5/mode/meta.js\"></script>"
s = s.replace("<script src=\"../.repos/codemirror5/mode/meta.js\"></script>",
              "<script>CodeMirror.defaults.mode = \"css\"</script>\n<script src=\"../.repos/codemirror5/mode/meta.js\"></script>", 1)
# Keep the heading short: the scroll tests depend on where the editor sits
# in the window.
s = s.replace("<h2>Test Suite</h2>", "<h2 title=\"%s\">Test Suite (%d native modes)</h2>" % (", ".join(native), len(native)))
open(os.path.join(here, "native.html"), "w").write(s)
print("native modes:", native)
