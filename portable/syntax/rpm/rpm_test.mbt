///|
fn show(source : String) -> String {
  @syntax.render(source, @rpm.mode().tokenizer().tokenize(source)[:])
}

///|
fn show_changes(source : String) -> String {
  @syntax.render(source, @rpm.changes_mode().tokenizer().tokenize(source)[:])
}

///|
test "spec preamble, conditionals and sections" {
  inspect(
    show(
      (
        #|# A spec file
        #|%global pyver 3.12
        #|Name:           foo
        #|Version:        1.2.3
        #|Release:        1%{?dist}
        #|Summary:        A tool (for things), really
        #|License:        MIT
        #|Requires(post): bar >= 2.0, (baz or qux)
        #|BuildArch:      noarch
        #|%if 0%{?fedora} >= 20 && "%{_arch}" != "s390"
        #|BuildRequires:  python%{pyver}-devel
        #|%endif
        #|
        #|%description
        #|Note: this is %{name}, not $RPM_BUILD_ROOT.
        #|# not a comment
        #|
        #|%package devel
        #|Summary: Headers
        #|
        #|%prep
        #|%autosetup -n %{name}-%{version}
        #|
        #|%install
        #|# shell comment
        #|mkdir -p "$RPM_BUILD_ROOT%{_bindir}" ${HOME} # trailing
        #|echo 100%% %(date +%Y) %1 %*
        #|%ifarch x86_64 %{arm}
        #|make check
        #|%else
        #|true
        #|%endif
        #|
        #|%files
        #|%license LICENSE
        #|%attr(0755,root,root) %{_bindir}/foo
        #|%config(noreplace) %{_sysconfdir}/foo.conf
        #|
        #|%changelog
        #|* Mon Jan 02 2017 Jane Doe <jane@example.com> - 1.2.3-1
        #|- Fix bsc#123456 and CVE-2017-1234
      ),
    ),
    content=(
      #|1|[comment # A spec file]
      #|2|[keyword %global] [variable+declaration pyver] 3.12
      #|3|[property Name][punctuation :]           foo
      #|4|[property Version][punctuation :]        [number 1.2.3]
      #|5|[property Release][punctuation :]        [number 1][variable %{?dist}]
      #|6|[property Summary][punctuation :]        A tool (for things), really
      #|7|[property License][punctuation :]        MIT
      #|8|[property Requires(post)][punctuation :] bar [operator >=] [number 2.0][punctuation ,] [punctuation (]baz or qux[punctuation )]
      #|9|[property BuildArch][punctuation :]      [variable+builtin+readonly noarch]
      #|10|[keyword %if] [number 0][variable %{?fedora}] [operator >=] [number 20] [operator &&] [string "][variable %{_arch}][string "] [operator !=] [string "s390"]
      #|11|[property BuildRequires][punctuation :]  python[variable %{pyver}]-devel
      #|12|[keyword %endif]
      #|13|
      #|14|[heading %description]
      #|15|Note: this is [variable %{name}], not $RPM_BUILD_ROOT.
      #|16|# not a comment
      #|17|
      #|18|[heading %package] devel
      #|19|[property Summary][punctuation :] Headers
      #|20|
      #|21|[heading %prep]
      #|22|[variable %autosetup] -n [variable %{name}]-[variable %{version}]
      #|23|
      #|24|[heading %install]
      #|25|[comment # shell comment]
      #|26|mkdir -p "[variable $RPM_BUILD_ROOT%{_bindir}]" [variable ${HOME}] [comment # trailing]
      #|27|echo 100[escape %%] [variable %(date +%Y)] [variable %1] [variable %*]
      #|28|[keyword %ifarch] [variable+builtin+readonly x86_64] [variable %{arm}]
      #|29|make check
      #|30|[keyword %else]
      #|31|true
      #|32|[keyword %endif]
      #|33|
      #|34|[heading %files]
      #|35|[keyword %license] LICENSE
      #|36|[keyword %attr][punctuation (][number 0755][punctuation ,]root[punctuation ,]root[punctuation )] [variable %{_bindir}]/foo
      #|37|[keyword %config][punctuation (]noreplace[punctuation )] [variable %{_sysconfdir}]/foo.conf
      #|38|
      #|39|[heading %changelog]
      #|40|[punctuation *] [heading Mon Jan 02 2017 Jane Doe <][link jane@example.com][heading > - 1.2.3-1]
      #|41|[punctuation -] Fix [link bsc#123456] and [link CVE-2017-1234]
      #|
    ),
  )
}

///|
test "changes file" {
  inspect(
    show_changes(
      (
        #|-------------------------------------------------------------------
        #|Mon Jan  2 12:34:56 UTC 2017 - user@example.com
        #|
        #|- Updated to 1.2 (boo#1234, CVE-2017-1000)
        #|  * nested item from Jane <jane.d@example.org>
        #|- see https://example.com/x
      ),
    ),
    content=(
      #|1|[punctuation -------------------------------------------------------------------]
      #|2|[heading Mon Jan  2 12:34:56 UTC 2017] [punctuation -] [link user@example.com]
      #|3|
      #|4|[punctuation -] Updated to 1.2 ([link boo#1234], [link CVE-2017-1000])
      #|5|  [punctuation *] nested item from Jane <[link jane.d@example.org]>
      #|6|[punctuation -] see [link https://example.com/x]
      #|
    ),
  )
}

///|
test "review: # inside quotes in a script" {
  inspect(
    show(
      (
        #|%install
        #|echo "# $VERSION" > %{buildroot}/etc/conf
        #|echo a=#b 'it''s # $HOME' %{name} # real comment
        #|(#c) && echo "\"# $X" # after
      ),
    ),
    content=(
      #|1|[heading %install]
      #|2|echo "# [variable $VERSION]" > [variable %{buildroot}]/etc/conf
      #|3|echo a=#b 'it''s # $HOME' [variable %{name}] [comment # real comment]
      #|4|([comment #c) && echo "\"# $X" # after]
      #|
    ),
  )
}
