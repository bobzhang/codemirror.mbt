// Installing the JavaScript API.

///|
extern "js" fn define_accessor(
  o : JsVal,
  name : String,
  get : () -> JsVal,
  set : (JsVal) -> Unit,
) -> Unit = "(o, n, g, s) => Object.defineProperty(o, n, {get: g, set: s, configurable: true})"

///|
let special_options : Array[String] = [
  "extraKeys", "lineNumberFormatter", "specialCharPlaceholder", "configureMouse",
  "specialChars",
]

///|
fn mode_json_of(v : JsVal) -> Json {
  if v.is_nullish() {
    Json::string("null")
  } else if v.is_string() {
    Json::string(v.as_string())
  } else {
    json_of(j("specToJson").call1(v))
  }
}

///|
// An editor-level mode spec can contain a foreign regexp or a callback.
fn mode_option_of_js(name : String, value : JsVal) -> Json {
  if name == "bracesMode" {
    if value.truthy() {
      mode_json_of(value)
    } else {
      Json::null()
    }
  } else {
    rich_json_of(value)
  }
}

///|
fn apply_special_option(
  options : @core.Options,
  name : String,
  v : JsVal,
) -> Unit {
  match name {
    "extraKeys" =>
      options.extra_keys = if v.is_nullish() {
        None
      } else if v.is_string() {
        @core.get_key_map_by_name(v.as_string())
      } else {
        Some(keymap_of_js(v))
      }
    "lineNumberFormatter" =>
      if v.is_function() {
        options.line_number_formatter = i => v.call1(js_int(i)).as_string()
      }
    "specialCharPlaceholder" =>
      if v.is_function() {
        options.special_char_placeholder = ch => {
          @js.Node::from_jsval(v.call1(js_str(ch)))
        }
      }
    "configureMouse" =>
      options.configure_mouse = if v.is_function() {
        Some(fn(cm, repeat, e) {
          let r = v.call3(ed_to(cm), js_str(repeat), e.to_jsval())
          let unit = r.get("unit")
          let ob = (k : String, d : Bool) => {
            let x = r.get(k)
            if x.is_nullish() {
              d
            } else {
              x.truthy()
            }
          }
          {
            unit: if unit.is_string() {
              unit.as_string()
            } else {
              ""
            },
            unit_fn: if unit.is_function() {
              Some((cm, pos) => {
                let res = unit.call2(ed_to(cm), pos_to(pos))
                (pos_of(res.get("from")), pos_of(res.get("to")))
              })
            } else {
              None
            },
            extending: ob("extend", e.shift_key()),
            add_new: ob(
              "addNew",
              if @core.mac {
                e.meta_key()
              } else {
                e.ctrl_key()
              },
            ),
            move_on_drag: ob(
              "moveOnDrag",
              !(if @core.mac { e.alt_key() } else { e.ctrl_key() }),
            ),
          }
        })
      } else {
        None
      }
    "specialChars" =>
      if v.is_regexp() {
        let re = @js.RegExp::from_jsval(v)
        options.special_chars = if re.global() {
          re
        } else {
          @js.RegExp::new(re.source(), flags=re.flags() + "g")
        }
      }
    _ => ()
  }
}

///|
let init_hook_installed : Ref[Bool] = { val: false, }

///|
fn create_editor(place : JsVal, options : JsVal, doc_mb : JsVal) -> JsVal {
  if !init_hook_installed.val {
    init_hook_installed.val = true
    @core.define_init_hook(cm => ignore(j("initEditor").call1(JsVal::wrap(cm))))
  }
  let core_names = @core.all_option_names()
  let ext_names = @core.ext_option_names()
  let config = Map([])
  for k in options.keys() {
    let v = options.get(k)
    if k == "mode" {
      config[k] = mode_json_of(v)
    } else if k == "value" {
      if v.is_string() {
        config[k] = Json::string(v.as_string())
      }
    } else if ext_names.contains(k) {
      config[k] = rich_json_of(v)
    } else if core_names.contains(k) ||
      k == "pasteLinesPerSelection" ||
      k == "lineWiseCopyCut" ||
      k == "selectionsMayTouch" ||
      k == "historyEventDelay" ||
      k == "pollInterval" ||
      k == "workTime" ||
      k == "workDelay" ||
      k == "cursorBlinkRate" ||
      k == "cursorScrollMargin" ||
      k == "smartIndent" ||
      k == "indentWithTabs" ||
      k == "electricChars" ||
      k == "rtlMoveVisually" ||
      k == "wholeLineUpdateBefore" ||
      k == "resetSelectionOnContextMenu" ||
      k == "allowDropFileTypes" ||
      k == "inputStyle" ||
      k == "autofocus" ||
      k == "addModeClass" ||
      k == "maxHighlightLength" {
      if !v.is_function() && !v.is_regexp() {
        config[k] = json_of(v)
      }
    } else if !special_options.contains(k) {
      // Extra editor options are visible to embedded mode factories.
      config[k] = mode_option_of_js(k, v)
    }
  }
  let place_fn = if place.is_nullish() {
    None
  } else {
    Some(fn(n : @js.Node) { ignore(place.call1(n.to_jsval())) })
  }
  let cm = @core.Editor::new(
    place_fn,
    config=Json::object(config),
    doc?=if doc_mb.is_nullish() { None } else { Some(doc_of(doc_mb)) },
    setup=opts => {
      for name in special_options {
        if options.has(name) || !options.get(name).is_nullish() {
          apply_special_option(opts, name, options.get(name))
        }
      }
    },
  )
  JsVal::wrap(cm)
}

///|
fn set_option(cm : @core.Editor, name : String, v : JsVal) -> Unit {
  if special_options.contains(name) {
    match name {
      "extraKeys" => {
        apply_special_option(cm.options(), name, v)
        cm.set_extra_keys(cm.options().extra_keys)
      }
      "lineNumberFormatter" =>
        if v.is_function() {
          cm.set_line_number_formatter(i => v.call1(js_int(i)).as_string())
        }
      "specialCharPlaceholder" =>
        if v.is_function() {
          cm.set_special_char_placeholder(ch => {
            @js.Node::from_jsval(v.call1(js_str(ch)))
          })
        }
      "specialChars" =>
        if v.is_regexp() {
          let re = @js.RegExp::from_jsval(v)
          cm.set_special_chars(re)
        }
      _ => apply_special_option(cm.options(), name, v)
    }
  } else if name == "mode" {
    cm.set_option(name, mode_json_of(v))
  } else if name == "bracesMode" {
    cm.set_option(name, mode_option_of_js(name, v))
  } else if @core.ext_option_names().contains(name) {
    cm.set_option(name, rich_json_of(v))
  } else {
    cm.set_option(name, json_of(v))
  }
}

///|
fn cur_op_to(cm : @core.Editor) -> JsVal {
  match cm.cur_op() {
    None => JsVal::null()
    Some(op) => {
      let o = JsVal::object()
      o.set("id", js_int(op.id()))
      o.set("cm", ed_to(cm))
      define_accessor(o, "forceUpdate", () => js_bool(false), v => {
        if v.truthy() {
          op.set_force_update()
        }
      })
      define_accessor(o, "selectionChanged", () => js_bool(false), v => {
        if v.truthy() {
          op.set_selection_changed()
        }
      })
      o
    }
  }
}

///|
fn sel_to(s : @core.Selection) -> JsVal {
  // Preserve identity: selections are immutable, so cache the JS object.
  let holder = JsVal::wrap(s)
  let cached = holder.get("__js")
  if !cached.is_nullish() {
    return cached
  }
  let o = JsVal::object()
  holder.set_hidden("__js", o)
  let ranges = js_array(s.ranges().map(range_to))
  o.set("ranges", ranges)
  o.set("primIndex", js_int(s.prim_index()))
  o.set("primary", w0(() => ranges.index(s.prim_index())))
  o.set("somethingSelected", w0(() => js_bool(s.something_selected())))
  o
}

///|
fn doc_prop(d : @core.Doc, prop : String) -> JsVal {
  match prop {
    "first" => js_int(d.first_line())
    "size" => js_int(d.size())
    "height" => js_num(d.height())
    "scrollTop" => js_num(d.scroll_top())
    "scrollLeft" => js_num(d.scroll_left())
    "cantEdit" => js_bool(d.cant_edit)
    "id" => js_int(d.id())
    "direction" => js_str(d.direction())
    "modeOption" =>
      j("specFromJson").call1(js_of_json(d.mode_option().to_json()))
    "mode" => mode_to_js(d.get_mode())
    "lineSep" => js_opt_str(d.line_sep)
    "cleanGeneration" => js_int(d.clean_generation)
    "extend" => js_bool(d.get_extending())
    "history" => {
      let h = d.history()
      let o = JsVal::object()
      o.set("done", hist_events_to(h.done()))
      o.set("undone", hist_events_to(h.undone()))
      o.set("generation", js_int(h.generation()))
      o.set("undoDepth", js_int(h.undo_depth()))
      o.set("lastSelOrigin", js_opt_str(h.last_sel_origin()))
      o
    }
    "sel" => sel_to(d.selection())
    "linked" => js_array([])
    "cm" =>
      match d.get_editor() {
        Some(cm) => ed_to(cm)
        None => JsVal::null()
      }
    _ => JsVal::undefined()
  }
}

///|
fn line_info_to(info : @core.LineInfo?) -> JsVal {
  match info {
    None => JsVal::null()
    Some(i) => {
      let o = JsVal::object()
      o.set("line", js_int(i.line))
      o.set("handle", line_to(i.handle))
      o.set("text", js_str(i.text))
      o.set("gutterMarkers", gutter_markers_to(i.gutter_markers))
      o.set("textClass", js_opt_str(i.text_class))
      o.set("bgClass", js_opt_str(i.bg_class))
      o.set("wrapClass", js_opt_str(i.wrap_class))
      o.set(
        "widgets",
        match i.widgets {
          Some(ws) => js_array(ws.map(widget_to))
          None => JsVal::null()
        },
      )
      o
    }
  }
}

///|
fn gutter_markers_to(m : Map[String, @js.Node]?) -> JsVal {
  match m {
    None => JsVal::null()
    Some(m) => {
      let o = JsVal::object()
      for k, v in m {
        o.set(k, v.to_jsval())
      }
      o
    }
  }
}

///|
fn install() -> JsVal {
  let b : BridgeBuilder = { obj: JsVal::object(), }
  // Editor creation and options
  b.add("create", w3(create_editor))
  b.add(
    "coreOptionNames",
    w0(() => {
      let names = @core.all_option_names()
      names.append(@core.ext_option_names())
      js_str_array(names)
    }),
  )
  b.add("extOptionNames", w0(() => js_str_array(@core.ext_option_names())))
  b.add(
    "defaultOption",
    w1(name => js_of_json(@core.Options::default().get_json(name.as_string()))),
  )
  b.add(
    "defaultSpecialCharPlaceholder",
    w1(ch => @core.default_special_char_placeholder(ch.as_string()).to_jsval()),
  )
  b.add(
    "cmSetOption",
    w3((mb, name, v) => {
      set_option(ed_of(mb), name.as_string(), v)
      unit()
    }),
  )
  b.add(
    "cmGetOption",
    w2((mb, name) => js_of_json(ed_of(mb).get_option(name.as_string()))),
  )
  b.add("cmDoc", w1(mb => JsVal::wrap(ed_of(mb).get_doc())))
  b.add("cmDisplay", w1(mb => display_to(ed_of(mb))))
  b.add("cmCurOp", w1(mb => cur_op_to(ed_of(mb))))
  b.add(
    "cmFocus",
    w1(mb => {
      ed_of(mb).focus()
      unit()
    }),
  )
  b.add(
    "cmAddKeyMap",
    w3((mb, map, bottom) => {
      ed_of(mb).add_key_map(keymap_of_js(map), bottom=bottom.truthy())
      unit()
    }),
  )
  b.add(
    "cmRemoveKeyMap",
    w2((mb, map) => {
      let cm = ed_of(mb)
      if map.is_string() {
        js_bool(cm.remove_key_map_named(map.as_string()))
      } else {
        js_bool(cm.remove_key_map(keymap_of_js(map)))
      }
    }),
  )
  b.add(
    "cmAddOverlay",
    w5((mb, mode, spec, is_opaque, priority) => {
      let m = mode_of_js(mode)
      JsVal::wrap(m).set_hidden("__spec", spec)
      ed_of(mb).add_overlay(
        m,
        is_opaque=is_opaque.truthy(),
        priority=priority.as_int(),
      )
      unit()
    }),
  )
  b.add(
    "cmRemoveOverlay",
    w2((mb, spec) => {
      let cm = ed_of(mb)
      for o in cm.state().overlays() {
        let m = o.mode()
        let s = JsVal::wrap(m).get("__spec")
        if s.strict_eq(spec) ||
          (
            spec.is_string() &&
            (
              m.name == spec.as_string() ||
              (!s.is_nullish() && s.get("name").strict_eq(spec))
            )
          ) {
          cm.remove_overlay(m)
          break
        }
      }
      unit()
    }),
  )
  b.add(
    "cmIndentLine",
    w4((mb, n, dir, aggressive) => {
      ed_of(mb).indent_line(
        n.as_int(),
        dir=dir.as_string(),
        aggressive=aggressive.truthy(),
      )
      unit()
    }),
  )
  b.add(
    "cmIndentSelection",
    w2((mb, how) => {
      ed_of(mb).indent_selection(how.as_string())
      unit()
    }),
  )
  b.add(
    "cmGetTokenAt",
    w3((mb, pos, precise) => {
      token_to(ed_of(mb).get_token_at(pos_of(pos), precise=precise.truthy()))
    }),
  )
  b.add(
    "cmGetLineTokens",
    w3((mb, line, precise) => {
      js_array(
        ed_of(mb)
        .get_line_tokens(line.as_int(), precise=precise.truthy())
        .map(token_to),
      )
    }),
  )
  b.add(
    "cmGetTokenTypeAt",
    w2((mb, pos) => js_opt_str(ed_of(mb).get_token_type_at(pos_of(pos)))),
  )
  b.add(
    "cmGetModeAt",
    w2((mb, pos) => mode_to_js(ed_of(mb).get_mode_at(pos_of(pos)))),
  )
  b.add(
    "cmGetHelpers",
    w3((mb, pos, ty) => {
      js_array(ed_of(mb).get_helpers(pos_of(pos), ty.as_string()))
    }),
  )
  b.add(
    "cmGetStateAfter",
    w3((mb, line, precise) => {
      state_to_js(
        ed_of(mb).get_state_after(
          line?=opt_int_of(line),
          precise=precise.truthy(),
        ),
      )
    }),
  )
  b.add(
    "cmCursorCoords",
    w4((mb, which, pos, mode) => {
      let cm = ed_of(mb)
      let mode = mode.as_string()
      coords_to(
        match which.as_int() {
          0 => cm.cursor_coords(mode~)
          1 => cm.cursor_coords(start=true, mode~)
          2 => cm.cursor_coords(start=false, mode~)
          _ => cm.cursor_coords(pos=pos_of(pos), mode~)
        },
      )
    }),
  )
  b.add(
    "cmCharCoords",
    w3((mb, pos, mode) => {
      coords_to(ed_of(mb).char_coords(pos_of(pos), mode=mode.as_string()))
    }),
  )
  b.add(
    "cmCoordsChar",
    w4((mb, left, top, mode) => {
      pos_to(
        ed_of(mb).coords_char(
          left.as_double(),
          top.as_double(),
          mode=mode.as_string(),
        ),
      )
    }),
  )
  b.add(
    "cmLineAtHeight",
    w3((mb, h, mode) => {
      js_int(ed_of(mb).line_at_height(h.as_double(), mode=mode.as_string()))
    }),
  )
  b.add(
    "cmHeightAtLine",
    w5((mb, n, handle, mode, iw) => {
      js_num(
        ed_of(mb).height_at_line(
          line_ref_of(n, handle),
          mode=mode.as_string(),
          include_widgets=iw.truthy(),
        ),
      )
    }),
  )
  b.add(
    "cmDefaultTextHeight",
    w1(mb => js_num(ed_of(mb).default_text_height())),
  )
  b.add("cmDefaultCharWidth", w1(mb => js_num(ed_of(mb).default_char_width())))
  b.add(
    "cmGetViewport",
    w1(mb => {
      let (from, to) = ed_of(mb).get_viewport()
      let o = JsVal::object()
      o.set("from", js_int(from))
      o.set("to", js_int(to))
      o
    }),
  )
  b.add(
    "cmAddWidget",
    w6((mb, pos, node, scroll, vert, horiz) => {
      ed_of(mb).add_widget(
        pos_of(pos),
        @js.Node::from_jsval(node),
        scroll=scroll.truthy(),
        vert=vert.as_string(),
        horiz=horiz.as_string(),
      )
      unit()
    }),
  )
  b.add(
    "cmTrigger",
    w3((mb, ty, e) => {
      ed_of(mb).trigger_event(ty.as_string(), @js.Event::from_jsval(e))
      unit()
    }),
  )
  b.add(
    "cmTriggerElectric",
    w2((mb, text) => {
      ed_of(mb).trigger_electric(text.as_string())
      unit()
    }),
  )
  b.add(
    "cmFindPosH",
    w5((mb, from, amount, unit_, visually) => {
      pos_to(
        ed_of(mb).find_pos_h(
          pos_of(from),
          amount.as_int(),
          unit_.as_string(),
          visually=visually.truthy(),
        ),
      )
    }),
  )
  b.add(
    "cmMoveH",
    w3((mb, dir, unit_) => {
      ed_of(mb).move_h(dir.as_int(), unit_.as_string())
      unit()
    }),
  )
  b.add(
    "cmDeleteH",
    w3((mb, dir, unit_) => {
      ed_of(mb).delete_h(dir.as_int(), unit_.as_string())
      unit()
    }),
  )
  b.add(
    "cmFindPosV",
    w5((mb, from, amount, unit_, goal) => {
      pos_to(
        ed_of(mb).find_pos_v(
          pos_of(from),
          amount.as_int(),
          unit_.as_string(),
          goal_column?=if goal.is_number() {
            Some(goal.as_double())
          } else {
            None
          },
        ),
      )
    }),
  )
  b.add(
    "cmMoveV",
    w3((mb, dir, unit_) => {
      ed_of(mb).move_v(dir.as_int(), unit_.as_string())
      unit()
    }),
  )
  b.add(
    "cmFindWordAt",
    w2((mb, pos) => range_to(ed_of(mb).find_word_at(pos_of(pos)))),
  )
  b.add(
    "cmToggleOverwrite",
    w2((mb, v) => {
      if v.is_nullish() {
        ed_of(mb).toggle_overwrite()
      } else {
        ed_of(mb).toggle_overwrite(value=v.truthy())
      }
      unit()
    }),
  )
  b.add("cmHasFocus", w1(mb => js_bool(ed_of(mb).has_focus())))
  b.add("cmIsReadOnly", w1(mb => js_bool(ed_of(mb).is_read_only())))
  b.add(
    "cmScrollTo",
    w3((mb, x, y) => {
      ed_of(mb).scroll_to(
        x?=if x.is_number() { Some(x.as_double()) } else { None },
        y?=if y.is_number() { Some(y.as_double()) } else { None },
      )
      unit()
    }),
  )
  b.add(
    "cmGetScrollInfo",
    w1(mb => {
      let s = ed_of(mb).get_scroll_info()
      let o = JsVal::object()
      o.set("left", js_num(s.left))
      o.set("top", js_num(s.top))
      o.set("height", js_num(s.height))
      o.set("width", js_num(s.width))
      o.set("clientHeight", js_num(s.client_height))
      o.set("clientWidth", js_num(s.client_width))
      o
    }),
  )
  b.add(
    "cmScrollIntoView",
    w4((mb, from, to, margin) => {
      let cm = ed_of(mb)
      let margin = if margin.is_number() {
        Some(margin.as_double())
      } else {
        None
      }
      if from.is_nullish() {
        cm.scroll_into_view(margin?)
      } else {
        cm.scroll_range_into_view(
          pos_of(from),
          pos_of(to),
          margin=margin.unwrap_or(0.0),
        )
      }
      unit()
    }),
  )
  b.add(
    "cmScrollCoordsIntoView",
    w4((mb, from, to, margin) => {
      let cm = ed_of(mb)
      let g = (o : JsVal, k : String) => {
        let v = o.get(k)
        if v.is_number() {
          v.as_double()
        } else {
          0.0
        }
      }
      let rect = @core.Coords::new(
        if g(from, "left") < g(to, "left") {
          g(from, "left")
        } else {
          g(to, "left")
        },
        if g(from, "right") > g(to, "right") {
          g(from, "right")
        } else {
          g(to, "right")
        },
        if g(from, "top") < g(to, "top") {
          g(from, "top")
        } else {
          g(to, "top")
        },
        if g(from, "bottom") > g(to, "bottom") {
          g(from, "bottom")
        } else {
          g(to, "bottom")
        },
      )
      cm.scroll_coords_into_view(rect, margin=margin.as_double())
      unit()
    }),
  )
  b.add(
    "cmSetSize",
    w3((mb, w, h) => {
      ed_of(mb).set_size(width?=opt_str_of(w), height?=opt_str_of(h))
      unit()
    }),
  )
  b.add(
    "cmStartOperation",
    w1(mb => {
      ed_of(mb).start_operation()
      unit()
    }),
  )
  b.add(
    "cmEndOperation",
    w1(mb => {
      ed_of(mb).end_operation()
      unit()
    }),
  )
  b.add(
    "cmRefresh",
    w1(mb => {
      ed_of(mb).refresh()
      unit()
    }),
  )
  b.add("cmSwapDoc", w2((mb, d) => JsVal::wrap(ed_of(mb).swap_doc(doc_of(d)))))
  b.add("cmGetInputField", w1(mb => ed_of(mb).get_input_field().to_jsval()))
  b.add("cmGetWrapper", w1(mb => ed_of(mb).get_wrapper_element().to_jsval()))
  b.add("cmGetScroller", w1(mb => ed_of(mb).get_scroller_element().to_jsval()))
  b.add("cmGetGutters", w1(mb => ed_of(mb).get_gutter_element().to_jsval()))
  install_doc(b)
  install_misc(b)
  b.obj
}
