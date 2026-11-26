# Generates api_js.mbt from api.js (MoonBit externs need inline JS).
import os
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "api.js")).read().rstrip("\n").split("\n")
out = ["// GENERATED from api.js by gen.py. Do not edit.", "", "///|",
       'extern "js" fn install_api(bridge : @js.JsVal) -> @js.JsVal =']
out += ["  #|" + l for l in src]
open(os.path.join(here, "api_js.mbt"), "w").write("\n".join(out) + "\n")
