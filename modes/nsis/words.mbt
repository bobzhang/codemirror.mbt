///|
priv enum Word {
  Keyword
  Open
  Close
  PreviewClose // !macroend participates only in indentation lookahead.
  Atom
  Builtin
  MacroOpen
  MacroClose
  VariableClose
}

///|
priv struct Node {
  next : Map[UInt16, Node]
  mut word : Word?
}

///|
fn Node::new() -> Node {
  { next: {}, word: None, }
}

///|
// The reference mode matches each word against the remaining stream, so even
// an unrecognized token advances only one UTF-16 unit. A trie bounds the work
// per callback by the longest keyword, including compound and dotted names.
let vocabulary : Node = {
  let root = Node::new()
  fn add(word : Word, names : String) {
    for name in names.split(" ") {
      let mut node = root
      for i in 0..<name.length() {
        let c = name[i]
        node = match node.next.get(c) {
          Some(child) => child
          None => {
            let child = Node::new()
            node.next[c] = child
            child
          }
        }
      }
      node.word = Some(word)
    }
  }
  add(
    Keyword,
    "!addincludedir !addplugindir !appendfile !assert !cd !define !delfile !echo !error",
  )
  add(
    Keyword,
    "!execute !finalize !getdllversion !gettlbversion !include !insertmacro !macro",
  )
  add(
    Keyword,
    "!makensis !packhdr !pragma !searchparse !searchreplace !system !tempfile !undef",
  )
  add(
    Keyword,
    "!uninstfinalize !verbose !warning abort addbrandingimage addsize",
  )
  add(
    Keyword,
    "allowrootdirinstall allowskipfiles autoclosewindow bgfont bggradient brandingtext",
  )
  add(
    Keyword,
    "bringtofront call callinstdll caption changeui checkbitmap clearerrors",
  )
  add(
    Keyword,
    "completedtext componenttext copyfiles crccheck createdirectory createfont",
  )
  add(
    Keyword,
    "createshortcut delete deleteinisec deleteinistr deleteregkey deleteregvalue",
  )
  add(
    Keyword,
    "detailprint detailsbuttontext dirtext dirvar dirverify enablewindow enumregkey",
  )
  add(
    Keyword,
    "enumregvalue exch exec execshell execshellwait execwait expandenvstrings file",
  )
  add(
    Keyword,
    "filebufsize fileclose fileerrortext fileopen fileread filereadbyte filereadutf16le",
  )
  add(
    Keyword,
    "filereadword fileseek filewrite filewritebyte filewriteutf16le filewriteword",
  )
  add(
    Keyword,
    "findclose findfirst findnext findwindow flushini getcurinsttype getcurrentaddress",
  )
  add(
    Keyword,
    "getdlgitem getdllversion getdllversionlocal geterrorlevel getfiletime",
  )
  add(
    Keyword,
    "getfiletimelocal getfullpathname getfunctionaddress getinstdirerror",
  )
  add(
    Keyword,
    "getknownfolderpath getlabeladdress gettempfilename getwinver goto hidewindow icon",
  )
  add(
    Keyword,
    "ifabort iferrors iffileexists ifrebootflag ifrtllanguage ifshellvarcontextall",
  )
  add(
    Keyword,
    "ifsilent initpluginsdir installbuttontext installcolors installdir installdirregkey",
  )
  add(
    Keyword,
    "instprogressflags insttype insttypegettext insttypesettext int64cmp int64cmpu",
  )
  add(
    Keyword,
    "int64fmt intcmp intcmpu intfmt intop intptrcmp intptrcmpu intptrop iswindow",
  )
  add(
    Keyword,
    "langstring licensebkcolor licensedata licenseforceselection licenselangstring",
  )
  add(
    Keyword,
    "licensetext loadandsetimage loadlanguagefile lockwindow logset logtext",
  )
  add(
    Keyword,
    "manifestdpiaware manifestlongpathaware manifestmaxversiontested manifestsupportedos",
  )
  add(
    Keyword,
    "messagebox miscbuttontext name nop outfile page pagecallbacks peaddresource",
  )
  add(
    Keyword,
    "pedllcharacteristics peremoveresource pesubsysver pop push quit readenvstr",
  )
  add(
    Keyword,
    "readinistr readregdword readregstr reboot regdll rename requestexecutionlevel",
  )
  add(
    Keyword,
    "reservefile return rmdir searchpath sectiongetflags sectiongetinsttypes",
  )
  add(
    Keyword,
    "sectiongetsize sectiongettext sectionin sectionsetflags sectionsetinsttypes",
  )
  add(
    Keyword,
    "sectionsetsize sectionsettext sendmessage setautoclose setbrandingimage setcompress",
  )
  add(
    Keyword,
    "setcompressor setcompressordictsize setctlcolors setcurinsttype",
  )
  add(
    Keyword,
    "setdatablockoptimize setdatesave setdetailsprint setdetailsview seterrorlevel",
  )
  add(
    Keyword,
    "seterrors setfileattributes setfont setoutpath setoverwrite setrebootflag",
  )
  add(
    Keyword,
    "setregview setshellvarcontext setsilent showinstdetails showuninstdetails",
  )
  add(
    Keyword,
    "showwindow silentinstall silentuninstall sleep spacetexts strcmp strcmps strcpy",
  )
  add(
    Keyword,
    "strlen subcaption target unicode uninstallbuttontext uninstallcaption uninstallicon",
  )
  add(
    Keyword,
    "uninstallsubcaption uninstalltext uninstpage unregdll var viaddversionkey",
  )
  add(
    Keyword,
    "vifileversion viproductversion windowicon writeinistr writeregbin writeregdword",
  )
  add(
    Keyword,
    "writeregexpandstr writeregmultistr writeregnone writeregstr writeuninstaller",
  )
  add(Keyword, "xpstyle")
  add(
    Open,
    "!if !ifdef !ifmacrodef !ifmacrondef !ifndef function pageex section sectiongroup",
  )
  add(Close, "!else !endif functionend pageexend sectionend sectiongroupend")
  add(
    Atom,
    "archive file_attribute_archive file_attribute_hidden file_attribute_normal",
  )
  add(
    Atom,
    "file_attribute_offline file_attribute_readonly file_attribute_system",
  )
  add(
    Atom,
    "file_attribute_temporary hidden hkcc hkcr hkcr32 hkcr64 hkcu hkcu32 hkcu64 hkdd",
  )
  add(
    Atom,
    "hkey_classes_root hkey_current_config hkey_current_user hkey_dyn_data",
  )
  add(
    Atom,
    "hkey_local_machine hkey_performance_data hkey_users hklm hklm32 hklm64 hkpd hku",
  )
  add(
    Atom,
    "idabort idcancel idd_dir idd_inst idd_instfiles idd_license idd_selcom idd_uninst",
  )
  add(
    Atom,
    "idd_verify idignore idno idok idretry idyes mb_abortretryignore mb_defbutton1",
  )
  add(
    Atom,
    "mb_defbutton2 mb_defbutton3 mb_defbutton4 mb_iconexclamation mb_iconinformation",
  )
  add(
    Atom,
    "mb_iconquestion mb_iconstop mb_ok mb_okcancel mb_retrycancel mb_right mb_rtlreading",
  )
  add(
    Atom,
    "mb_setforeground mb_topmost mb_usericon mb_yesno mb_yesnocancel normal offline",
  )
  add(
    Atom,
    "readonly shctx shell_context sw_hide sw_showdefault sw_showmaximized",
  )
  add(Atom, "sw_showminimized sw_shownormal system temporary")
  add(
    Builtin,
    "admin all amd64-unicode auto both bottom bzip2 components current custom directory",
  )
  add(
    Builtin,
    "false force hide highest ifdiff ifnewer instfiles lastused leave left license",
  )
  add(
    Builtin,
    "listonly lzma nevershow none notset off on right show silent silentlog textonly top",
  )
  add(
    Builtin,
    "true try un.components un.custom un.directory un.instfiles un.license uninstconfirm",
  )
  add(Builtin, "user win10 win7 win8 winvista x-86-ansi x-86-unicode zlib")
  add(
    MacroOpen,
    "${andifnot} ${andif} ${andunless} ${break} ${case2} ${case3} ${case4} ${case5}",
  )
  add(
    MacroOpen,
    "${caseelse} ${case} ${continue} ${default} ${dountil} ${dowhile} ${do} ${elseifnot}",
  )
  add(
    MacroOpen,
    "${elseif} ${elseunless} ${else} ${endif} ${endselect} ${endswitch} ${exitdo}",
  )
  add(
    MacroOpen,
    "${exitfor} ${exitwhile} ${foreach} ${for} ${ifcmd} ${ifnotthen} ${ifnot} ${ifthen}",
  )
  add(
    MacroOpen,
    "${if} ${loopuntil} ${loopwhile} ${loop} ${orifnot} ${orif} ${orunless} ${select}",
  )
  add(MacroOpen, "${switch} ${unless} ${while}")
  add(
    MacroClose,
    "${bannertrimpath} ${configreads} ${configread} ${configwrites} ${configwrite}",
  )
  add(
    MacroClose,
    "${dirstate} ${disablex64fsredirection} ${drivespace} ${enablex64fsredirection}",
  )
  add(
    MacroClose,
    "${filejoin} ${filereadfromend} ${filerecode} ${getbasename} ${getdrives}",
  )
  add(
    MacroClose,
    "${getexename} ${getexepath} ${getfileattributes} ${getfileext} ${getfilename}",
  )
  add(
    MacroClose,
    "${getfileversion} ${getoptionss} ${getoptions} ${getparameters} ${getparent}",
  )
  add(
    MacroClose,
    "${getroot} ${getsize} ${gettime} ${linefind} ${lineread} ${linesum} ${locate}",
  )
  add(
    MacroClose,
    "${mementosectiondone} ${mementosectionend} ${mementosectionrestore}",
  )
  add(
    MacroClose,
    "${mementosectionsave} ${mementosection} ${mementounselectedsection}",
  )
  add(
    MacroClose,
    "${refreshshellicons} ${strfilters} ${strfilter} ${textcompares} ${textcompare}",
  )
  add(
    MacroClose,
    "${trimnewlines} ${versioncompare} ${versionconvert} ${wordadds} ${wordadd}",
  )
  add(
    MacroClose,
    "${wordfind2xs} ${wordfind2x} ${wordfind3xs} ${wordfind3x} ${wordfinds} ${wordfind}",
  )
  add(MacroClose, "${wordinserts} ${wordinsert} ${wordreplaces} ${wordreplace}")
  add(
    VariableClose,
    "${atleastservicepack} ${atleastwin10} ${atleastwin2000} ${atleastwin2003}",
  )
  add(
    VariableClose,
    "${atleastwin2008r2} ${atleastwin2008} ${atleastwin7} ${atleastwin8} ${atleastwin95}",
  )
  add(
    VariableClose,
    "${atleastwin98} ${atleastwinme} ${atleastwinnt4} ${atleastwinvista} ${atleastwinxp}",
  )
  add(
    VariableClose,
    "${atmostservicepack} ${atmostwin10} ${atmostwin2000} ${atmostwin2003}",
  )
  add(
    VariableClose,
    "${atmostwin2008r2} ${atmostwin2008} ${atmostwin7} ${atmostwin8} ${atmostwin95}",
  )
  add(
    VariableClose,
    "${atmostwin98} ${atmostwinme} ${atmostwinnt4} ${atmostwinvista} ${atmostwinxp}",
  )
  add(
    VariableClose,
    "${isnt} ${isserver} ${isservicepack} ${iswin10} ${iswin2000} ${iswin2003}",
  )
  add(
    VariableClose,
    "${iswin2008r2} ${iswin2008} ${iswin7} ${iswin8} ${iswin95} ${iswin98} ${iswinme}",
  )
  add(VariableClose, "${iswinnt4} ${iswinvista} ${iswinxp} ${runningx64}")
  add(PreviewClose, "!macroend")
  root
}
