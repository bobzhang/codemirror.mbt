// Bridge functions for modes, keymaps, commands, helpers, and utilities.

///|
fn install_misc(b : BridgeBuilder) -> Unit {
  b.add(
    "listen",
    w3((kind, mb, ty) => {
      listen(kind.as_string(), mb, ty.as_string())
      unit()
    }),
  )
  b.add(
    "unlisten",
    w3((kind, mb, ty) => {
      unlisten(kind.as_string(), mb, ty.as_string())
      unit()
    }),
  )
  // Modes
  b.add(
    "defineJsMode",
    w1(name => {
      define_js_mode(name.as_string())
      unit()
    }),
  )
  b.add(
    "defineMime",
    w2((mime, spec) => {
      @mode.define_mime(
        mime.as_string(),
        @mode.ModeSpec::from_json(json_of(spec)),
      )
      unit()
    }),
  )
  b.add(
    "mimeSpecs",
    w0(() => {
      let o = JsVal::object()
      for name in @mode.mime_names() {
        match @mode.mime_spec(name) {
          Some(spec) =>
            o.set(
              name,
              if spec.options.is_empty() {
                js_str(spec.name)
              } else {
                js_of_json(spec.to_json())
              },
            )
          None => ()
        }
      }
      o
    }),
  )
  b.add("hasMbMode", w1(name => js_bool(@mode.has_mode(name.as_string()))))
  b.add(
    "getMbMode",
    w2((options, spec) => {
      let iu = options.get("indentUnit")
      let ts = options.get("tabSize")
      let config = @mode.ModeConfig::new(
        indent_unit=if iu.is_number() { iu.as_int() } else { 2 },
        tab_size=if ts.is_number() { ts.as_int() } else { 4 },
      )
      mode_to_js(
        @mode.get_mode(config, @mode.ModeSpec::from_json(json_of(spec))),
      )
    }),
  )
  b.add(
    "extendMode",
    w2((name, props) => {
      match json_of(props) {
        Object(o) => {
          let m = Map([])
          for k, v in o {
            m[k] = v
          }
          @mode.extend_mode(name.as_string(), m)
        }
        _ => ()
      }
      unit()
    }),
  )
  // Commands
  b.add("commandNames", w0(() => js_str_array(@core.command_names())))
  b.add(
    "runCommand",
    w2((mb, name) => {
      let cm = ed_of(mb)
      match @core.get_command(name.as_string()) {
        Some(f) => f(cm) catch { _ => return j("Pass") }
        None => ()
      }
      unit()
    }),
  )
  // Keymaps
  b.add("keyMapNames", w0(() => js_str_array(@core.key_map_names())))
  b.add("exportKeyMap", w1(name => export_key_map(name.as_string())))
  b.add(
    "keyName",
    w2((e, no_shift) => {
      match
        @core.key_name(@js.Event::from_jsval(e), no_shift=no_shift.truthy()) {
        Some(n) => js_str(n)
        None => js_bool(false)
      }
    }),
  )
  b.add(
    "keyNameOfCode",
    w1(code => js_opt_str(@core.key_name_of_code(code.as_int()))),
  )
  b.add(
    "keyNames",
    w0(() => {
      let o = JsVal::object()
      for code in 0..<65536 {
        match @core.key_name_of_code(code) {
          Some(n) => o.set(code.to_string(), js_str(n))
          None => ()
        }
      }
      o
    }),
  )
  // Helpers
  b.add(
    "registerHelper",
    w3((ty, name, value) => {
      @core.register_helper(ty.as_string(), name.as_string(), value)
      unit()
    }),
  )
  b.add(
    "registerGlobalHelper",
    w4((ty, name, pred, value) => {
      @core.register_global_helper(
        ty.as_string(),
        name.as_string(),
        (mode, cm) => pred.call2(mode_to_js(mode), ed_to(cm)).truthy(),
        value,
      )
      unit()
    }),
  )
  // Utilities
  b.add(
    "isWordChar",
    w1(ch => js_bool(@commands.is_word_char_basic(ch.as_string()))),
  )
  b.add(
    "findColumn",
    w3((s, goal, tab) => {
      js_int(@mode.find_column(s.as_string(), goal.as_int(), tab.as_int()))
    }),
  )
  b.add(
    "addClass",
    w2((n, c) => {
      @core.add_class(@js.Node::from_jsval(n), c.as_string())
      unit()
    }),
  )
  b.add(
    "rmClass",
    w2((n, c) => {
      @core.rm_class(@js.Node::from_jsval(n), c.as_string())
      unit()
    }),
  )
}

///|
/// Install the JavaScript API, returning the `CodeMirror` constructor, and
/// also storing it as `globalThis.CodeMirror`.
pub fn install_global() -> JsVal {
  if !j_ref.val.is_nullish() {
    return j("CodeMirror")
  }
  @core.ensure_core_initialized()
  let bridge = install()
  j_ref.val = install_api(bridge)
  // Route command and keymap lookups through the JS registries.
  @core.set_command_resolver(name => {
    let f = j("lookupJsCommand").call1(js_str(name))
    if f.is_function() {
      Some(cm => {
        if j("callCommand").call2(f, JsVal::wrap(cm)).truthy() {
          raise @commands.Pass
        }
      })
    } else {
      None
    }
  })
  // Let MoonBit modes use mode/meta.js (CodeMirror.findModeByName) if loaded.
  @mode.set_mode_name_resolver(name => {
    let f = j("CodeMirror").get("findModeByName")
    if !f.is_function() {
      return None
    }
    let found = f.call1(js_str(name))
    if found.is_nullish() {
      None
    } else if found.get("mime").is_string() {
      Some(found.get("mime").as_string())
    } else if found.get("mimes").is_array() {
      Some(found.get("mimes").index(0).as_string())
    } else {
      None
    }
  })
  // Let native modes reach JavaScript values in specs (hooks, regexps).
  @mode.set_foreign_bridge({
    deref: v => {
      match v {
        Object({ "$jsref": Number(n, ..), .. }) =>
          Some(j("deref").call1(js_int(n.to_int())))
        _ => None
      }
    },
    call: (f, stream, state, args) => {
      let js = js_stream_for(stream)
      let all = [js, state_to_js(state)]
      all.append(args)
      let r = f.apply(js_array(all))
      sync_stream_out(js, stream)
      r
    },
  })
  @core.set_keymap_resolver(name => {
    let m = j("keyMap").call1(js_str(name))
    if m.is_nullish() {
      None
    } else {
      Some(keymap_of_js(m))
    }
  })
  let cm = j("CodeMirror")
  @js.global_this().set("CodeMirror", cm)
  run_installers(cm)
  cm
}
