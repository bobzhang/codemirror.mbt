# Refreshes the list of native modes in README.md.
import os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = os.path.join(root, "README.md")
s = open(p).read()
modes = sorted(d for d in os.listdir(os.path.join(root, "modes")) if os.path.isdir(os.path.join(root, "modes", d)))
start = s.index("- **Native MoonBit modes**")
line_end = s.index("  Notes:", start)
s = s[:start] + "- **Native MoonBit modes** (%d of upstream's 121, in `modes/`):\n  %s.\n" % (len(modes), ", ".join("`%s`" % m for m in modes)) + s[line_end:]
open(p, "w").write(s)
