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
s = s.replace("<h2>Test Suite</h2>", "<h2>Test Suite (native MoonBit modes: %s)</h2>" % ", ".join(native))
open(os.path.join(here, "native.html"), "w").write(s)
print("native modes:", native)
