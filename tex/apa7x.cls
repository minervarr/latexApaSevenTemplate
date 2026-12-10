% SPDX-License-Identifier: AGPL-3.0-or-later
% apa7x.cls -- entry point of the apa7x class (APA 7th edition, LuaLaTeX only).
% Task: P0-03 (owner). Rules: R-MODE-1, R-MODE-2, R-MODE-3, R-MODE-4, R-LANG-1,
%   R-LANG-3 (decimal, thousands), R-QUOTE-5 (quotes), R-A11Y-3 (tagged), R-LONG-2 (frontnumbers),
%   R-LONG-8 (\apaxsetup), R-PUB-5 (masked, P6-11.5), check=/nocheck= (conformance checker, P6-12).
% Public API is frozen in docs/spec/architecture.tex section 3 and docs/api.json.
\NeedsTeXFormat{LaTeX2e}[2024-06-01]
\ProvidesClass{apa7x}[2026/12/05 v0.9.0 APA 7th edition class (LuaLaTeX)]

% --- LuaLaTeX check -------------------------------------------------------
\ifx\directlua\undefined
  \ClassError{apa7x}{apa7x requires LuaLaTeX}%
    {Compile this document with lualatex (or latexmk -lualatex). pdfLaTeX and XeLaTeX are not supported.}%
  \expandafter\@firstofone\expandafter{\expandafter\endinput\@@end}
\fi

% --- Test hook (tests/ and P0-04) -----------------------------------------
% Define \apax@testmode before \documentclass to switch it on. Modules call
% \apax@testlog{key}{value}; the log then contains the line APATEST:key=value.
\newcommand\apax@testlog[2]{%
  \ifdefined\apax@testmode\wlog{APATEST:#1=#2}\fi}

% --- Options --------------------------------------------------------------
\ExplSyntaxOn
\msg_new:nnn { apax } { bad-value }
  { Option~'#1'~does~not~accept~the~value~'#2'.~Allowed~values:~#3. }

% Option values live in \g_apax_opt_<key>_tl; read them with \apax@opt{<key>}.
\NewExpandableDocumentCommand \apax@opt { m } { \tl_use:c { g_apax_opt_ #1 _tl } }

% \apax@declare@choice {key} {allowed values} {default}
\cs_new_protected:Npn \apax@declare@choice #1#2#3
  {
    \tl_new:c { g_apax_opt_ #1 _tl }
    \tl_gset:cn { g_apax_opt_ #1 _tl } {#3}
    \clist_new:c { g_apax_allowed_ #1 _clist }
    \clist_gset:cn { g_apax_allowed_ #1 _clist } {#2}
  }
% \apax@set@choice {key} {value}: validate, then store.
\cs_new_protected:Npn \apax@set@choice #1#2
  {
    \clist_if_in:cnTF { g_apax_allowed_ #1 _clist } {#2}
      { \tl_gset:cn { g_apax_opt_ #1 _tl } {#2} }
      {
        \msg_error:nnxxx { apax } { bad-value } {#1} {#2}
          { \clist_use:cnnn { g_apax_allowed_ #1 _clist } { ,~ } { ,~ } { ~or~ } }
      }
  }

% Boolean keys: a bare key (no value) means true.
\cs_new_protected:Npn \apax@set@bool #1#2
  { \tl_if_blank:nTF {#2} { \apax@set@choice {#1} { true } } { \apax@set@choice {#1} {#2} } }

\apax@declare@choice { mode }           { stu, man, jou, long } { stu }
\apax@declare@choice { lang }           { en, es } { en }
\apax@declare@choice { font }           { termes, times, cm, arial, calibri, georgia, lucida } { termes }
\apax@declare@choice { paper }          { letter, a4 } { letter }
\apax@declare@choice { floats }         { intext, end } { intext }
\apax@declare@choice { footnotes }      { page, end } { page }
\apax@declare@choice { runninghead }    { true, false, auto } { auto }
\apax@declare@choice { decimal }        { point, comma, auto } { auto }
\apax@declare@choice { thousands }      { comma, point, thinspace, auto } { auto }
\apax@declare@choice { quotes }         { curly, guillemets } { curly }
\apax@declare@choice { frontnumbers }   { roman, arabic } { roman }
\apax@declare@choice { twoside }        { true, false } { false }
\apax@declare@choice { tagged }         { true, false } { true }
\apax@declare@choice { chapternumbers } { true, false } { false }
\apax@declare@choice { draft }          { true, false } { false }
\apax@declare@choice { masked }         { true, false } { false }
\apax@declare@choice { check }          { off, warn, strict } { warn }
% nocheck: rule IDs of the conformance checker to switch off (accumulates); see apa7x-check.sty (P6-12).
\tl_new:N \g_apax_opt_nocheck_tl
\tl_new:N \g_apax_opt_checktiers_tl
% Replaced by the checker module (loaded last); harmless while the options are processed.
\cs_new_protected:Npn \apax@check@sync { }

\DeclareKeys [ apax ]
  {
    mode           .code = \apax@set@choice { mode } {#1} ,
    lang           .code = \apax@set@choice { lang } {#1} ,
    font           .code = \apax@set@choice { font } {#1} ,
    paper          .code = \apax@set@choice { paper } {#1} ,
    floats         .code = \apax@set@choice { floats } {#1} ,
    footnotes      .code = \apax@set@choice { footnotes } {#1} ,
    runninghead    .code = \apax@set@bool { runninghead } {#1} ,
    decimal        .code = \apax@set@choice { decimal } {#1} ,
    thousands      .code = \apax@set@choice { thousands } {#1} ,
    quotes         .code = \apax@set@choice { quotes } {#1} ,
    frontnumbers   .code = \apax@set@choice { frontnumbers } {#1} ,
    twoside        .code = \apax@set@bool { twoside } {#1} ,
    tagged         .code = \apax@set@bool { tagged } {#1} ,
    chapternumbers .code = \apax@set@bool { chapternumbers } {#1} ,
    draft          .code = \apax@set@bool { draft } {#1} ,
    masked         .code = \apax@set@bool { masked } {#1} ,
    check          .code = \apax@set@choice { check } {#1} \apax@check@sync ,
    nocheck        .code = \tl_gput_right:Nn \g_apax_opt_nocheck_tl { ,#1 } \apax@check@sync ,
    checktiers     .code = \tl_gput_right:Nn \g_apax_opt_checktiers_tl { ,#1 } \apax@check@sync ,
  }
\ExplSyntaxOff
\DeclareUnknownKeyHandler [ apax ]
  { \ClassError { apa7x } { Unknown option '#1' }
      { See docs/spec/architecture.tex section 3.1 for the list of options. } }
\ProcessKeyOptions [ apax ]

% Resolve the options whose default depends on mode or language.
\ExplSyntaxOn
\tl_if_eq:cnT { g_apax_opt_runninghead_tl } { auto }
  {
    \str_if_eq:eeTF { \apax@opt{mode} } { stu }
      { \tl_gset:cn { g_apax_opt_runninghead_tl } { false } }
      { \tl_gset:cn { g_apax_opt_runninghead_tl } { true } }
  }
\tl_if_eq:cnT { g_apax_opt_decimal_tl } { auto }
  {
    % Both languages default to a decimal point: the Spanish APA manual (ES 6.36, 6.38) writes
    % 0.86 and 1,000 (R-LANG-3, verified in P0-02.1). decimal=comma stays available.
    \tl_gset:cn { g_apax_opt_decimal_tl } { point }
  }
\tl_if_eq:cnT { g_apax_opt_thousands_tl } { auto }
  {
    \tl_gset:cn { g_apax_opt_thousands_tl } { comma }
  }
\ExplSyntaxOff

% \apaxsetup{key=value,...}: same keys, for local profiles (R-LONG-8).
\NewDocumentCommand \apaxsetup { m } { \SetKeys [ apax ] {#1} }

% --- Base class -----------------------------------------------------------
\LoadClass[12pt]{article}

% --- Metadata storage (printing is done by P1-04) -------------------------
\ExplSyntaxOn
\seq_new:N \g_apax_authors_seq
\seq_new:N \g_apax_affiliations_seq
\RenewDocumentCommand \author  { O{} m } { \seq_gput_right:Nn \g_apax_authors_seq { {#1} {#2} } }
\NewDocumentCommand \affiliation { O{} m } { \seq_gput_right:Nn \g_apax_affiliations_seq { {#1} {#2} } }
\ExplSyntaxOff
\NewDocumentCommand \shorttitle      { m } { \gdef\apax@shorttitle{#1} }
\NewDocumentCommand \course          { m } { \gdef\apax@course{#1} }
\NewDocumentCommand \instructor      { m } { \gdef\apax@instructor{#1} }
\NewDocumentCommand \duedate         { m } { \gdef\apax@duedate{#1} }
\NewDocumentCommand \authornote      { +m } { \gdef\apax@authornote{#1} }
\NewDocumentCommand \keywords        { m } { \gdef\apax@keywords{#1} }
\NewDocumentCommand \documenttype    { m } { \gdef\apax@documenttype{#1} }
\NewDocumentCommand \submissionnote  { m } { \gdef\apax@submissionnote{#1} }

% --- Modules, in fixed order ----------------------------------------------
\RequirePackage{apa7x-lang}
\InputIfFileExists{apa7x-lang-\apax@opt{lang}.def}{}{%
  \ClassError{apa7x}{Missing language file apa7x-lang-\apax@opt{lang}.def}{}}
\RequirePackage{apa7x-page}
\RequirePackage{apa7x-fonts}
\RequirePackage{apa7x-headings}
\RequirePackage{apa7x-titlepage}
\RequirePackage{apa7x-header}
\RequirePackage{apa7x-abstract}
\RequirePackage{apa7x-lists}
\RequirePackage{apa7x-text}
\RequirePackage{apa7x-floats}
\RequirePackage{apa7x-figures}
\RequirePackage{apa7x-bib}
\RequirePackage{apa7x-appendix}
\RequirePackage{apa7x-mode-\apax@opt{mode}}
\RequirePackage{apa7x-a11y}
\RequirePackage{apa7x-check}

\apax@testlog{mode}{\apax@opt{mode}}
\apax@testlog{lang}{\apax@opt{lang}}
\endinput
