# RPM

The `rpm` package has two modes: `mode()` for spec files and
`changes_mode()` for openSUSE `.changes` change logs.

## Spec files

`mode()` is a `Mode[State]`. A spec file is a preamble of `Tag: value`
lines, then sections, each opened by a `%name` line. A line means different
things in different sections, so the state is the section the next line is
in: the preamble (also after `%package`), `%description` text, a script
(`%prep`, `%build`, `%install`, `%post` and the other scriptlets), a file
list (`%files`) or `%changelog`.

- A section line's `%name` is a heading. Sections open only in the first
  column, and only for whole names: `%prepare` is not `%prep`.
- In the preamble, a tag name (with its qualifier, as in `Requires(post)`)
  is a property and its `:` punctuation. In dependency lists and in
  `Version`, `Release` and `Epoch`, comparisons are operators, versions are
  numbers and brackets and commas are punctuation. In `BuildArch`,
  `ExclusiveArch` and the like, the names are constants. Other values
  (`Summary`, `License`, `URL`) are plain apart from their macros.
- Conditionals (`%if`, `%elif`, `%ifarch`, `%ifos`, `%else`, `%endif` and
  their negations) are keywords anywhere. An `%if` expression has numbers,
  operators, strings and punctuation; `%ifarch` and `%ifos` take names,
  which are constants.
- `%define`, `%global` and `%undefine` are keywords and the name after them
  a variable declaration.
- Macro expansions are variables: `%name`, `%{name}`, `%{?name}`,
  `%{!?name:...}` (nested braces included), `%(shell)`, `%[expr]`, `%1`,
  `%*`. `%%` is an escape. The built-in directives of file lists (`%attr`,
  `%defattr`, `%doc`, `%license`, `%config`, `%dir`, ...) are keywords, and
  their parenthesized arguments have numbers and punctuation.
- A line starting with `#` is a comment, except in `%description` and
  `%changelog` text, where rpm keeps it. In scripts, a `#` starting a
  shell word outside quotes is a comment, and `$VAR` and `${VAR}` are
  variables, except inside single quotes. Macros expand everywhere.
- In `%changelog`, an entry's `* date name <email> - version` line is a
  heading with its `*` as punctuation, a `-` item marker is punctuation,
  and e-mail addresses, URLs and bug references (`bsc#123`, `CVE-2017-1234`)
  are links.

### Comparison with the CodeMirror mode (62 of 134 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → variable | 20 | `%{?fedora}` and `%{_bindir}` expand macros; they define nothing |
| variable+declaration → gap | 19 | `$RPM_BUILD_ROOT` in `%description` is prose: rpm expands shell variables only in scripts |
| variable+builtin+readonly → heading | 12 | `%description` opens a section |
| number → gap | 6 | `noarch` on a `%description` line is text; CodeMirror styled architecture names as numbers anywhere |
| number → variable+builtin+readonly | 6 | `x86_64` after `%ifarch` is a name, not a number |
| heading → property | 4 | A preamble tag is a field name; the line is not a heading |
| gap → punctuation | 2 | The commas of `%attr(0755,root,root)` |
| keyword → punctuation | 2 | The parentheses of `%attr(...)`; only `%attr` is the keyword |
| heading → punctuation | 1 | The `:` after a preamble tag |

## Change logs

`changes_mode()` is a `Mode[Unit]`: every line of a `.changes` file stands
on its own.

- The line of dashes between entries is punctuation, like a Markdown
  thematic break.
- An entry's header line, `Mon Jan  2 12:34:56 UTC 2017 - user@example.com`,
  has its date as a heading, its `-` as punctuation and the packager's
  address as a link.
- Item markers (`-`, and `*` or `+` for nested items) are punctuation.
- E-mail addresses, URLs and bug references (`bsc#123`, `boo#123`,
  `CVE-2017-1234`) are links anywhere.

### Comparison with the CodeMirror mode (12 of 119 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → punctuation | 68 | The separator line and the `-` before the address are punctuation; CodeMirror styled the whole header as `tag` |
| tag → heading | 22 | The date heads the entry |
| string → link | 16 | An e-mail address is a link |
| gap → punctuation | 1 | The `-` item marker |
