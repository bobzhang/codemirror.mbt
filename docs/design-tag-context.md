# Design: the XML and HTML tag context

Status: revision 4, for step 5 of [retire-cm5-plan.md](retire-cm5-plan.md). Revisions 1 and 2 were reviewed by Codex (gpt-6.3-astra, xhigh then high), and revision 3 took in their findings. Revision 4 stands alone: the editor-wide language-at-cursor query it leaned on was dropped (2026-12-20), so the XML-family mode answers by itself.

## Problem

These features need to know where the cursor is among tags:

| Feature | Today, from the CodeMirror 5 XML mode |
|---|---|
| closetag (on `>`, on `/`, the `closeTag` command) | `xmlCurrentTag`, `xmlCurrentContext` (open elements, outermost first), `configuration`, and token classes and boundaries |
| xml_hint / html_hint | the same, plus `tag`, `attribute` and `string` tokens, and the 2 characters before a name |
| xml_fold, matchtags, `scan_for_closing_tag` | a regex scan of the text; each `<` and `>` counts only when its class matches `tag` |
| XML and HTML indentation (step 6) | the open element, where it opened, and the target line's tags against the stack |

Native XML gives none of these:
- **No functions:** the native mode has no `xmlCurrentTag` or `xmlCurrentContext`.
- **Delimiter class:** its delimiters are Punctuation, styled `bracket`.
- **Merged delimiters:** they merge with neighbours (`></`, and even `}</` across CSS and HTML).
- **No stack:** the open-element stack is filled only with `match_tags=true`. That is off for highlighting, rightly: a stack in the state defeats incremental re-highlighting.
- **Thin state:** even with the stack, the lexer forgets most of what editing needs:
  - `<|` is plain text;
  - `<div |`, `<div cla|` and `<div class=|` share one state;
  - a value remembers its element, not its attribute;
  - `/` before `>` is not recorded.

## Decisions

- **Highlighting keeps `match_tags=false`.** Structure is worked out on demand, by the same lexer, so comments, CDATA, raw text, quoting, void elements and implied ends are handled once.
- **What editing needs is observed during a query scan, not kept in lexical state.**
- **Shared types live in `syntax`.** The result types and the erased callback interface go in `syntax`, and XML supplies the typed implementation. This avoids a package cycle, since `syntax/xml` imports `syntax`.

## Design

### 1. Observing a scan (`syntax/xml`)

The XML lexer gets an optional **observer**, passed only by query scans. At each structural event it reports:

| Event | Data reported |
|---|---|
| start-tag open, end-tag open | name, `<` position |
| attribute name | name, range |
| value | attribute, quote, range |
| `/>` and `>` | which one, position |
| element push, pop, implied end | — |

It also reports the exact delimiter spans. The highlighting path passes no observer and runs as it does now.

From the observed events at the cursor, the query builds:

```moonbit
pub(all) struct Open { name : String; line : Int; column : Int }   // line: document line

pub(all) enum Part {
  Text                                  // outside tags
  TagName(closing : Bool)               // after `<` or `</`, or in the name
  Attributes                            // in a start tag, between attributes
  AttributeName(name : String)
  Value(attribute : String, quote : Char?)
}

pub(all) struct TagContext {
  open : Array[Open]        // the stack BEFORE the current tag, outermost first
  tag : (String, Int)?      // the current tag's name so far and its `<` column
  part : Part
  replace : (Int, Int)      // the range a completion replaces, on the cursor's line
  self_closing : Bool       // `/` already typed before `>`
  /// The tag the scan just finished, when the pending key (or the text)
  /// ends one at the cursor: its name, whether it is an end tag, and
  /// whether it closed itself (`/>`). Set for a pending `>`, after which
  /// the lexer has already cleared the current tag.
  completed : (String, Bool, Bool)?
  html : Bool
  complete : Bool           // false when the scan could not see far enough back
}
```

The stack is taken **before** the current tag, and stack changes happen only at completion points, the tag's `>` or the end tag's `>`. Two cases this fixes:
- **An end tag being typed:** `<div></div|` still has `div` open.
- **A half-typed name:** `<p><p|icture>` does not imply an end for `p`.

**HTML implied ends get fixed in the matcher.** `</ul>` closes an open `li` chain, and a new `tr` closes an open `td`. Before an unmatched closer pops anything, the matcher checks the chain of elements that close implicitly. These fixes apply to `match_tags=true`, which highlighting does not use, so no frozen snapshot changes.

### 2. Scanning from a safe start

The query is `tag_context(start_line, lines, before, ch, pending?)`.

- **The window start:** `start_line` is chosen by the editor, at most `window` lines up (default 2,000). The scan starts from that line's **exact** state, from the original tokenizer, and replays the document's real lines forward.
- **Moving the start back:** if the start state is inside a tag (`InTag` with a forgotten name, or `Value`), or inside an embedded language, the start moves further back to a line starting in `Text`. If none exists within the window, `complete` is false.
- **Elements opened before the window:** their closers are unmatched and ignored, and `complete` is false.

**Consumers treat an incomplete context conservatively.** Indentation answers `Pass`; completion still offers what it sees.

**A pending key.** `pending` is a character about to be inserted at the cursor. On `/` and `>` the key binding runs before the document changes, so closetag asks "what if `/` were here?". The scan sees `line[:ch] + pending`, the rest of the line is ignored, and nothing is inserted.

**Partial end tags inside raw text and embedded languages.** Today the lexer leaves a script or style only at a complete `</script>`. When an observer is present, it also reports `</` followed by a prefix of the element's name, at the end of the scanned text, as an end tag being typed (`TagName(closing=true)`), with the raw element still open. Highlighting passes no observer and is unchanged.

### 3. The editor's queries (`editor/model`, `editor/native_mode`)

```moonbit
pub fn tag_context(doc, cfg, pos, pending? : Char) -> TagContext?
```

The query is asked of the **document's** mode; there is no editor-wide question of which language is at the cursor.

1. **XML and HTML documents:** the xml and htmlmixed modes answer directly. Inside `<script>` the HTML still answers, which is what closetag wants: typing `</` inside a script, and `closeTag`, close the enclosing element (a browser case covers this).
2. **Vue:** Vue's template (`vue-template` → `htmlmixed`) is in scope. Vue's mode answers by replaying with its own tokenizer and handing the observer through to its template's HTML, on both of its paths: `sink.embed` on plain lines, and the private sink on interpolated `{{ }}` lines. Its template state wraps the HTML's state, so a safe start is a Vue line-start state whose HTML is in `Text`. Outside the template, Vue answers `None`.
3. **Hooks:** htmlmixed and Vue pass the tag-context hook through when they build their modes. Today both build a fresh `Mode::new` and would drop it.
4. **Other hosts:** XML inside other hosts (Markdown fences, HTML in PHP) answers `None`.

The mode hook is a default `ModeState` method that `LineReader` implements, since it holds the tokenizer and state.

### 4. Structural checkpoints for indentation

Re-indent calls `indent_line` once per line. A 2,000-line window per line would replay about 2 million lines for a 2,000-line file. So indentation reads a **structural checkpoint cache**:
- **What it holds:** the open stack (with positions) at the start of a **safe** line, one whose lexical state is `Text`, outside any tag, comment or embedded language. A stack alone can resume there. The cache keeps one safe line about every 50 lines.
- **Where it lives:** beside the exact-state cache, keyed by mode and tab size.
- **Invalidation:** an edit drops the checkpoints from its first changed line on, and keeps every one above it, as the exact-state cache's frontier does. Re-indenting top to bottom therefore keeps all checkpoints above the line being indented.

A query continues from the nearest checkpoint at or above its line. Checkpoint stacks are plain values outside the tokenizer's interning table, so they hold no interned history.

**Cost:** the first query below an unscanned stretch replays it once, from the last checkpoint. After that, a query replays from the nearest safe line: about 50 lines, more only where a start tag, comment or script spans the lines in between.

Completion and closetag use the same cache.

### 5. Delimiters for the scanners

The XML lexer records the exact span of each delimiter it emits (`<`, `</`, `>`, `/>`) with a new sink call, `TokenSink::delimiter(start, end)`. The spans are kept per line beside the tokens, a few per line and only from XML, and survive `embed` (Vue's private sink forwards them). The token output itself is unchanged, so the frozen comparison snapshots are too.

The native reader splits a Punctuation token at those spans and styles the delimiter pieces `tag bracket`. So the CSS-and-HTML token `}</` becomes `}` (bracket) and `</` (tag bracket), and TypeScript's `Array<T>` in a Vue script stays a plain bracket, because only the XML lexer records spans. Then xml_fold, matchtags and `scan_for_closing_tag` accept native tags.

Two details for step 7:
- **Names:** the scanners compare names case-sensitively, so HTML needs case-insensitive matching.
- **Fold routing:** HTML needs a route to the `xml` fold helper, because `helper_type="html"` will not select it.

### 6. Addons (step 7, for reference)

- **closetag:**
  - `>`: with `pending='>'`, `completed` decides whether to close: it must be a start tag that did not close itself and is not void.
  - `/`: with `pending='/'`, `part == TagName(closing=true)` right after `</` decides, and the innermost `open` gives the name.
  - `configuration` becomes `html`. The guard against completing a string `<` stays.
- **xml_hint:**
  - tag names for `TagName`, and for `Text` right after `<`;
  - attributes for `Attributes` and `AttributeName`;
  - values for `Value`;
  - all of them replacing `replace`.

## Costs

- **Completion and closetag:** warm, one scan from the nearest safe checkpoint, usually 50 lines or fewer. Cold, one replay of the unscanned stretch above.
- **Re-indent:** linear in the document, thanks to checkpoints.
- **Highlighting:** unchanged.

Browser timings will be measured before step 6 ships.

## Tests

In `syntax/xml`, `tag_context` on:
- each `Part`;
- `<|`, `</|`, and `<div></div|`;
- `<p><p|icture>`;
- void elements;
- implied ends: `<li>`, `<p>`, `</ul>` over an open `li`, `tr` over an open `td`;
- a value with an entity;
- an unclosed comment;
- a window starting inside a multi-line start tag.

In the editor:
- `tag bracket` on native delimiters, including `}</`;
- `find_matching_tag` on native HTML;
- tag context inside `<script>` (from the HTML) and in a Vue template, on lines with and without `{{ }}`;
- checkpoint invalidation after an edit.

## Not in scope

- XML inside non-XML hosts other than Vue.
- PHP's HTML.
