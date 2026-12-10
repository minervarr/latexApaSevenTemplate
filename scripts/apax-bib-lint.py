#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""apax-bib-lint: check the data of .bib files for apa7x (task P6-16). No compile needed.

Usage: apax-bib-lint.py [--lang en|es] [--nocheck TAG,...] [--strict] FILE.bib [FILE.bib ...]

It reads the files and REPORTS; it never changes them, and it never changes how biblatex-apa prints
(R-REF-8). Output, one line per finding:
    FILE:LINE: warn|advisory [RULE/tag] key: message (APA 9.x)
Exit status: 1 when a "warn" finding exists and --strict is given, otherwise 0 (2 on a usage error).
A false alarm is worse than a miss: every check stays silent when the data is ambiguous.
--lang is the language of the messages and also of the documents: the sentence-case check (caps) runs
only for entries whose langid is English, or with no langid when --lang is en.
--nocheck switches off a check by its tag (for example caps) or by its rule ID.

Rules (IDs of the review reports; P6-18 assigns the final IDs of the proposed ones):
  R-REF-16 (9.19, 9.29, 9.35, 9.14)  data pitfalls: \\# in url or doi, \\% in url, "and" inside one
                                     publisher name, forthcoming with a date
  R-REF-12 (9.35)                    doi written as a link
  R-REF-5  (9.8, 9.9, 9.11)          group author without double braces, all-capital name, suffix
                                     order, Twitter form of a name
  R-REF-8  (10.1, 10.4, 10.10, 10.12) words biblatex-apa adds itself (Version, No., Issue), edition
                                     typed without "ed.", entrysubtype values biblatex-apa ignores
  R-LANG-4 (9.19)                    sentence case: capital after end punctuation, unprotected
                                     acronym, month, weekday or country name (advisory)
  R-REF-15 (9.4, 9.16, 9.34, 10.3)   required elements per entry type
  R-CITE-6 (8.9)                     a personal communication in the .bib (it is cited in the text only)
  R-LEGAL-2 (11.3)                   legal title ending in a period without \\isdot (advisory)
  R-LEGAL-3 (11.4)                   bare underscore in a legal field
"""
import re
import sys

# ---- messages: tag -> (rule, severity, sections EN/ES, message EN, message ES) ---------------------
M = {
    "hash": ("R-REF-16", "warn", "9.35", "In a url or doi write # as it is, not \\#: \\# is printed as %5C#.",
             "En una url o doi escriba # tal cual, no \\#: \\# se imprime como %5C#."),
    "pct": ("R-REF-16", "warn", "9.35", "Write % as a plain percent character in a url (not \\%): \\% is printed as %5C%.",
            "Escriba % como carácter simple en una url (no \\%): \\% se imprime como %5C%."),
    "pubsplit": ("R-REF-16", "warn", "9.29", "\"and\" splits this name into two publishers; put the whole name in braces: {Henry Holt and Co.}.",
                 "\"and\" divide este nombre en dos editoriales; ponga el nombre completo entre llaves: {Henry Holt and Co.}."),
    "doilink": ("R-REF-12", "warn", "9.35", "Write only the DOI (10.xxxx/...) in the doi field; a link is printed twice.",
                "Escriba solo el DOI (10.xxxx/...) en el campo doi; un enlace se imprime dos veces."),
    "suffix": ("R-REF-5", "warn", "9.8", "Write the suffix between the family and the given name: Family, Jr., Given.",
               "Escriba el sufijo entre el apellido y el nombre: Apellido, Jr., Nombre."),
    "forthcoming": ("R-REF-16", "warn", "9.14", "A forthcoming article takes no date: remove date and keep pubstate = {inpress}.",
                    "Un artículo en prensa no lleva fecha: quite date y use pubstate = {inpress}."),
    "version": ("R-REF-8", "warn", "10.10", "biblatex-apa prints the word Version itself: write only the number or name of the version.",
                "biblatex-apa imprime la palabra Versión: escriba solo el número o nombre de la versión."),
    "typeno": ("R-REF-8", "warn", "10.4", "biblatex-apa adds the number label itself: do not end type with No. or Issue when number is set.",
               "biblatex-apa agrega la etiqueta del número: no termine type con No. o Issue si hay number."),
    "edition": ("R-REF-8", "advisory", "10.2", "An edition that is not a whole number is printed as typed: end it with \"ed.\" (or use the number).",
                "Una edición que no es un número entero se imprime tal como se escribe: termínela con \"ed.\" (o use el número)."),
    "subtype": ("R-REF-8", "warn", "10.1, 10.12", "entrysubtype accepts only nonacademic, tvepisode, podcastepisode and videopodcastepisode; any other value is ignored or printed raw.",
                "entrysubtype acepta solo nonacademic, tvepisode, podcastepisode y videopodcastepisode; cualquier otro valor se ignora o se imprime tal cual."),
    "caps": ("R-LANG-4", "advisory", "9.19", "biblatex-apa lowers this capital (sentence case); protect it with braces.",
             "biblatex-apa pasa esta mayúscula a minúscula (caso oración); protéjala con llaves."),
    "group": ("R-REF-5", "warn", "9.11", "A group author needs double braces ({{Name}}); with single braces it is read as a person.",
              "Un autor corporativo necesita dobles llaves ({{Nombre}}); con llaves simples se lee como persona."),
    "allcaps": ("R-REF-5", "warn", "9.9", "A name in all capitals prints as typed: write it in normal case (or double braces for a group).",
                "Un nombre en mayúsculas se imprime tal cual: escríbalo en mayúsculas y minúsculas (o con dobles llaves si es un grupo)."),
    "handle": ("R-REF-5", "warn", "9.8", "A [@user] handle in a person name is lost; use a literal author ({{Name [@user]}}).",
               "Un identificador [@usuario] en un nombre de persona se pierde; use un autor literal ({{Nombre [@usuario]}})."),
    "need-journal": ("R-REF-15", "warn", "9.4, 10.1", "A journal article needs journaltitle.", "Un artículo de revista necesita journaltitle."),
    "need-booktitle": ("R-REF-15", "warn", "10.3", "A chapter needs booktitle (the title of the edited book).",
                       "Un capítulo necesita booktitle (el título del libro editado)."),
    "need-editor": ("R-REF-15", "advisory", "10.3", "A chapter in an edited book needs editor (unless the book has no editor).",
                    "Un capítulo de un libro editado necesita editor (salvo que el libro no tenga editor)."),
    "need-url": ("R-REF-15", "warn", "9.34", "An online work needs a url or a doi.", "Una obra en línea necesita url o doi."),
    "nodate-urldate": ("R-REF-15", "advisory", "9.16", "A page with no date and content that changes needs urldate (retrieval date).",
                       "Una página sin fecha y con contenido que cambia necesita urldate (fecha de consulta)."),
    "site": ("R-REF-15", "warn", "9.4, 10.12", "With organization and no publisher the site name is not printed; use publisher.",
             "Con organization y sin publisher no se imprime el nombre del sitio; use publisher."),
    "pcomm": ("R-CITE-6", "warn", "8.9", "A personal communication is cited in the text only and has no entry in the reference list.",
              "Una comunicación personal se cita solo en el texto y no lleva entrada en la lista de referencias."),
    "isdot": ("R-LEGAL-2", "advisory", "11.3", "The in-text citation of this title lacks the comma before the year; end the title with \\isdot.",
              "La cita en el texto de este título no lleva coma antes del año; termine el título con \\isdot."),
    "underscore": ("R-LEGAL-3", "warn", "11.4", "Write \\_ for an underscore in this field.", "Escriba \\_ para un guion bajo en este campo."),
}

NAME_FIELDS = {"author", "editor", "translator", "bookauthor", "director", "producer", "host", "editora", "editorb",
               "execproducer", "narrator", "performer", "writer", "scriptwriter", "creator"}
TITLE_FIELDS = ("title", "subtitle", "titleaddon", "booktitle")
LEGAL = {"legal", "jurisdiction", "legislation", "legmaterial", "legadminmaterial", "constitution", "patent"}
SUBTYPES = {"nonacademic", "tvepisode", "podcastepisode", "videopodcastepisode"}
ORG = re.compile(r"\b(Association|Institute|Center|Bureau|Organization|Commission|Department|University|Council|"
                 r"Society|Ministerio|Instituto|Universidad)\b")
ROMAN = re.compile(r"^[IVXLCDM]+$")
MONTHS = {"January", "February", "March", "April", "June", "July", "August", "September", "October", "November",
          "December"}   # "May" is also a verb: skipped
DAYS = {"Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"}
COUNTRIES = {"France", "Germany", "Spain", "Mexico", "Canada", "China", "India", "Japan", "Brazil", "Italy", "Russia",
             "Australia", "Argentina", "Colombia", "Chile", "Peru", "Korea", "Nigeria", "Egypt"}
SUFFIX = re.compile(r"^(Jr\.?|Sr\.?|II|III|IV|2nd|3rd)$")
COMPANY = re.compile(r"^(Co\.?|Company|Inc\.?|Ltd\.?|Sons?|Bros\.?|Brothers|LLC|Corp\.?|Corporation|Associates|Partners)\b")


# ---- .bib parser --------------------------------------------------------------------------------
class Field:
    __slots__ = ("name", "raw", "line", "plain")

    def __init__(self, name, raw, line, plain):
        self.name, self.raw, self.line, self.plain = name, raw, line, plain   # plain: a bare word or number


class Entry:
    def __init__(self, typ, key, line):
        self.type, self.key, self.line, self.fields = typ.lower(), key, line, {}

    def get(self, *names):
        for n in names:
            if n in self.fields:
                return self.fields[n]
        return None


def parse(text):
    """Entries of a .bib text; text outside entries and @comment/@string/@preamble are skipped."""
    entries, i, n = [], 0, len(text)
    line_of = lambda pos: text.count("\n", 0, pos) + 1
    while True:
        i = text.find("@", i)
        if i < 0:
            break
        # a line comment (%) before the @ on the same line is not an entry
        ls = text.rfind("\n", 0, i) + 1
        if "%" in text[ls:i]:
            i += 1
            continue
        m = re.compile(r"@(\w+)\s*([{(])").match(text, i)
        if not m:
            i += 1
            continue
        typ, close = m.group(1).lower(), "}" if m.group(2) == "{" else ")"
        j = skip_group(text, m.end() - 1)
        if typ in ("comment", "string", "preamble"):
            i = max(j, i + 1)
            continue
        body = text[m.end():j - 1]
        km = re.match(r"\s*([^,\s]+)\s*,", body)
        if not km:
            i = max(j, i + 1)
            continue
        e = Entry(typ, km.group(1), line_of(i))
        pos = m.end() + km.end()
        end = j - 1
        while pos < end:
            fm = re.compile(r"\s*,?\s*([A-Za-z][\w\-:+]*)\s*=\s*").match(text, pos)
            if not fm or fm.end() > end:
                break
            name, pos = fm.group(1).lower(), fm.end()
            parts, plain = [], True
            while pos < end:
                c = text[pos]
                if c == "{":
                    k = skip_group(text, pos)
                    parts.append(text[pos + 1:k - 1]); plain = False
                    pos = k
                elif c == '"':
                    k = pos + 1
                    depth = 0
                    while k < end and not (text[k] == '"' and depth == 0):
                        depth += (text[k] == "{") - (text[k] == "}") if text[k - 1] != "\\" else 0
                        k += 1
                    parts.append(text[pos + 1:k]); plain = False
                    pos = k + 1
                else:
                    k = pos
                    while k < end and text[k] not in ",#}":
                        k += 1
                    parts.append(text[pos:k].strip())
                    pos = k
                sm = re.compile(r"\s*#\s*").match(text, pos)
                if sm and pos < end:
                    pos = sm.end()
                    continue
                break
            if name not in e.fields:
                e.fields[name] = Field(name, "".join(parts), line_of(fm.start(1)), plain)
        entries.append(e)
        i = max(j, i + 1)
    return entries


def skip_group(text, pos):
    """pos at an opening brace or parenthesis; index just after the matching closer (escaped braces ignored)."""
    depth, n = 0, len(text)
    k = pos
    while k < n:
        c = text[k]
        if c == "\\":
            k += 2
            continue
        if c in "{(" and text[pos] == c:
            depth += 1
        elif c in "})" and ((text[pos] == "{" and c == "}") or (text[pos] == "(" and c == ")")):
            depth -= 1
            if depth == 0:
                return k + 1
        k += 1
    return n


# ---- helpers ------------------------------------------------------------------------------------
def top(s):
    """The text with every braced group removed (what biblatex-apa may change)."""
    out, depth, k = [], 0, 0
    while k < len(s):
        c = s[k]
        if c == "\\" and k + 1 < len(s):
            if depth == 0:
                out.append(s[k:k + 2])
            k += 2
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth = max(0, depth - 1)
        elif depth == 0:
            out.append(c)
        k += 1
    return "".join(out)


def unbrace(s):
    return re.sub(r"[{}]", "", s)


def split_names(s):
    """Names of a name list: split at the top-level ' and '."""
    out, depth, cur, k = [], 0, [], 0
    while k < len(s):
        c = s[k]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
        if depth == 0 and re.match(r"\s+and\s+", s[k:]) and cur:
            out.append("".join(cur).strip())
            k += re.match(r"\s+and\s+", s[k:]).end()
            cur = []
            continue
        cur.append(c)
        k += 1
    if "".join(cur).strip():
        out.append("".join(cur).strip())
    return out


# ---- the checks ---------------------------------------------------------------------------------
def lint_entry(e, report, lang="en"):
    f = lambda *n: e.get(*n)
    val = lambda *n: (f(*n).raw.strip() if f(*n) else "")

    # R-REF-16: \# in url or doi (prints %5C#; in titles and notes \# is fine); \% in url
    for fld in (f("url"), f("doi")):
        if fld and not fld.plain and "\\#" in fld.raw:
            report(e, fld, "hash")
    u = f("url")
    if u and "\\%" in u.raw:
        report(e, u, "pct")

    # R-REF-16: "and" inside one publisher / organization / institution / location name
    for name in ("publisher", "organization", "institution", "location"):
        fld = f(name)
        if not fld or fld.plain:
            continue
        t = top(fld.raw)
        for m in re.finditer(r"\s+and\s+(.*)", t):
            rest = m.group(1).strip()
            # a company suffix after "and": one name, not a second publisher
            if COMPANY.match(rest):
                report(e, fld, "pubsplit")
                break

    # R-REF-12: doi given as a link
    d = f("doi")
    if d and re.match(r"\s*https?://", d.raw):
        report(e, d, "doilink")

    # names
    for name in NAME_FIELDS:
        fld = f(name)
        if not fld or fld.plain:
            continue
        for person in split_names(fld.raw):
            if person.startswith("{") and person.endswith("}") and skip_group(person, 0) == len(person):
                continue                       # braced name: the author protected it
            plain = unbrace(person)
            if "{" in person:
                continue                       # partly braced: the author took control
            if ORG.search(person):
                report(e, fld, "group")
                continue
            fam = person.split(",")[0].strip()
            letters = re.sub(r"[^A-Za-zÀ-ÿ]", "", fam)
            if len(letters) >= 3 and letters.isupper() and not ROMAN.match(letters):
                report(e, fld, "allcaps")
                continue
            if "[" in person:
                report(e, fld, "handle")
                continue
            pieces = [p.strip() for p in person.split(",")]
            if len(pieces) == 3 and SUFFIX.match(pieces[2]) and not SUFFIX.match(pieces[1]):
                report(e, fld, "suffix")

    # R-REF-16: forthcoming with a date
    if e.type == "article" and val("pubstate").lower() == "forthcoming" and (f("date") or f("year")):
        report(e, f("pubstate"), "forthcoming")

    # R-REF-8: words that biblatex-apa adds
    v = f("version")
    if v and re.match(r"\s*(version|ver\.|versi[oó]n)\b", v.raw, re.I):
        report(e, v, "version")
    t = f("type")
    if t and f("number") and re.search(r"(No\.|N\.\s*(º|°|\\textordmasculine|\\textdegree)|Issue)\s*$", t.raw.strip()):
        report(e, t, "typeno")
    ed = f("edition")
    if ed and not ed.plain and not re.match(r"^\s*\d+\s*$", ed.raw) and not re.search(r"\b(ed|rev)\.\s*$", ed.raw.strip(), re.I):
        report(e, ed, "edition")
    st = f("entrysubtype")
    if st and st.raw.strip() not in SUBTYPES:
        report(e, st, "subtype")

    # R-LANG-4: sentence case (advisory)
    # biblatex-apa lowers case only in English: not for a legal title, not for langid other than
    # English, and (no langid) only when the message language --lang is English
    lid = val("langid").lower()
    english = lid in ("english", "american", "british", "usenglish", "canadian", "australian") if lid else lang == "en"
    fields = tuple(n for n in TITLE_FIELDS if n != "booktitle" or e.type in ("incollection", "inbook", "inreference"))
    for name in fields if (e.type not in LEGAL and english) else ():
        fld = f(name)
        if fld and not fld.plain:
            for _ in case_problems(fld.raw):
                report(e, fld, "caps")
                break

    # R-REF-15: required elements (data that comes from crossref or xdata is not in this entry)
    inherits = bool(f("crossref", "xdata"))
    if e.type == "article" and not inherits and not f("journaltitle", "journal"):
        report(e, None, "need-journal")
    if e.type == "incollection" and not inherits:
        if not f("booktitle", "maintitle"):
            report(e, None, "need-booktitle")
        elif not f("editor"):
            report(e, None, "need-editor")
    # only a webpage or social media post (@online) always has an address; a film, an app or a data set
    # may be cited without one (10.10, 10.12)
    if e.type == "online" and not inherits and not f("url", "doi", "eprint"):
        report(e, None, "need-url")
    if e.type == "online" and val("pubstate").lower() == "nodate" and not inherits and not f("urldate"):
        report(e, f("pubstate"), "nodate-urldate")
    if e.type in ("video", "audio") and f("organization") and not f("publisher"):
        report(e, f("organization"), "site")

    # R-CITE-6: personal communication in the .bib
    for name in ("note", "type"):
        fld = f(name)
        if fld and re.search(r"\bpersonal\s+communication\b|\bcomunicaci[oó]n\s+personal\b", unbrace(fld.raw), re.I):
            report(e, fld, "pcomm")
            break

    # legal entries
    if e.type in LEGAL:
        for name in ("title", "shorttitle"):
            fld = f(name)
            if fld and not fld.plain:
                if re.search(r"\.\s*$", unbrace(fld.raw).strip()) and "\\isdot" not in fld.raw:
                    report(e, fld, "isdot")
                    break
        for name in ("citation", "location", "title", "note"):
            fld = f(name)
            if fld and not fld.plain and re.search(r"(?<!\\)_", re.sub(r"\$[^$]*\$", "", fld.raw)):
                report(e, fld, "underscore")
                break


def case_problems(s):
    """Spots of a title that biblatex-apa would change: yields a short description for each."""
    t = top(s)
    # the text outside braces, with a placeholder where a group was: words stay in order
    flat, depth, k = [], 0, 0
    while k < len(s):
        c = s[k]
        if c == "\\" and k + 1 < len(s):
            if depth == 0:
                # a command such as \emph{...}: its argument is braced, so the whole thing is skipped
                m = re.match(r"\\[A-Za-z]+", s[k:])
                if m:
                    k += m.end()
                    flat.append("\x01" if depth == 0 else "")
                    continue
                flat.append("\x01")
            k += 2
            continue
        if c == "{":
            if depth == 0:
                flat.append("\x01")
            depth += 1
        elif c == "}":
            depth = max(0, depth - 1)
        elif depth == 0:
            flat.append(c)
        k += 1
    text = "".join(flat)
    if "$" in text:
        return
    tokens = text.split()
    prev = ""
    for idx, tok in enumerate(tokens):
        word = re.sub(r"^[\"'(\[“‘¿¡]+|[\"')\]”’.,;:?!]+$", "", tok)
        if "\x01" in word or not word:
            prev = tok
            continue
        letters = re.sub(r"[^A-Za-zÀ-ÿ]", "", word)
        if idx > 0 and letters:
            after_end = prev[-1:] in ".?!" and prev not in ("",)
            pw = re.sub(r"[^A-Za-zÀ-ÿ]", "", prev)
            long_prev = len(pw) >= 4 and not pw.isupper() and "." not in prev[:-1] and "\x01" not in prev
            if after_end and long_prev and word[0].isupper() and len(letters) > 1 and not ROMAN.match(letters):
                yield "end"
            elif len(letters) >= 2 and letters.isupper() and not ROMAN.match(letters) and "-" not in word \
                    and prev[-1:] != ":":
                yield "acronym"
            elif word[0].isupper() and word in MONTHS | DAYS | COUNTRIES and prev[-1:] != ":":
                yield "name"
        prev = tok


# ---- main ---------------------------------------------------------------------------------------
def main(argv):
    lang, nocheck, strict, files = "en", set(), False, []
    it = iter(argv)
    for a in it:
        if a == "--lang":
            lang = next(it, "en")
        elif a == "--nocheck":
            nocheck = set(next(it, "").split(","))
        elif a == "--strict":
            strict = True
        elif a in ("-h", "--help"):
            print(__doc__)
            return 0
        elif a.startswith("--"):
            print(f"apax-bib-lint: unknown option {a}", file=sys.stderr)
            return 2
        else:
            files.append(a)
    if lang not in ("en", "es") or not files:
        print("usage: apax-bib-lint.py [--lang en|es] [--nocheck TAG,...] [--strict] FILE.bib ...", file=sys.stderr)
        return 2
    nwarn = 0
    for path in files:
        try:
            text = open(path, encoding="utf-8").read()
        except OSError as err:
            print(f"apax-bib-lint: {err}", file=sys.stderr)
            return 2

        def report(e, fld, tag, path=path):
            nonlocal nwarn
            rule, sev, sec, en, es = M[tag]
            if tag in nocheck or rule in nocheck:
                return
            if sev == "warn":
                nwarn += 1
            line = fld.line if fld else e.line
            print(f"{path}:{line}: {sev} [{rule}/{tag}] {e.key}: {es if lang == 'es' else en} (APA {sec})")

        for e in parse(text):
            lint_entry(e, report, lang)
    return 1 if (strict and nwarn) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
