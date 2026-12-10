-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check-text.lua -- text checks of the conformance checker (task P6-13): numbers, statistics,
-- abbreviations, quotations, punctuation. A plugin of apa7x-check.lua (plugin API 2); it reports,
-- it never changes the text. A false alarm is worse than a miss: each pattern is narrow.
-- Rules implemented (messages: apa7x-lang-check-text-{en,es}.def):
--   R-NUM-1 (6.32, 6.33)  sentence starting with a numeral; number word 10 or more before a noun;
--                         digit below 10 before a count noun (advisory)
--   R-NUM-2 (6.36)        leading zero after p or r (p = 0.03)
--   R-NUM-9 (6.38)        five or more digits without a separator (advisory)
--   R-NUM-10 (6.39)       decade or year with an apostrophe (1960's)
--   R-STAT-5 (6.45)       hyphen typed as a minus sign after = < > or [
--   R-STAT-P604-a (6.43)  CI [..] without the level (advisory, provisional ID)
--   R-STAT-P604-b (6.44)  "mean =", "median =", "standard deviation =" (advisory, provisional ID)
--   R-EQ-4 (6.47)         "Eq. 3"
--   R-ABBR-1 (6.24)       defined abbreviation used fewer than three times (advisory)
--   R-ABBR-2 (6.25)       abbreviation used before its definition; defined in a heading
--   R-ABBR-3 (6.26)       plural unit symbol (3 cms) (advisory)
--   R-ABBR-4 (6.27)       number and unit symbol without a space (5cm); ES "hr" (advisory)
--   R-ABBR-5 (6.28)       day, week, month, year abbreviated after a number
--   R-ABBR-6 (6.29)       Latin abbreviation outside parentheses (not in italics: titles); ibid.
--   R-QUOTE-1 (8.26)      block quotation with clearly fewer than 40 words (they go inline)
--   R-QUOTE-2 (8.27)      inline quotation of 40 words or more (it is a block)
--   R-QUOTE-5 (6.7)       typed straight quotation mark (prints a closing mark where it opens)
--   R-QUOTE-9 (8.25, 8.28) quotation without a locator (advisory)
--   R-QUOTE-11 (8.34)     block quotation of 800 words or more without a copyright footnote (advisory)
--   R-PUNCT-1 (6.1)       missing space after comma or semicolon (advisory)
--   R-PUNCT-6 (6.6)       spaced em/en dash; "pp. 4-7" with a hyphen (English)
--   R-PUNCT-7 (6.7)       period or comma after the closing quotation mark (English only)
--   R-PUNCT-8 (6.8)       nested or back-to-back parentheses
--   R-TITLE-9 (2.7)       "Grant No." in the author note
--   R-CAP-1 (6.13)        sentence that starts with a lowercase name such as apa7x (tier style)
-- Silent in: code, math, \apaxcheckignore, references, tables and captions (floats, cells),
-- headings, the title page, the abstract, block quotations and text between quotation marks
-- (except the checks of quotations themselves). Not built (needs italics or the source): italic of
-- statistical symbols, footnote callout placement, undefined abbreviations, list item style.
local C = ...

local R = function(id, sec_en, sec_es, msg, sev, tier)
  C.rule{ id = id, area = "text", msg = msg, sec_en = sec_en, sec_es = sec_es, severity = sev, tier = tier }
end
R("R-NUM-1", "6.32, 6.33", "6.32, 6.33", "chk-text-num1", "advisory")
R("R-NUM-2", "6.36", "6.36", "chk-text-zero")
R("R-NUM-9", "6.38", "6.38", "chk-text-longnum", "advisory")
R("R-NUM-10", "6.39", "6.39", "chk-text-decade")
R("R-STAT-5", "6.45", "6.45", "chk-text-minus")
R("R-STAT-P604-a", "6.43", "6.43", "chk-text-ci", "advisory")
R("R-STAT-P604-b", "6.44", "6.44", "chk-text-meansym", "advisory")
R("R-EQ-4", "6.47", "6.47", "chk-text-eq")
R("R-ABBR-1", "6.24", "6.24", "chk-text-abbr1", "advisory")
R("R-ABBR-2", "6.25", "6.25", "chk-text-abbr2")
R("R-ABBR-3", "6.26", "6.26", "chk-text-abbr3", "advisory")
R("R-ABBR-4", "6.27", "6.27", "chk-text-abbr4", "advisory")
R("R-ABBR-5", "6.28", "6.28", "chk-text-abbr5")
R("R-ABBR-6", "6.29", "6.29", "chk-text-latin")
R("R-QUOTE-1", "8.26", "8.26", "chk-text-quoteshort")
R("R-QUOTE-2", "8.27", "8.27", "chk-text-quotelong")
R("R-QUOTE-5", "6.7", "6.7", "chk-text-straight", "advisory")
R("R-QUOTE-9", "8.25, 8.28", "8.25, 8.28", "chk-text-locator", "advisory")
R("R-QUOTE-11", "8.34", "8.34", "chk-text-permission", "advisory")
R("R-PUNCT-1", "6.1", "6.1", "chk-text-space", "advisory")
R("R-PUNCT-6", "6.6", "6.6", "chk-text-dash")
R("R-PUNCT-7", "6.7", "6.7", "chk-text-punct", "advisory")
R("R-PUNCT-8", "6.8", "6.8", "chk-text-paren")
R("R-TITLE-9", "2.7", "2.7", "chk-text-grant")
R("R-CAP-1", "6.13", "6.13", "chk-text-lower", nil, "style")

-- \apax@ctx@flag{ epigraph } is written with spaces in tex/apa7x-text.sty (outside expl3 syntax the
-- spaces reach Lua): accept flag names with surrounding spaces.
do
  local flag = C.flag
  C.flag = function(name) return flag((tostring(name):gsub("%s", ""))) end
end

-- ---- helpers -------------------------------------------------------------------------------
local BODY = { "float", "cell", "bib", "heading", "front", "abstract", "quote", "footnote" }
local function set(list) local s = {} for _, w in ipairs(list) do s[w] = true end return s end
local function words(s) local n = 0 for _ in s:gmatch("%S+") do n = n + 1 end return n end
local function snip(text, s, e, before, after)
  local a, b = math.max(1, s - (before or 0)), math.min(#text, e + (after or 0))
  while a > 1 and a < #text and text:byte(a) >= 0x80 and text:byte(a) < 0xC0 do a = a + 1 end   -- keep UTF-8 whole
  while b < #text and text:byte(b + 1) and text:byte(b + 1) >= 0x80 and text:byte(b + 1) < 0xC0 do b = b + 1 end
  return text:sub(a, b)
end
local function ctxflags(run)
  local l = {}
  for f in pairs(run.flags) do l[#l + 1] = f end
  table.sort(l)
  return table.concat(l, ",")
end
local function rep(id, run, text, s, e, before, after)
  C.report(id, { quote = snip(text, s, e, before, after), context = ctxflags(run) })
end

-- text between quotation marks is somebody else's words: replaced by one placeholder
local function unquote(t)
  t = t:gsub("’", "'")
  -- a URL becomes one placeholder; the closing parentheses that belong to the text around it stay
  local function url(m)
    local _, o = m:gsub("%(", "")
    local _, c = m:gsub("%)", "")
    return "\1" .. (c > o and (")"):rep(c - o) or "")
  end
  t = t:gsub("https?://%S+", url):gsub("www%.%S+", url):gsub("doi:%S+", url)
  t = t:gsub("“[^”]*”", "\1")
  t = t:gsub("«[^»]*»", "\1")
  return t
end

-- same length as the input (offsets stay valid): quoted text becomes filler bytes
local function mask_quotes(t)
  local function fill(m) return ("\1"):rep(#m) end
  t = t:gsub("“[^”]*”", fill)
  t = t:gsub("«[^»]*»", fill)
  return t
end

-- start of the sentence that holds position pos, up to its end
local function sentence_at(text, pos)
  local a = 1
  for s, e in text:gmatch("()[%.%?!]%s+()") do
    if e <= pos then a = e else break end
  end
  local b = text:find("[%.%?!]%s", pos) or #text
  return text:sub(a, b)
end

local NOT_END2 = set{ "al", "ed", "no", "pp", "vs", "cf", "et", "dr", "mr", "ms", "st" }
local NOT_END = set{ "approx", "para", "sect", "chap", "vols", "sept", "dept", "figs", "tabs", "ca", "vol", "suppl", "supp",
                     "eds", "nos", "fig", "chap", "appx", "refs", "eqs", "secs", "ed", "no", "pp", "trans", "rev", "ext" }


local function filter(runs, skip)
  local sk = set(skip)
  sk.mono, sk.math, sk.measure, sk.ignore = true, true, true, true
  local out = {}
  for _, r in ipairs(runs) do
    local ok = true
    for f in pairs(r.flags) do if sk[f] then ok = false; break end end
    if ok then out[#out + 1] = r end
  end
  return out
end

-- ---- numbers ---------------------------------------------------------------------------------
local NUMW = { en = {}, es = {} }
for _, w in ipairs{ "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", -- lint-ok: not-ui
                    "eighteen", "nineteen", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", -- lint-ok: not-ui
                    "eighty", "ninety" } do NUMW.en[w] = true end -- lint-ok: not-ui
for _, t in ipairs{ "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety" } do -- lint-ok: not-ui
  for _, u in ipairs{ "one", "two", "three", "four", "five", "six", "seven", "eight", "nine" } do -- lint-ok: not-ui
    NUMW.en[t .. "-" .. u] = true
  end
end
for _, w in ipairs{ "diez", "once", "doce", "trece", "catorce", "quince", "diecisiete", "dieciocho", -- lint-ok: not-ui
                    "dieciséis", "diecinueve", "veinte", "treinta", "cuarenta", "cincuenta", "sesenta", "setenta", -- lint-ok: not-ui
                    "ochenta", "noventa" } do NUMW.es[w] = true end -- lint-ok: not-ui
local NOT_NOUN = set{ "hundred", "thousand", "million", "billion", "cien", "mil", "millones", "and", "or", "to", "of", "y", "o", "de", "a", "al" } -- lint-ok: not-ui
local BEFORE_OK = { en = set{ "the", "these", "those", "all", "a", "an", "one", "of" }, -- lint-ok: not-ui
                    es = set{ "los", "las", "el", "la", "de", "del", "uno", "una", "un", "todos", "todas" } } -- lint-ok: not-ui
local COUNT = { en = set{ "participants", "students", "children", "people", "items", "trials", "groups", "conditions", -- lint-ok: not-ui
                          "studies", "samples", "adults", "patients", "sessions", "questions" }, -- lint-ok: not-ui
                es = set{ "participantes", "estudiantes", "niños", "niñas", "personas", "ítems", "ensayos", "grupos", -- lint-ok: not-ui
                          "condiciones", "estudios", "muestras", "adultos", "pacientes", "sesiones", "preguntas" } } -- lint-ok: not-ui
local LABEL = set{ "table", "figure", "step", "grade", "group", "study", "item", "chapter", "p", "pp", "experiment", -- lint-ok: not-ui
                   "phase", "wave", "tabla", "figura", "paso", "grado", "grupo", "estudio", "ítem", "capítulo", -- lint-ok: not-ui
                   "experimento", "fase", "ola", "no", "n", "year", "cohort", "session", "trial", "studies", "block", -- lint-ok: not-ui
                   "condition", "año", "cohorte", "sesión", "ensayo", "estudios", "bloque", "condición", "grupos" } -- lint-ok: not-ui -- lint-ok: not-ui

local function check_numbers(run, text, atstart)
  local lang = run.lang
  -- a sentence that begins with a numeral
  local from = 1
  while true do
    local s, e, pre, punct = text:find("([%a\128-\255%)])([%.%?!])%s+%d", from)
    if not s then break end
    local ok = true
    if pre ~= ")" then
      local w = text:sub(1, s):match("([%a\128-\255]+)$") or ""
      if #w < 4 or NOT_END[w:lower()] then ok = false end
    end
    if ok then rep("R-NUM-1", run, text, s, e, 14, 12) end
    from = e
  end
  -- number words from ten before a noun
  for s, w, e in text:gmatch("()([%a\128-\255%-]+)()") do
    if NUMW[lang] and NUMW[lang][w] and s > 1 then
      local nxt = text:match("^%s+(%l[%l\128-\255]*)", e)
      local prev = (text:sub(1, s - 1):match("([%a\128-\255]+)%s+$") or ""):lower()
      local before = text:sub(1, s - 1):match("(%S)%s*$")
      if nxt and not NOT_NOUN[nxt] and not BEFORE_OK[lang][prev] and before ~= "\1" and not text:sub(1, s - 1):match("[%.%?!:]%s*$") then
        rep("R-NUM-1", run, text, s, e + #nxt, 12, 0)
      end
    end
  end
  -- a digit below 10 before a plain count noun (silent when a larger number is in the sentence)
  for s, d, e in text:gmatch("()(%d)()") do
    local pc, nc = text:sub(s - 1, s - 1), text:sub(e, e)
    if (s == 1 or pc:match("[%s%(]")) and nc == " " then
      local noun = text:match("^%s([%a\128-\255]+)", e)
      if noun and COUNT[lang] and COUNT[lang][noun] then
        local prev = (text:sub(1, s - 1):match("([%a\128-\255]+)%.?%s+$") or ""):lower()
        local sent = sentence_at(text, s)
        local series = text:sub(1, s - 1):find("%d%s+[andortyoe]+%s+$") ~= nil   -- "Studies 1 and 2 participants"
        if not LABEL[prev] and not series and not sent:find("%d%d") and not sent:find("%d[%.,]%d") then
          rep("R-NUM-1", run, text, s, e + #noun, 12, 0)
        end
      end
    end
  end
end

local function check_stats(run, text)
  local t = text:gsub("≤", "<"):gsub("≥", ">")
  -- leading zero after p or r
  for s, e in t:gmatch("%f[%a]()[pr]%s*[=<>]%s*%-?0%.%d()") do
    C.report("R-NUM-2", { quote = t:sub(s, e - 1), context = ctxflags(run) })
  end
  -- hyphen typed as a minus sign
  for s, e in t:gmatch("()[=<>%[]%s*%-[%.%d]()") do
    C.report("R-STAT-5", { quote = snip(t, s - 8, e, 0, 4), context = ctxflags(run) })
  end
  if run.lang == "en" then
    for s, e in t:gmatch("()%f[%u]CIs?%f[%U]%s*%[()") do
      local prefix = t:sub(1, s - 1)
      if not prefix:find("%d%s*%%%s*$") and not prefix:find("%%%s*CI") then
        C.report("R-STAT-P604-a", { quote = snip(t, s - 6, e, 0, 8), context = ctxflags(run) })
      end
    end
  end
  local terms = run.lang == "es" and { "media", "mediana", "desviación estándar" }  -- lint-ok: not-ui
                                 or { "mean", "median", "standard deviation" }      -- lint-ok: not-ui
  for _, term in ipairs(terms) do
    local from = 1
    while true do
      local s, e = t:find("%f[%a]" .. term .. "%s*=%s*%-?%.?%d", from)
      if not s then break end
      C.report("R-STAT-P604-b", { quote = t:sub(s, e), context = ctxflags(run) })
      from = e + 1
    end
  end
  -- Eq. 3
  local eq = run.lang == "es" and "Ecs?" or "Eqs?"
  for s, e in t:gmatch("()%f[%a]" .. eq .. "%.%s*%(?%d()") do
    C.report("R-EQ-4", { quote = snip(t, s, e - 1, 0, 0), context = ctxflags(run) })
  end
end

local COUNT_ANY = set{ "participants", "people", "students", "children", "cases", "trials", "items", "words", "adults", -- lint-ok: not-ui
                       "patients", "respondents", "observations", "samples", "grams", "dollars", "euros", "participantes", -- lint-ok: not-ui
                       "personas", "estudiantes", "niños", "casos", "ensayos", "ítems", "palabras", "adultos", "pacientes", -- lint-ok: not-ui
                       "gramos", "dólares", "g", "kg", "mg", "km", "m", "cm", "mm", "ml", "ms" } -- lint-ok: not-ui
local function check_numfmt(run, text, nolong)
  -- decades with an apostrophe
  for s, e in text:gmatch("()%f[%d][12]%d%d0[’']s()") do
    local y = text:sub(s, s + 3)
    if y:match("^1%d%d0$") or y:match("^20%d0$") then
      C.report("R-NUM-10", { quote = snip(text, s - 4, e - 1, 0, 0), context = ctxflags(run) })
    end
  end
  for s, e in text:gmatch("()%f[%a]the %d0[’']s()") do
    C.report("R-NUM-10", { quote = text:sub(s, e - 1), context = ctxflags(run) })
  end
  if nolong then return end
  local SKIP = set{ "p", "pp", "isbn", "doi", "orcid", "no", "id", "para", "paras", "tel", "issn", "pmid", "pmcid" }
  for s, digits, e in text:gmatch("()(%d+)()") do
    if #digits >= 5 then
      local pc, nc, nn = text:sub(s - 1, s - 1), text:sub(e, e), text:sub(e + 1, e + 1)
      local ppc = text:sub(s - 2, s - 2)
      local bad = pc:match("[%w%-/:_#]") or (pc:match("[%.,]") and ppc:match("%d"))
                  or nc:match("[%w%-/:_]") or (nc:match("[%.,]") and nn:match("%d"))
      local prevw = (text:sub(1, s - 1):match("(%a+)%.?%s*#?$") or ""):lower()
      local nextw = (text:match("^%s+([%a\128-\255]+)", e) or ""):lower()
      local counted = COUNT_ANY[nextw] or (pc == "$" or pc == "€")
      if not bad and not SKIP[prevw] and counted then
        C.report("R-NUM-9", { quote = snip(text, s - 10, e - 1, 0, 6), context = ctxflags(run) })
      end
    end
  end
end

-- ---- units and abbreviations -------------------------------------------------------------------
local PLURAL = set{ "cms", "mms", "kms", "kgs", "mgs", "mls", "hrs", "mins", "secs" }
local TIME = set{ "yr", "yrs", "wk", "wks", "mo", "mos" }
local UNIT = set{ "cm", "mm", "km", "kg", "mg", "ml", "hr", "min", "Hz", "kHz" }

local function check_units(run, text)
  for s, w, e in text:gmatch("%d%s+()(%a+)()") do
    if PLURAL[w] then C.report("R-ABBR-3", { quote = snip(text, s - 4, e - 1, 0, 0), context = ctxflags(run) })
    elseif run.lang == "en" and TIME[w] then
      C.report("R-ABBR-5", { quote = snip(text, s - 4, e - 1, 0, 0), context = ctxflags(run) })
    elseif run.lang == "es" and (w == "hr" or w == "hrs") then
      C.report("R-ABBR-4", { quote = snip(text, s - 4, e - 1, 0, 0), context = ctxflags(run) })
    end
  end
  for s, w, e in text:gmatch("()%d(%a+)()") do
    local pc = text:sub(s - 1, s - 1)
    local lastdigit = text:sub(s, s)
    if UNIT[w] and not pc:match("[%a%-/:_%.]") and lastdigit ~= "" and not text:sub(e, e):match("%w") then
      C.report("R-ABBR-4", { quote = snip(text, s - 2, e - 1, 0, 0), context = ctxflags(run) })
    end
  end
end

local ALLOW = set{ "M", "SD", "SE", "DE", "df", "gl", "ES", "CI", "IC", "IQ", "DNA", "ADN", "RNA", "ARN", "AIDS", "SIDA",
                   "USA", "EE", "UU", "UK", "US", "DVD", "PDF", "DOI", "URL", "APA", "PhD", "ID", "TV", "OK", "CV",
                   "NATO", "OTAN", "NASA", "AM", "PM", "AD", "BC", "HTML", "PC" }
local ROMAN = "^[IVXLCDM]+$"
local abbr = { def = {}, before = {}, fuse = {}, seq = 0 }

local function abbr_token(w)
  local base = w:match("^(%u[%u%d%-]*[%u%d])s$") or w
  if #base < 2 or ALLOW[base] or base:match(ROMAN) then return nil end
  if not base:match("^%u[%u%d]*%-?[%u%d]*$") then return nil end
  return base
end

local function scan_abbr(run, text, counting_only)
  local defstart = {}
  if not counting_only then
    for s, w in text:gmatch("[%(%[]()(%u[%u%d%-]*[%u%d]s?)[%)%];]") do
      if text:sub(1, s - 2):match("%a%s$") and abbr_token(w) then defstart[s] = true end
    end
  end
  for s, w in text:gmatch("()([%w%-]+)") do
    local tok = abbr_token(w)
    if tok then
      if counting_only then
        abbr.fuse[tok] = (abbr.fuse[tok] or 0) + 1
      elseif defstart[s] then
        if not abbr.def[tok] then abbr.def[tok] = { n = 0, page = tex.count[0] } end
      elseif abbr.def[tok] then
        abbr.def[tok].n = abbr.def[tok].n + 1
      elseif not abbr.before[tok] then
        abbr.before[tok] = { page = tex.count[0], context = ctxflags(run) }
      end
    end
  end
end

-- ---- Latin abbreviations -----------------------------------------------------------------------
local LATIN = { en = { "e%.g%.", "i%.e%.", "etc%.", "cf%.", "viz%.", "vs%." },
                es = { "e%.g%.", "i%.e%.", "etc%.", "cf%.", "viz%.", "vs%." } }
local function in_italic(run, pos)
  for _, r in ipairs(run.ital or {}) do if pos >= r[1] and pos <= r[2] then return true end end
  return false
end

local function check_latin(runs)
  local depth = 0
  for _, run in ipairs(runs) do
    local text = mask_quotes(run.text)
    local pos = 1
    local marks = {}
    for _, pat in ipairs(LATIN[run.lang] or {}) do
      for s, e in text:gmatch("()%f[%a]" .. pat .. "()") do
        if not in_italic(run, s) then marks[#marks + 1] = { s, e } end   -- a title in italics is left alone
      end
    end
    table.sort(marks, function(a, b) return a[1] < b[1] end)
    local i = 1
    for _, m in ipairs(marks) do
      while pos < m[1] do
        local ch = text:sub(pos, pos)
        if ch == "(" or ch == "[" then depth = depth + 1
        elseif (ch == ")" or ch == "]") and depth > 0 then depth = depth - 1 end
        pos = pos + 1
      end
      if depth == 0 then
        C.report("R-ABBR-6", { quote = snip(text, m[1] - 20, m[2] - 1, 0, 0), context = ctxflags(run) })
      end
    end
    while pos <= #text do
      local ch = text:sub(pos, pos)
      if ch == "(" or ch == "[" then depth = depth + 1
      elseif (ch == ")" or ch == "]") and depth > 0 then depth = depth - 1 end
      pos = pos + 1
    end
    for s, e in text:gmatch("()%f[%a][Ii]b[ií]d%.?()") do
      C.report("R-ABBR-6", { quote = text:sub(s, e - 1), context = ctxflags(run) })
    end
  end
end

-- ---- punctuation -------------------------------------------------------------------------------
local function check_punct(run, text, first)
  -- a closing mark where an opening one belongs: typed straight quotation mark
  for s in text:gmatch("()”") do
    local before = text:sub(1, s - 1)
    local pc = before:match("[\0-\127\194-\244][\128-\191]*$")
    local nc = text:sub(s + 3, s + 3)
    local opening_pos = (pc == nil and first) or (pc and pc:match("^[%s%(%[]$")) or pc == "—"
    if opening_pos and (nc:match("%w") or nc:match("[\195\196\197]")) then
      C.report("R-QUOTE-5", { quote = snip(text, s - 3, s + 12, 0, 0), context = ctxflags(run) })
    end
  end
  -- comma or period after the closing mark
  -- (a title in quotation marks inside a citation, printed by biblatex-apa: ("Title", 2020), is silent)
  for s, mark in (run.lang == "en" and text or ""):gmatch("()([”»])[%.,]") do
    local rest = text:sub(s + #mark + 1)
    local cite = rest:match("^%s*%d%d%d%d") or rest:match("^%s*n%.d%.") or rest:match("^%s*s%.f%.")
    if not cite then C.report("R-PUNCT-7", { quote = snip(text, s - 18, s + #mark, 0, 1), context = ctxflags(run) }) end
  end
  local t = unquote(text)
  -- missing space after a comma or semicolon between lowercase words
  for s, e in t:gmatch("()%l%l[,;]%l%l()") do
    local tokstart = (t:sub(1, s):match(".*()%s") or 0) + 1
    local tok = (t:match("^%S+", tokstart) or ""):gsub("[%.,;:%)%]%?!]+$", "")
    if not tok:find("[/@_\\:%.]") and not tok:find("www") then
      C.report("R-PUNCT-1", { quote = tok, context = ctxflags(run) })
    end
  end
  -- spaced dashes and hyphen in a page range (English)
  if run.lang == "en" then
    for _, d in ipairs{ "—", "–" } do
      for s in t:gmatch("()" .. d) do
        local before, after = t:sub(s - 1, s - 1), t:sub(s + #d, s + #d)
        if (s > 1 and before == " ") or (s > 1 and after == " ") then
          C.report("R-PUNCT-6", { quote = snip(t, s - 12, s + #d + 12, 0, 0), context = ctxflags(run) })
        end
      end
    end
    for s, e in t:gmatch("()%f[%a]pp%.%s*%d+%-%d+()") do
      C.report("R-PUNCT-6", { quote = t:sub(s, e - 1), context = ctxflags(run) })
    end
  end
  -- nested and back-to-back parentheses (a group of up to three characters, as in (s) or (a), is left alone)
  local stack = {}
  for pos, ch in t:gmatch("()([%(%)])") do
    if ch == "(" then
      stack[#stack + 1] = pos
    elseif #stack > 0 then
      local open = table.remove(stack)
      if #stack >= 1 and pos - open - 1 > 3 then
        C.report("R-PUNCT-8", { quote = t:sub(math.max(1, stack[#stack] - 0), pos), context = ctxflags(run) })
      end
    end
  end
  for s, e in t:gmatch("()%)%s+%(()") do
    local before = t:sub(1, s):match("%(([^%(%)]*)%)$") or ""
    local after = t:match("^([^%(%)]*)%)", e) or ""
    if #before > 3 and #after > 3 then
      C.report("R-PUNCT-8", { quote = snip(t, s - 14, e + 14, 0, 0), context = ctxflags(run) })
    end
  end
  -- (a)(b)-free: sentence that starts with a lowercase name mixing letters and digits (style tier)
  if C.enabled("R-CAP-1") then
    local function lowerstart(pos)
      local w = t:match("^(%l[%w]*)", pos)
      if w and #w >= 3 and (w:find("%d") or w:find("%u")) then
        C.report("R-CAP-1", { quote = w, context = ctxflags(run) })
      end
    end
    if first then lowerstart(1) end
    for w, pos in t:gmatch("(%a+)[%.%?!]%s+()") do
      if #w >= 2 and not NOT_END[w:lower()] and not NOT_END2[w:lower()] then lowerstart(pos) end
    end
  end
end

-- ---- quotations ------------------------------------------------------------------------------
local LOC = { "%f[%a]pp?%.%s*%d", "%f[%a]paras?%.", "párr%.", "pág%.", "págs%.", "%f[%a][Cc]hapter%s+%d", "cap%.%s*%d",
              "%f[%a]Tables?%s+%d", "%f[%a]Figures?%s+%d", "Tabla", "Figura", "%f[%a]slide", "%f[%a]lines?%s+%d", -- lint-ok: not-ui
              "%d+:%d%d", "%f[%a][Ss]ection", "%f[%a][Ss]ecci", "%(%u%d+%)", "%(P%a*%s?%d+%)", "%f[%a]sec%.", "%f[%a]verse", "%f[%a]min%.", "%f[%a]Art%.", "%f[%a]Eq" }
local function has_locator(s)
  for _, pat in ipairs(LOC) do if s:find(pat) then return true end end
  return false
end
-- a citation with a year (or n.d.) is there: only then is a missing locator a certain finding
local function has_cite(s)
  return s:find("[%(,]%s*%d%d%d%d[a-z]?[%),;]") ~= nil or s:find("%f[%a]n%.d%.") ~= nil or s:find("%f[%a]s%.f%.") ~= nil
end

local blk = nil   -- block quotation being collected: { words, page, tail }
local footnotes = {}
local blocks = {}

local function close_block(after)
  local b = blk
  blk = nil
  if not b then return end
  if b.words < 35 then
    C.report("R-QUOTE-1", { quote = b.tail, page = b.page })
  end
  local whole = b.tail .. " " .. (after or "")
  if has_cite(whole) and not has_locator(whole) and b.words >= 8 then
    C.report("R-QUOTE-9", { quote = b.tail, page = b.page })
  end
  if b.words >= 800 then blocks[#blocks + 1] = { page = b.page, quote = b.tail } end
end

local function check_inline_quotes(runs)
  local joined = {}
  for _, r in ipairs(runs) do joined[#joined + 1] = r.text end
  local para = table.concat(joined, " ")
  for _, run in ipairs(runs) do
    for s, q, e in run.text:gmatch("()“([^”]*)”()") do
      local n = words(q)
      if n >= 40 then
        C.report("R-QUOTE-2", { quote = q:sub(1, 60) .. " ...", context = ctxflags(run) })
      end
      if n >= 8 and has_cite(para) and not has_locator(para) then
        C.report("R-QUOTE-9", { quote = q:sub(1, 60) .. " ...", context = ctxflags(run) })
      end
    end
  end
end

-- ---- paragraph handler --------------------------------------------------------------------
C.on("paragraph", function(head, ctx)
  local flags = ctx.flags()
  local mine = ctx.runs{ all = true }
  local function mytext()
    local t = {}
    for _, r in ipairs(filter(mine, {})) do t[#t + 1] = r.text end
    return table.concat(t)
  end
  if flags.footnote then
    footnotes[#footnotes + 1] = mytext():lower()
  end
  if flags.epigraph then return end   -- an epigraph is not a block quotation (flag set by the class, P6-04.4)
  if flags.quote and not flags.footnote then
    local t = mytext()
    if t:find("%S") then
      blk = blk or { words = 0, page = tex.count[0], tail = "" }
      blk.words = blk.words + words(t)
      blk.tail = t:sub(-70)
    end
    return
  end
  if blk and not flags.footnote and not flags.cell and not flags.float then
    close_block(mytext():sub(1, 120))
  end
  -- counts of abbreviations inside tables, figures and notes
  local all = filter(mine, {})
  for _, run in ipairs(all) do
    if run.flags.float or run.flags.cell or run.flags.footnote or run.flags.abstract or run.flags.heading then
      scan_abbr(run, unquote(run.text), true)
    end
  end
  local runs = filter(mine, BODY)
  if #runs == 0 then return end
  local firstall = mine[1]
  local nolong = (token.get_macro("g_apax_opt_thousands_tl") == "thinspace")
                 or (token.get_macro("g_apax_opt_thousands_tl") == "auto" and C.lang == "es")
  for _, run in ipairs(runs) do
    local text = unquote(run.text)
    local first = (run == firstall)
    check_numbers(run, text, first)
    check_stats(run, text)
    check_numfmt(run, text, nolong)
    check_units(run, text)
    check_punct(run, run.text, first)
    scan_abbr(run, text, false)
  end
  check_latin(runs)
  check_inline_quotes(runs)
end)

-- ---- headings, title page, end ------------------------------------------------------------------
C.on("heading", function(p)
  local t = tostring(p.title or "")
  for w in t:gmatch("[%w%-]+") do
    local tok = abbr_token(w)
    if tok then abbr.fuse[tok] = (abbr.fuse[tok] or 0) + 1 end
  end
  for s, w in t:gmatch("%(()(%u[%u%d%-]*[%u%d])%)") do
    if abbr_token(w) then C.report("R-ABBR-2", { quote = w .. " (heading)", page = p.page }) end
  end
end)

C.on("titlepage", function(p)
  if not p.authornote then return end
  local raw = (token.get_macro("apax@authornote") or ""):gsub("~", " "):lower()
  local pats = { "grant%s+no%.?%s*[%w%-]", "grant%s+\\?#", "award%s+no%.?%s*[%w%-]", "award%s+\\?#",
                 "beca%s+n[\195\186u]m%.?%s*[%w%-]", "beca%s+\\?#", "subvenci[\195\179o]n%s+n[\195\186u]m%.?%s*[%w%-]",
                 "subvenci[\195\179o]n%s+\\?#", "proyecto%s+n[\195\186u]m%.?%s*[%w%-]", "proyecto%s+\\?#" }
  for _, pat in ipairs(pats) do
    local s, e = raw:find(pat)
    if s then
      C.report("R-TITLE-9", { quote = raw:sub(s, e), page = p.page })
      break
    end
  end
end)

C.on("finish", function()
  for tok, d in pairs(abbr.def) do
    local b = abbr.before[tok]
    if b then C.report("R-ABBR-2", { quote = tok, page = b.page, context = b.context }) end
    local total = d.n + (abbr.fuse[tok] or 0)
    if total < 2 then C.report("R-ABBR-1", { quote = tok, page = d.page }) end
  end
  for _, b in ipairs(blocks) do
    local found = false
    for _, f in ipairs(footnotes) do
      if f:find("copyright") or f:find("public domain") or f:find("permission")
         or f:find("derechos de autor") or f:find("dominio público") or f:find("permiso") then
        found = true
        break
      end
    end
    if not found then C.report("R-QUOTE-11", { quote = b.quote, page = b.page }) end
  end
  if blk then close_block("") end
end)

return C
