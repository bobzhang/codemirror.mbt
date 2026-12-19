# Embedded templates (EJS, ERB, JSP, ASP.NET)

`mode(script?, resolve~)` is CodeMirror's `htmlembedded`: `htmlmixed`
with `<% ... %>` blocks in the language `script` names and `<%-- ... --%>`
comments. The registry names it `htmlembedded` (plain blocks), `ejs`
(JavaScript), `erb` (Ruby), `jsp` (Java) and `aspx` or `asp` (C#).

As in CodeMirror's multiplexing mode, a block opens wherever `<%`
appears, even in an HTML attribute value or inside a `script` element,
and each side sees its text cut at the next delimiter, as if the line
ended there. The HTML's state is kept while a block interrupts it, so
`class="<%= c %>"` stays one attribute value. Each block starts its
language afresh; a block or comment may span lines. The delimiters are
unstyled, comments are comments.

## Comparison with CodeMirror

| Language | Agree |
| --- | --- |
| htmlembedded | 217 of 258 |
| ejs | 47 of 61 |
| erb | 37 of 46 |
| jsp | 184 of 258 |
| aspx | 188 of 258 |

Every difference comes from the vocabulary of the modes involved: HTML
brackets are punctuation (`tag → punctuation`, 35 units in the HTML
samples), entity references are escapes (`atom → escape`), `=` is an
operator, and the guest languages type their punctuation, properties and
declarations as their own packages do.
