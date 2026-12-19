// NSIS's vocabulary, from CodeMirror's word lists. Every word is lowercase.

///|
/// An instruction or attribute, the first word of a line: `File`, `Section`.
fn is_instruction(word : StringView) -> Bool {
  instructions.contains(word)
}

///|
let instructions : @syntax.WordSet = @syntax.WordSet::new([
  "abort", "addbrandingimage", "addsize", "allowrootdirinstall", "allowskipfiles",
  "autoclosewindow", "bgfont", "bggradient", "brandingtext", "bringtofront", "call",
  "callinstdll", "caption", "changeui", "checkbitmap", "clearerrors", "completedtext",
  "componenttext", "copyfiles", "crccheck", "createdirectory", "createfont", "createshortcut",
  "delete", "deleteinisec", "deleteinistr", "deleteregkey", "deleteregvalue", "detailprint",
  "detailsbuttontext", "dirtext", "dirvar", "dirverify", "enablewindow", "enumregkey",
  "enumregvalue", "exch", "exec", "execshell", "execshellwait", "execwait", "expandenvstrings",
  "file", "filebufsize", "fileclose", "fileerrortext", "fileopen", "fileread", "filereadbyte",
  "filereadutf16le", "filereadword", "fileseek", "filewrite", "filewritebyte", "filewriteutf16le",
  "filewriteword", "findclose", "findfirst", "findnext", "findwindow", "flushini",
  "getcurinsttype", "getcurrentaddress", "getdlgitem", "getdllversion", "getdllversionlocal",
  "geterrorlevel", "getfiletime", "getfiletimelocal", "getfullpathname", "getfunctionaddress",
  "getinstdirerror", "getknownfolderpath", "getlabeladdress", "gettempfilename",
  "getwinver", "goto", "hidewindow", "icon", "ifabort", "iferrors", "iffileexists",
  "ifrebootflag", "ifrtllanguage", "ifshellvarcontextall", "ifsilent", "initpluginsdir",
  "installbuttontext", "installcolors", "installdir", "installdirregkey", "instprogressflags",
  "insttype", "insttypegettext", "insttypesettext", "int64cmp", "int64cmpu", "int64fmt",
  "intcmp", "intcmpu", "intfmt", "intop", "intptrcmp", "intptrcmpu", "intptrop",
  "iswindow", "langstring", "licensebkcolor", "licensedata", "licenseforceselection",
  "licenselangstring", "licensetext", "loadandsetimage", "loadlanguagefile", "lockwindow",
  "logset", "logtext", "manifestdpiaware", "manifestlongpathaware", "manifestmaxversiontested",
  "manifestsupportedos", "messagebox", "miscbuttontext", "name", "nop", "outfile",
  "page", "pagecallbacks", "peaddresource", "pedllcharacteristics", "peremoveresource",
  "pesubsysver", "pop", "push", "quit", "readenvstr", "readinistr", "readregdword",
  "readregstr", "reboot", "regdll", "rename", "requestexecutionlevel", "reservefile",
  "return", "rmdir", "searchpath", "sectiongetflags", "sectiongetinsttypes", "sectiongetsize",
  "sectiongettext", "sectionin", "sectionsetflags", "sectionsetinsttypes", "sectionsetsize",
  "sectionsettext", "sendmessage", "setautoclose", "setbrandingimage", "setcompress",
  "setcompressor", "setcompressordictsize", "setctlcolors", "setcurinsttype", "setdatablockoptimize",
  "setdatesave", "setdetailsprint", "setdetailsview", "seterrorlevel", "seterrors",
  "setfileattributes", "setfont", "setoutpath", "setoverwrite", "setrebootflag",
  "setregview", "setshellvarcontext", "setsilent", "showinstdetails", "showuninstdetails",
  "showwindow", "silentinstall", "silentuninstall", "sleep", "spacetexts", "strcmp",
  "strcmps", "strcpy", "strlen", "subcaption", "target", "unicode", "uninstallbuttontext",
  "uninstallcaption", "uninstallicon", "uninstallsubcaption", "uninstalltext", "uninstpage",
  "unregdll", "var", "viaddversionkey", "vifileversion", "viproductversion", "windowicon",
  "writeinistr", "writeregbin", "writeregdword", "writeregexpandstr", "writeregmultistr",
  "writeregnone", "writeregstr", "writeuninstaller", "xpstyle", "function", "pageex",
  "section", "sectiongroup", "functionend", "pageexend", "sectionend", "sectiongroupend",
])

///|
/// A compiler command after its `!`: `define`, `include`, `ifdef`.
fn is_directive(word : StringView) -> Bool {
  directives.contains(word)
}

///|
let directives : @syntax.WordSet = @syntax.WordSet::new([
  "addincludedir", "addplugindir", "appendfile", "assert", "cd", "define", "delfile",
  "echo", "error", "execute", "finalize", "getdllversion", "gettlbversion", "include",
  "insertmacro", "macro", "makensis", "packhdr", "pragma", "searchparse", "searchreplace",
  "system", "tempfile", "undef", "uninstfinalize", "verbose", "warning", "if", "ifdef",
  "ifmacrodef", "ifmacrondef", "ifndef", "else", "endif", "macroend",
])

///|
/// A parameter constant: `MB_OK`, `HKLM`, `on`, `lzma`.
fn is_constant(word : StringView) -> Bool {
  constants.contains(word)
}

///|
let constants : @syntax.WordSet = @syntax.WordSet::new([
  "archive", "file_attribute_archive", "file_attribute_hidden", "file_attribute_normal",
  "file_attribute_offline", "file_attribute_readonly", "file_attribute_system", "file_attribute_temporary",
  "hidden", "hkcc", "hkcr", "hkcr32", "hkcr64", "hkcu", "hkcu32", "hkcu64", "hkdd",
  "hkey_classes_root", "hkey_current_config", "hkey_current_user", "hkey_dyn_data",
  "hkey_local_machine", "hkey_performance_data", "hkey_users", "hklm", "hklm32",
  "hklm64", "hkpd", "hku", "idabort", "idcancel", "idd_dir", "idd_inst", "idd_instfiles",
  "idd_license", "idd_selcom", "idd_uninst", "idd_verify", "idignore", "idno", "idok",
  "idretry", "idyes", "mb_abortretryignore", "mb_defbutton1", "mb_defbutton2", "mb_defbutton3",
  "mb_defbutton4", "mb_iconexclamation", "mb_iconinformation", "mb_iconquestion",
  "mb_iconstop", "mb_ok", "mb_okcancel", "mb_retrycancel", "mb_right", "mb_rtlreading",
  "mb_setforeground", "mb_topmost", "mb_usericon", "mb_yesno", "mb_yesnocancel",
  "normal", "offline", "readonly", "shctx", "shell_context", "sw_hide", "sw_showdefault",
  "sw_showmaximized", "sw_showminimized", "sw_shownormal", "system", "temporary",
  "admin", "all", "amd64-unicode", "auto", "both", "bottom", "bzip2", "components",
  "current", "custom", "directory", "false", "force", "hide", "highest", "ifdiff",
  "ifnewer", "instfiles", "lastused", "leave", "left", "license", "listonly", "lzma",
  "nevershow", "none", "notset", "off", "on", "right", "show", "silent", "silentlog",
  "textonly", "top", "true", "try", "un.components", "un.custom", "un.directory",
  "un.instfiles", "un.license", "uninstconfirm", "user", "win10", "win7", "win8",
  "winvista", "x-86-ansi", "x-86-unicode", "zlib",
])

///|
/// A LogicLib control macro inside `${...}`: `If`, `EndIf`, `While`.
fn is_logic_macro(word : StringView) -> Bool {
  logic_macros.contains(word)
}

///|
let logic_macros : @syntax.WordSet = @syntax.WordSet::new([
  "andifnot", "andif", "andunless", "break", "case2", "case3", "case4", "case5",
  "caseelse", "case", "continue", "default", "dountil", "dowhile", "do", "elseifnot",
  "elseif", "elseunless", "else", "endif", "endselect", "endswitch", "exitdo", "exitfor",
  "exitwhile", "foreach", "for", "ifcmd", "ifnotthen", "ifnot", "ifthen", "if", "loopuntil",
  "loopwhile", "loop", "orifnot", "orif", "orunless", "select", "switch", "unless",
  "while",
])

///|
/// A header library function inside `${...}`: `GetParent`, `AtLeastWin10`.
fn is_library_macro(word : StringView) -> Bool {
  library_macros.contains(word)
}

///|
let library_macros : @syntax.WordSet = @syntax.WordSet::new([
  "bannertrimpath", "configreads", "configread", "configwrites", "configwrite", "dirstate",
  "disablex64fsredirection", "drivespace", "enablex64fsredirection", "filejoin",
  "filereadfromend", "filerecode", "getbasename", "getdrives", "getexename", "getexepath",
  "getfileattributes", "getfileext", "getfilename", "getfileversion", "getoptionss",
  "getoptions", "getparameters", "getparent", "getroot", "getsize", "gettime", "linefind",
  "lineread", "linesum", "locate", "mementosectiondone", "mementosectionend", "mementosectionrestore",
  "mementosectionsave", "mementosection", "mementounselectedsection", "refreshshellicons",
  "strfilters", "strfilter", "textcompares", "textcompare", "trimnewlines", "versioncompare",
  "versionconvert", "wordadds", "wordadd", "wordfind2xs", "wordfind2x", "wordfind3xs",
  "wordfind3x", "wordfinds", "wordfind", "wordinserts", "wordinsert", "wordreplaces",
  "wordreplace", "atleastservicepack", "atleastwin10", "atleastwin2000", "atleastwin2003",
  "atleastwin2008r2", "atleastwin2008", "atleastwin7", "atleastwin8", "atleastwin95",
  "atleastwin98", "atleastwinme", "atleastwinnt4", "atleastwinvista", "atleastwinxp",
  "atmostservicepack", "atmostwin10", "atmostwin2000", "atmostwin2003", "atmostwin2008r2",
  "atmostwin2008", "atmostwin7", "atmostwin8", "atmostwin95", "atmostwin98", "atmostwinme",
  "atmostwinnt4", "atmostwinvista", "atmostwinxp", "isnt", "isserver", "isservicepack",
  "iswin10", "iswin2000", "iswin2003", "iswin2008r2", "iswin2008", "iswin7", "iswin8",
  "iswin95", "iswin98", "iswinme", "iswinnt4", "iswinvista", "iswinxp", "runningx64",
])
