// Bridge functions for documents, lines, markers and widgets.

///|
fn install_doc(b : BridgeBuilder) -> Unit {
  b.add(
    "newDoc",
    w5((text, mode, first, sep, dir) => {
      let d = @model.Doc::new(
        text.as_string(),
        mode=@mode.ModeSpec::from_json(mode_json_of(mode)),
        first_line=first.as_int(),
        line_sep?=opt_str_of(sep),
        direction=dir.as_string(),
      )
      JsVal::wrap(d)
    }),
  )
  b.add(
    "docIter",
    w4((mb, from, to, op) => {
      let d = doc_of(mb)
      let f = (l : @model.Line) => op.call1(line_to(l)).truthy()
      if from.is_nullish() {
        d.iter_all(f)
      } else {
        d.iter_range(from.as_int(), to.as_int(), f)
      }
      unit()
    }),
  )
  b.add("docLines", w1(mb => js_str_array(doc_of(mb).get_value_lines())))
  b.add(
    "docSetValue",
    w2((mb, code) => {
      doc_of(mb).set_value(code.as_string())
      unit()
    }),
  )
  b.add(
    "docReplaceRange",
    w5((mb, code, from, to, origin) => {
      doc_of(mb).replace_range(
        code.as_string(),
        pos_of(from),
        to?=if to.is_nullish() { None } else { Some(pos_of(to)) },
        origin?=opt_str_of(origin),
      )
      unit()
    }),
  )
  b.add(
    "docGetRange",
    w3((mb, from, to) => {
      js_str_array(doc_of(mb).get_range_lines(pos_of(from), pos_of(to)))
    }),
  )
  b.add(
    "docGetLine",
    w2((mb, n) => {
      if !n.is_number() {
        return JsVal::undefined()
      }
      match doc_of(mb).get_line(n.as_int()) {
        Some(s) => js_str(s)
        None => JsVal::undefined()
      }
    }),
  )
  b.add(
    "docGetLineHandle",
    w2((mb, n) => {
      if !n.is_number() {
        return JsVal::undefined()
      }
      match doc_of(mb).get_line_handle(n.as_int()) {
        Some(l) => line_to(l)
        None => JsVal::undefined()
      }
    }),
  )
  b.add(
    "docVisualStart",
    w3((mb, n, h) => {
      line_to(doc_of(mb).get_line_handle_visual_start(line_ref_of(n, h)))
    }),
  )
  b.add("docLineCount", w1(mb => js_int(doc_of(mb).line_count())))
  b.add("docFirst", w1(mb => js_int(doc_of(mb).first_line())))
  b.add("docClipPos", w2((mb, pos) => pos_to(doc_of(mb).clip_pos(pos_of(pos)))))
  b.add(
    "docGetCursor",
    w2((mb, which) => pos_to(doc_of(mb).get_cursor(which=which.as_string()))),
  )
  b.add(
    "docListSelections",
    w1(mb => js_array(doc_of(mb).list_selections().map(range_to))),
  )
  b.add(
    "docSomethingSelected",
    w1(mb => js_bool(doc_of(mb).something_selected())),
  )
  b.add(
    "docSetSelection",
    w4((mb, anchor, head, opts) => {
      doc_of(mb).set_selection(
        pos_of(anchor),
        head=pos_of(head),
        scroll=opts_scroll(opts),
        origin?=opts_origin(opts),
        bias?=opts_bias(opts),
      )
      unit()
    }),
  )
  b.add(
    "docExtendSelection",
    w4((mb, head, other, opts) => {
      doc_of(mb).extend_selection(
        pos_of(head),
        other?=if other.is_nullish() { None } else { Some(pos_of(other)) },
        scroll=opts_scroll(opts),
        origin?=opts_origin(opts),
      )
      unit()
    }),
  )
  b.add(
    "docExtendSelections",
    w3((mb, heads, opts) => {
      doc_of(mb).extend_selections(
        Array::makei(heads.length(), i => pos_of(heads.index(i))),
        scroll=opts_scroll(opts),
        origin?=opts_origin(opts),
      )
      unit()
    }),
  )
  b.add(
    "docSetSelections",
    w4((mb, pairs, primary, opts) => {
      let ranges = Array::makei(pairs.length(), i => {
        let p = pairs.index(i)
        @selection.Range::new(pos_of(p.index(0)), pos_of(p.index(1)))
      })
      doc_of(mb).set_selections(
        ranges,
        primary?=opt_int_of(primary),
        scroll=opts_scroll(opts),
        origin?=opts_origin(opts),
      )
      unit()
    }),
  )
  b.add(
    "docAddSelection",
    w4((mb, anchor, head, opts) => {
      doc_of(mb).add_selection(
        pos_of(anchor),
        head=pos_of(head),
        scroll=opts_scroll(opts),
        origin?=opts_origin(opts),
      )
      unit()
    }),
  )
  b.add(
    "docGetSelectionLines",
    w1(mb => {
      let d = doc_of(mb)
      let lines = []
      for r in d.list_selections() {
        for l in d.get_range_lines(r.from(), r.to()) {
          lines.push(l)
        }
      }
      js_str_array(lines)
    }),
  )
  b.add(
    "docGetSelectionsLines",
    w1(mb => {
      let d = doc_of(mb)
      js_array(
        d
        .list_selections()
        .map(r => js_str_array(d.get_range_lines(r.from(), r.to()))),
      )
    }),
  )
  b.add(
    "docReplaceSelections",
    w4((mb, code, collapse, origin) => {
      doc_of(mb).replace_selections(
        str_array_of(code),
        collapse?=opt_str_of(collapse),
        origin?=opt_str_of(origin),
      )
      unit()
    }),
  )
  b.add(
    "docUndo",
    w3((mb, ty, sel_only) => {
      let d = doc_of(mb)
      match (ty.as_string(), sel_only.truthy()) {
        ("undo", false) => d.undo()
        ("redo", false) => d.redo()
        ("undo", true) => d.undo_selection()
        _ => d.redo_selection()
      }
      unit()
    }),
  )
  b.add(
    "docSetExtending",
    w2((mb, v) => {
      doc_of(mb).set_extending(v.truthy())
      unit()
    }),
  )
  b.add("docGetExtending", w1(mb => js_bool(doc_of(mb).get_extending())))
  b.add(
    "docHistorySize",
    w1(mb => {
      let (u, r) = doc_of(mb).history_size()
      let o = JsVal::object()
      o.set("undo", js_int(u))
      o.set("redo", js_int(r))
      o
    }),
  )
  b.add(
    "docClearHistory",
    w1(mb => {
      doc_of(mb).clear_history()
      unit()
    }),
  )
  b.add(
    "docMarkClean",
    w1(mb => {
      doc_of(mb).mark_clean()
      unit()
    }),
  )
  b.add(
    "docChangeGeneration",
    w2((mb, f) => js_int(doc_of(mb).change_generation(force_split=f.truthy()))),
  )
  b.add(
    "docIsClean",
    w2((mb, gen) => js_bool(doc_of(mb).is_clean(gen?=opt_int_of(gen)))),
  )
  b.add(
    "docGetHistory",
    w1(mb => {
      let (done, undone) = doc_of(mb).get_history()
      let o = JsVal::object()
      o.set("done", hist_events_to(done))
      o.set("undone", hist_events_to(undone))
      o
    }),
  )
  b.add(
    "docSetHistory",
    w2((mb, h) => {
      doc_of(mb).set_history(
        hist_events_of(h.get("done")),
        hist_events_of(h.get("undone")),
      )
      unit()
    }),
  )
  b.add(
    "docSetGutterMarker",
    w5((mb, n, h, gutter, value) => {
      opt_line_to(
        doc_of(mb).set_gutter_marker(
          line_ref_of(n, h),
          gutter.as_string(),
          if value.is_nullish() {
            None
          } else {
            Some(@model.ViewNode::of_node(@js.Node::from_jsval(value)))
          },
        ),
      )
    }),
  )
  b.add(
    "docClearGutter",
    w2((mb, g) => {
      doc_of(mb).clear_gutter(g.as_string())
      unit()
    }),
  )
  b.add(
    "docLineInfo",
    w3((mb, n, h) => line_info_to(doc_of(mb).line_info(line_ref_of(n, h)))),
  )
  b.add(
    "docLineClass",
    w6((mb, add, n, h, where_, cls) => {
      let d = doc_of(mb)
      let r = line_ref_of(n, h)
      opt_line_to(
        if add.truthy() {
          d.add_line_class(r, where_.as_string(), cls.as_string())
        } else {
          d.remove_line_class(r, where_.as_string(), cls?=opt_str_of(cls))
        },
      )
    }),
  )
  b.add(
    "docAddLineWidget",
    w5((mb, n, h, node, opts) => {
      let bo = (k : String) => opts.get(k).truthy()
      let w = doc_of(mb).add_line_widget(
        line_ref_of(n, h),
        @model.ViewNode::of_node(@js.Node::from_jsval(node)),
        cover_gutter=bo("coverGutter"),
        no_h_scroll=bo("noHScroll"),
        above=bo("above"),
        handle_mouse_events=bo("handleMouseEvents"),
        insert_at?=opt_int_of(opts.get("insertAt")),
        class_name?=opt_str_of(opts.get("className")),
        height?=if opts.get("height").is_number() {
          Some(opts.get("height").as_double())
        } else {
          None
        },
      )
      widget_to(w)
    }),
  )
  b.add(
    "docMarkText",
    w5((mb, from, to, opts, ty) => {
      let d = doc_of(mb)
      let o = mark_options_of(opts)
      if ty.as_string() == "bookmark" {
        marker_to(
          d.set_bookmark(
            pos_of(from),
            widget?=o.replaced_with,
            insert_left=o.insert_left,
            shared=o.shared,
            handle_mouse_events=o.handle_mouse_events,
          ),
        )
      } else {
        marker_to(d.mark_text(pos_of(from), pos_of(to), options=o))
      }
    }),
  )
  b.add(
    "docFindMarksAt",
    w2((mb, pos) => markers_to(doc_of(mb).find_marks_at(pos_of(pos)))),
  )
  b.add(
    "docFindMarks",
    w4((mb, from, to, filter) => {
      markers_to(
        doc_of(mb).find_marks(
          pos_of(from),
          pos_of(to),
          filter?=if filter.is_function() {
            Some(m => filter.call1(marker_to(m)).truthy())
          } else {
            None
          },
        ),
      )
    }),
  )
  b.add("docGetAllMarks", w1(mb => markers_to(doc_of(mb).get_all_marks())))
  b.add(
    "docPosFromIndex",
    w2((mb, off) => pos_to(doc_of(mb).pos_from_index(off.as_int()))),
  )
  b.add(
    "docIndexFromPos",
    w2((mb, pos) => js_int(doc_of(mb).index_from_pos(pos_of(pos)))),
  )
  b.add(
    "docCopy",
    w2((mb, ch) => JsVal::wrap(doc_of(mb).copy(copy_history=ch.truthy()))),
  )
  b.add(
    "docLinkedDoc",
    w2((mb, opts) => {
      let mode = opts.get("mode")
      JsVal::wrap(
        doc_of(mb).linked_doc(
          shared_hist=opts.get("sharedHist").truthy(),
          from?=opt_int_of(opts.get("from")),
          to?=opt_int_of(opts.get("to")),
          mode?=if mode.is_nullish() {
            None
          } else {
            Some(@mode.ModeSpec::from_json(mode_json_of(mode)))
          },
        ),
      )
    }),
  )
  b.add(
    "docUnlinkDoc",
    w2((mb, other) => {
      doc_of(mb).unlink_doc(doc_of(other))
      unit()
    }),
  )
  b.add(
    "docIterLinked",
    w2((mb, f) => {
      doc_of(mb).iter_linked_docs((d, shared) => {
        ignore(f.call2(doc_to(d), js_bool(shared)))
      })
      unit()
    }),
  )
  b.add("docGetMode", w1(mb => mode_to_js(doc_of(mb).get_mode())))
  b.add(
    "docGetEditor",
    w1(mb => {
      match @core.doc_editor(doc_of(mb)) {
        Some(cm) => ed_to(cm)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "docSplitLines",
    w2((mb, s) => js_str_array(doc_of(mb).split_lines(s.as_string()))),
  )
  b.add("docLineSeparator", w1(mb => js_str(doc_of(mb).line_separator())))
  b.add(
    "docSetDirection",
    w2((mb, d) => {
      doc_of(mb).set_direction(d.as_string())
      unit()
    }),
  )
  b.add("docProp", w2((mb, p) => doc_prop(doc_of(mb), p.as_string())))
  // Lines
  b.add("lineText", w1(mb => js_str(line_of(mb).text())))
  b.add("lineHeight", w1(mb => js_num(line_of(mb).height())))
  b.add(
    "lineNo",
    w1(mb => {
      match line_of(mb).line_no() {
        Some(n) => js_int(n)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "lineSpans",
    w1(mb => {
      let spans = line_of(mb).marked_spans()
      if spans.length() == 0 {
        return JsVal::undefined()
      }
      js_array(
        spans.map(sp => {
          let o = JsVal::object()
          o.set("marker", marker_to(sp.marker()))
          o.set(
            "from",
            match sp.from() {
              Some(f) => js_int(f)
              None => JsVal::null()
            },
          )
          o.set(
            "to",
            match sp.to() {
              Some(t) => js_int(t)
              None => JsVal::null()
            },
          )
          o
        }),
      )
    }),
  )
  b.add(
    "lineWidgets",
    w1(mb => {
      let ws = line_of(mb).widgets()
      if ws.length() == 0 {
        JsVal::undefined()
      } else {
        js_array(ws.map(widget_to))
      }
    }),
  )
  b.add(
    "lineGutterMarkers",
    w1(mb => gutter_markers_to(line_of(mb).gutter_markers())),
  )
  b.add(
    "lineClass",
    w2((mb, w) => {
      let l = line_of(mb)
      js_opt_str(
        match w.as_string() {
          "text" => l.text_class()
          "background" => l.bg_class()
          "gutter" => l.gutter_class()
          _ => l.wrap_class()
        },
      )
    }),
  )
  b.add(
    "lineStateAfter",
    w1(mb => {
      match line_of(mb).state_after() {
        Some(s) => state_to_js(s)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "lineStyles",
    w1(mb => {
      match line_of(mb).styles_array() {
        Some((gen, ends, styles)) => {
          let a = JsVal::array()
          a.push(js_int(gen))
          for i, e in ends {
            a.push(js_int(e))
            a.push(js_opt_str(styles[i]))
          }
          a
        }
        None => JsVal::null()
      }
    }),
  )
  // Markers
  b.add("markerType", w1(mb => js_str(marker_of(mb).type_())))
  b.add("markerId", w1(mb => js_int(marker_of(mb).id())))
  b.add("markerLines", w1(mb => js_array(marker_of(mb).lines().map(line_to))))
  b.add("markerDoc", w1(mb => JsVal::wrap(marker_of(mb).doc())))
  b.add("markerCleared", w1(mb => js_bool(marker_of(mb).explicitly_cleared())))
  b.add(
    "markerParent",
    w1(mb => {
      match marker_of(mb).parent() {
        Some(p) => JsVal::wrap(p)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "markerSubs",
    w1(mb => {
      match marker_of(mb).shared_markers() {
        Some(ms) => markers_to(ms)
        None => JsVal::undefined()
      }
    }),
  )
  b.add(
    "markerPrimary",
    w1(mb => {
      match marker_of(mb).primary() {
        Some(p) => JsVal::wrap(p)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "markerOpt",
    w2((mb, name) => {
      let m = marker_of(mb)
      let o = m.options()
      match name.as_string() {
        "className" => js_opt_str(o.class_name)
        "css" => js_opt_str(o.css)
        "startStyle" => js_opt_str(o.start_style)
        "endStyle" => js_opt_str(o.end_style)
        "title" => js_opt_str(o.title)
        "attributes" =>
          match o.attributes {
            Some(a) => {
              let x = JsVal::object()
              for k, v in a {
                x.set(k, js_str(v))
              }
              x
            }
            None => JsVal::undefined()
          }
        "inclusiveLeft" => js_bool(o.inclusive_left)
        "inclusiveRight" => js_bool(o.inclusive_right)
        "selectLeft" =>
          match o.select_left {
            Some(v) => js_bool(v)
            None => JsVal::undefined()
          }
        "selectRight" =>
          match o.select_right {
            Some(v) => js_bool(v)
            None => JsVal::undefined()
          }
        "atomic" => js_bool(o.is_atomic)
        "collapsed" => js_bool(o.collapsed)
        "clearOnEnter" => js_bool(o.clear_on_enter)
        "clearWhenEmpty" => js_bool(o.clear_when_empty)
        "handleMouseEvents" => js_bool(o.handle_mouse_events)
        "readOnly" => js_bool(o.read_only)
        "addToHistory" => js_bool(o.add_to_history)
        "shared" => js_bool(o.shared)
        "insertLeft" => js_bool(o.insert_left)
        "widgetNode" =>
          match o.widget_node {
            Some(n) => n.node().to_jsval()
            None => JsVal::undefined()
          }
        "replacedWith" =>
          match o.replaced_with {
            Some(n) => n.node().to_jsval()
            None => JsVal::undefined()
          }
        "height" =>
          match m.widget_height() {
            Some(h) => js_num(h)
            None => JsVal::undefined()
          }
        _ => JsVal::undefined()
      }
    }),
  )
  b.add(
    "markerClear",
    w1(mb => {
      marker_of(mb).clear()
      unit()
    }),
  )
  b.add(
    "markerFind",
    w3((mb, side, line_obj) => {
      let m = marker_of(mb)
      let by_obj = line_obj.truthy()
      let side = if side.is_number() {
        side.as_int()
      } else if m.type_() == "bookmark" {
        1
      } else {
        0
      }
      if side == 0 {
        if by_obj {
          match (m.find_line(-1), m.find_line(1)) {
            (Some((fl, fc)), Some((tl, tc))) => {
              let o = JsVal::object()
              let f = j("Pos").call2(line_to(fl), js_int(fc))
              let t = j("Pos").call2(line_to(tl), js_int(tc))
              o.set("from", f)
              o.set("to", t)
              o
            }
            _ => JsVal::undefined()
          }
        } else {
          match m.find_range() {
            Some((f, t)) => {
              let o = JsVal::object()
              o.set("from", pos_to(f))
              o.set("to", pos_to(t))
              o
            }
            None => JsVal::undefined()
          }
        }
      } else if by_obj {
        match m.find_line(side) {
          Some((l, ch)) => j("Pos").call2(line_to(l), js_int(ch))
          None => JsVal::undefined()
        }
      } else {
        match m.find_side(side) {
          Some(p) => pos_to(p)
          None => JsVal::undefined()
        }
      }
    }),
  )
  b.add(
    "markerChanged",
    w1(mb => {
      marker_of(mb).changed()
      unit()
    }),
  )
  // Widgets
  b.add("widgetNode", w1(mb => widget_of(mb).node().node().to_jsval()))
  b.add(
    "widgetLine",
    w1(mb => {
      match widget_of(mb).line() {
        Some(l) => JsVal::wrap(l)
        None => JsVal::null()
      }
    }),
  )
  b.add(
    "widgetHeight",
    w1(mb => {
      match widget_of(mb).height() {
        Some(h) => js_num(h)
        None => JsVal::undefined()
      }
    }),
  )
  b.add("widgetDoc", w1(mb => JsVal::wrap(widget_of(mb).doc())))
  b.add(
    "widgetClear",
    w1(mb => {
      widget_of(mb).clear()
      unit()
    }),
  )
  b.add(
    "widgetChanged",
    w1(mb => {
      widget_of(mb).changed()
      unit()
    }),
  )
  b.add(
    "widgetOpt",
    w2((mb, name) => {
      let w = widget_of(mb)
      match name.as_string() {
        "coverGutter" => js_bool(w.cover_gutter())
        "noHScroll" => js_bool(w.no_h_scroll())
        "above" => js_bool(w.above())
        "handleMouseEvents" => js_bool(w.handle_mouse_events())
        "insertAt" =>
          match w.insert_at() {
            Some(i) => js_int(i)
            None => JsVal::undefined()
          }
        "className" => js_opt_str(w.class_name())
        _ => JsVal::undefined()
      }
    }),
  )
}
