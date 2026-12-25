///|
priv enum Child {
  JsChild(@javascript.State)
  XmlChild(@xml.State)
}

///|
struct State {
  routing : Routing[Child]
}

///|
let xml_options : Map[String, Json] = {
  "allowMissing": true,
  "multilineTagIndentPastTag": false,
  "allowMissingTagName": true,
}

///|
/// Start a JSX or TSX document. Embedded tags and expressions retain the
/// enclosing parser and its indentation.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  typescript~ : Bool = false,
  indent_unit~ : Int32 = 2,
) -> State {
  let js = @javascript.State::new(
    dialect=if typescript { TypeScript } else { JavaScript },
    indent_unit~,
  )
  let xml = base_indent => {
    @xml.State::new(options=xml_options, indent_unit~, base_indent~)
  }
  let routing : Routing[Child] = {
    tag_end: None,
    generics: None,
    frame: { child: JsChild(js), section: JavaScript(None), prev: None, },
    enter_xml: (child, _) => {
      match child {
        JsChild(s) => XmlChild(xml(s.indentation("").unwrap_or(0)))
        XmlChild(s) => {
          s.skip_attribute()
          XmlChild(xml(s.indent("", ignore_tag=true).unwrap_or(0)))
        }
      }
    },
    skip_expression: child => if child is JsChild(s) { s.skip_expression() },
    enter_js: (frame, ends_tag) => {
      guard frame.child is XmlChild(x) else {
        abort("JSX expression requires an XML parent")
      }
      x.skip_attribute()
      let base = expression_indent(
        x.indent("", ignore_tag=true).unwrap_or(0),
        indent_unit,
        frame.section is Tag,
        ends_tag,
        x.in_element(),
        () => x.element_starts_line(),
        () => {
          match frame.prev {
            Some({ child: JsChild(j), .. }) => Some(j.lexical_indent())
            _ => None
          }
        },
      )
      JsChild(js.fresh(base~))
    },
    xml_open: child => child is XmlChild(x) && x.in_element(),
  }
  { routing, }
}

///|
/// Highlight one physical line, using UTF-16 offsets on scalar boundaries.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let routing = self.routing
  let mut active : (Frame[Child], (Int32) -> (Int32, String?))? = None
  @tokenizer.spans(line, pos => {
    while true {
      let frame = routing.frame
      match
        routing.before(
          frame,
          line,
          pos,
          (child, is_tag) => {
            child is JsChild(j) && j.expression_allowed(line, pos) && is_tag()
          },
          ends_tag=() => routing.closes_tag_at_eol(line, pos),
        ) {
        Switch => continue
        Comment(next) => break (next, Some("comment"))
        Delegate => {
          let read = match active {
            Some((f, read)) if physical_equal(f, frame) => read
            _ => {
              let read = match frame.child {
                JsChild(j) => j.line_reader(source)
                XmlChild(x) => x.line_reader_until(source, '{')
              }
              active = Some((frame, read))
              read
            }
          }
          let (end, style) = read(pos)
          let next = end -
            routing.backup_after(frame, style, () => line[pos:end])
          if next > pos {
            break (next, style)
          }
        }
      }
    } nobreak {
      abort("unreachable")
    }
  }).collect()
}

///|
/// Preview indentation in the active JavaScript, TypeScript or XML context.
pub fn State::indent(
  self : State,
  after : String,
  full_line~ : String = "",
) -> Int32? {
  match self.routing.frame.child {
    JsChild(j) => j.indentation(after)
    XmlChild(x) => x.indent(after, full_line~)
  }
}

///|
/// Tokenize JSX or TSX into line-relative spans.
pub fn tokenize(
  text : String,
  typescript~ : Bool = false,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(typescript~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Supply the XML settings used for embedded JSX tags.
pub fn default_xml_options() -> Map[String, Json] {
  xml_options.copy()
}
