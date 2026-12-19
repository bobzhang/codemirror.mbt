# NSIS

The Nullsoft Scriptable Install System as a `Mode[State]`, registered as
`nsis`, `nsi` and `nsh`. Instructions are case-insensitive.

## State

`State` is `Code` or `Comment` for an open `/* ... */`. CodeMirror's mode
also kept an indentation stack, which is not part of a mode here.

## Tags

| Construct | Tag |
| --- | --- |
| The first word of a line, when it is an instruction or attribute (`File`, `Section`, `Name`) | keyword |
| Compiler commands (`!define`, `!include`, `!insertmacro`) | meta |
| The name after `Function` or `!macro` | function+declaration |
| The name after `Call` or `!insertmacro` | function |
| The name after `Var`, `Section` or `!define` | variable+declaration |
| `$INSTDIR`, `$0`–`$9`, `$R0`–`$R9` and the other built-in variables | variable+builtin |
| Other `$var`, `${define}` and `$(LangString)` | variable, also inside strings |
| LogicLib's `${If}`, `${EndIf}`, `${While}` and the like | keyword |
| Header library functions such as `${GetParent}`, `${AtLeastWin10}` | function+builtin |
| `$\n`, `$\"` and `$$` | escape |
| Options `/r`, `/o`, `/ONAME=` | attribute |
| `MB_OK`, `HKLM`, `on`, `lzma` and the other parameter constants | variable+builtin+readonly |

## Comparison with CodeMirror (130 of 186 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → keyword | 13 | `${If}` and `${EndIf}` are LogicLib control flow |
| variable → variable+builtin | 12 | `$INSTDIR` and `$0` are built-in variables |
| keyword → meta | 7 | `!define` is a compiler command |
| gap → function+declaration | 7 | `Function .onInit` defines `.onInit` |
| string → variable | 6 | `${VER}` inside a string is expanded |
| gap → variable+declaration, number → variable+declaration | 8 | `!define VER` and the section index `SEC01`; CodeMirror split `SEC01` into `SEC` and a number |
| gap → number | 1 | The `F` of `0x1F`, which CodeMirror cut short |
| operator → attribute, gap → attribute | 2 | `/r` is an option of `File` |
