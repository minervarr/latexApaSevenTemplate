# SPDX-License-Identifier: AGPL-3.0-or-later
# latexmk configuration for apa7x: LuaLaTeX + biber, output to build/ (override with APAX_OUT).
use Cwd qw(abs_path);
use File::Basename qw(dirname);

$pdf_mode = 4;      # lualatex
$bibtex_use = 2;    # run biber, delete .bbl on clean
$out_dir = $ENV{'APAX_OUT'} // 'build';
$lualatex = 'lualatex -interaction=nonstopmode -halt-on-error -file-line-error %O %S';

# Find the class in <repo>/tex without installing it into TEXMF.
my $apax_root = dirname(abs_path(__FILE__));
ensure_path('TEXINPUTS', "$apax_root/tex//");

# lualatex lists the shared luaotfload cache (*.luc) as an input. Parallel runs rewrite it, which
# made latexmk rerun until it gave up (exit 12). Ignore its contents when deciding on reruns.
$hash_calc_ignore_pattern{'luc'} = '^';
