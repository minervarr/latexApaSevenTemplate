-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check-style.lua -- advisory writing-style and bias-free-language checks of the conformance
-- checker (task P6-17). A plugin of apa7x-check.lua (plugin API 2). OPT-IN: every rule is in the tier
-- "style" (checktiers={style}), so none runs by default, all are advisory and check=strict never fails
-- on them. A check reports, it never changes the text. A false alarm is worse than a miss: each list
-- holds only strings the APA book itself prints as a thing to avoid, and a term that is also ordinary
-- in correct text (subjects, sample, seniors, invalid, the poor, Negro, high functioning) is left out.
-- Rules implemented (messages: apa7x-lang-check-style-{en,es}.def; IDs marked (prov.) are the
-- provisional IDs of the review reports, P6-18 assigns the final ones):
--   R-STYLE-3   (4.5 / 4.4)    wordy or redundant phrases printed in the book
--   R-STYLE-6   (4.8 / 4.7)    contraction (EN: can't, it's, I'm ...), "gonna"
--   R-STYLE-14  (4.16 / 4.15)  "the author(s)", "the researcher(s)" for oneself
--   R-STYLE-25  (4.14 / 4.13)  "it would appear that" (prov.)
--   R-STYLE-26  (4.18, 5.5 / 4.17, 5.5)  (s)he, s/he, he/she, she/he; ES el/ella (prov.)
--   R-STYLE-27  (4.24 / 4.22)  "between 2.5-4.0"; "both ... as well as" (ES tanto ... asi como) (prov.)
--   R-TITLE-11  (2.4 / 2.4)    title that starts with "A Study of" (prov.)
--   R-SPELL-3   (6.11 / 6.11)  e-mail, data base; "the data is"; ES neuter Latin plurals (prov.)
--   R-SPELL-4   (6.12 / 6.12)  hyphen after an -ly adverb; "self esteem" (prov.)
--   R-CAP-2     (6.14 / 6.14)  trademark symbols in running text
--   R-BIAS-11   (5.2 / 5.2)    adjectives and conditions used as nouns for people (prov.)
--   R-BIAS-3    (5.3)          age: the elderly, senile
--   R-BIAS-4    (5.4)          disability: hearing impaired, wheelchair bound ...
--   R-BIAS-5    (5.5)          birth sex, natal sex
--   R-BIAS-16   (5.5)          opposite sex, preferred pronouns (prov.)
--   R-BIAS-7    (5.7)          Caucasian, hyphenated names of racial and ethnic groups
--   R-BIAS-8    (5.8)          sexual preference, homosexual
--   R-BIAS-9    (5.9)          the homeless, welfare mothers
--   R-BIAS-12   (5.6)          patient management, "participants were run" (prov.)
-- Silent in: quotation marks and block quotations (a direct quotation keeps its words), italics (a
-- title of a work or a mention), code, math, \apaxcheckignore, references, the title page and the
-- author note, and, for the style rules, tables and captions. Text is read only in the language of
-- its run (an English list never runs over Spanish text). Not built, on purpose: the pronoun "we" of a
-- sole author (needs the author list), paragraph length (needs lines), which/that and who/that,
-- "subjects" and "sample" (acceptable, 5.6), open-ended ages, "seniors", "special needs", "high
-- functioning", "Negro", "travesti" (same string is ordinary or an identity), approximations.
local C = ...

local R = function(id, sec_en, sec_es, msg)
  C.rule{ id = id, area = "style", msg = msg, sec_en = sec_en, sec_es = sec_es, tier = "style" }
end
R("R-STYLE-3", "4.5", "4.4", "chk-style-wordy")
R("R-STYLE-6", "4.8", "4.7", "chk-style-contraction")
R("R-STYLE-14", "4.16", "4.15", "chk-style-authors")
R("R-STYLE-25", "4.14", "4.13", "chk-style-appear")
R("R-STYLE-26", "4.18, 5.5", "4.17, 5.5", "chk-style-heshe")
R("R-STYLE-27", "4.24", "4.22", "chk-style-parallel")
R("R-TITLE-11", "2.4", "2.4", "chk-style-title")
R("R-SPELL-3", "6.11", "6.11", "chk-style-tech")
R("R-SPELL-4", "6.12", "6.12", "chk-style-hyphen")
R("R-CAP-2", "6.14", "6.14", "chk-style-trademark")
R("R-BIAS-11", "5.2", "5.2", "chk-style-labels")
R("R-BIAS-3", "5.3", "5.3", "chk-style-age")
R("R-BIAS-4", "5.4", "5.4", "chk-style-disability")
R("R-BIAS-5", "5.5", "5.5", "chk-style-sex")
R("R-BIAS-16", "5.5", "5.5", "chk-style-binary")
R("R-BIAS-7", "5.7", "5.7", "chk-style-race")
R("R-BIAS-8", "5.8", "5.8", "chk-style-orientation")
R("R-BIAS-9", "5.9", "5.9", "chk-style-ses")
R("R-BIAS-12", "5.6", "5.6", "chk-style-research")

-- ---- term lists: only strings printed in the book as a thing to avoid -------------------------
-- A space in a phrase matches whitespace only (so self-esteem and opposite-sex twins stay silent); an underscore
-- matches a space or a hyphen (wheelchair_bound reads wheelchair bound and wheelchair-bound).
local L = { en = {}, es = {} }
local function add(lang, rule, list) -- lint-ok: not-ui
  for _, p in ipairs(list) do
    if type(p) == "table" then L[lang][#L[lang] + 1] = { rule = rule, phrase = p[1], not_next = p.not_next }
    else L[lang][#L[lang] + 1] = { rule = rule, phrase = p } end
  end
end
-- 4.5 / 4.4: wordy and redundant (the examples of the book)
add("en", "R-STYLE-3", { "at the present time", "for the purpose of", "they were both alike", "one and the same", "a sum total", -- lint-ok: not-ui
  "in close proximity to", "completely unanimous", "were exactly the same as", "positioned very close", "absolutely essential", -- lint-ok: not-ui
  "period of time", "has been previously found", "summarize briefly", "small in size", "the reason is because" }) -- lint-ok: not-ui
add("es", "R-STYLE-3", { "en el momento presente", "con el propósito de", "una suma total", "en la proximidad cercana de", -- lint-ok: not-ui
  "completamente unánime", "eran exactamente los mismos que", "absolutamente esencial", "se ha encontrado previamente", -- lint-ok: not-ui
  "de tamaño pequeño", "nada más y nada menos que", "periodo de tiempo", "período de tiempo", "resumir brevemente", -- lint-ok: not-ui
  "la razón es porque", "posicionado muy cerca" }) -- lint-ok: not-ui
-- 4.8: colloquialism named by the book
add("en", "R-STYLE-6", { "gonna" }) -- lint-ok: not-ui
-- 4.16 / 4.15: never the third person for oneself or the coauthors
add("en", "R-STYLE-14", { "the author(s)", "the researcher(s)" }) -- lint-ok: not-ui
add("es", "R-STYLE-14", { "el/los autor(es)", "el/los investigador(es)", "el(los) autor(es)", "los autor(es)" }) -- lint-ok: not-ui
-- 4.14: "would" used to hedge
add("en", "R-STYLE-25", { "it would appear that" }) -- lint-ok: not-ui
-- 4.18, 5.5: combination forms the book rules out
add("en", "R-STYLE-26", { "(s)he", "s/he", "he/she", "she/he" }) -- lint-ok: not-ui
add("es", "R-STYLE-26", { "él/ella", "ella/él" }) -- lint-ok: not-ui
-- 6.11: technology words and the older spellings the book names
add("en", "R-SPELL-3", { "e-mail", { "data base", not_next = { rate = true, rates = true } } }) -- lint-ok: not-ui
add("es", "R-SPELL-3", { "currícula", "córpora", "memoranda", "referenda" }) -- lint-ok: not-ui
-- 6.12: "self-" compounds always take the hyphen (closed list; "self psychology" stays correct)
add("en", "R-SPELL-4", { "self esteem", "self efficacy", "self regulation", "self report", "self reported", "self harm" }) -- lint-ok: not-ui
-- 5.2: adjectives and conditions as nouns for people
add("en", "R-BIAS-11", { "the gays", "amnesiacs", "schizophrenics", "the learning disabled", "drug users" }) -- lint-ok: not-ui
add("es", "R-BIAS-11", { "los gais", "amnésicos", "esquizofrénicos", "los discapacitados de aprendizaje", "los consumidores de drogas" }) -- lint-ok: not-ui
-- 5.3: age
add("en", "R-BIAS-3", { "the elderly", "the aged", "aging dependents", "senile", "senility" }) -- lint-ok: not-ui
add("es", "R-BIAS-3", { "abuelos desvalidos", "senil", "senilidad" }) -- lint-ok: not-ui
-- 5.4: disability
add("en", "R-BIAS-4", { "hearing_impaired", "wheelchair_bound", "confined to a wheelchair", "aids victim", "aids victims", -- lint-ok: not-ui
  "brain_damaged", "the mentally retarded", "physically challenged", "handi_capable", "substance abusers", "substance abuser" }) -- lint-ok: not-ui
add("es", "R-BIAS-4", { "atado a una silla de ruedas", "confinado a una silla de ruedas", "víctima del sida", "víctimas del sida", -- lint-ok: not-ui
  "dañado cerebral", "lisiado", "lisiados" }) -- lint-ok: not-ui
-- 5.5: sex assignment, binaries, pronouns
add("en", "R-BIAS-5", { "birth sex", "natal sex", "tranny" }) -- lint-ok: not-ui
add("es", "R-BIAS-5", { "sexo de nacimiento", "sexo natal" }) -- lint-ok: not-ui
add("en", "R-BIAS-16", { "opposite sex", "opposite gender", "preferred pronouns", "preferred pronoun" }) -- lint-ok: not-ui
add("es", "R-BIAS-16", { "sexo opuesto", "género opuesto", "pronombres preferidos" }) -- lint-ok: not-ui
-- 5.7: race and ethnicity (Negro, Oriental as an adjective for objects, and the Spanish forms are not listed)
add("en", "R-BIAS-7", { "caucasian", "caucasians", "eskimo", "afro-american", "the black race", "the white race", -- lint-ok: not-ui
  "asian-american", "african-american", "native-american", "mexican-american", "chinese-american", "japanese-american", -- lint-ok: not-ui
  "korean-american", "latino-american" }) -- lint-ok: not-ui
add("es", "R-BIAS-7", { "caucásico", "caucásica", "caucásicos", "caucásicas" }) -- lint-ok: not-ui
-- 5.8: sexual orientation
add("en", "R-BIAS-8", { "sexual preference", "homosexual", "homosexuals", "homosexuality" }) -- lint-ok: not-ui
add("es", "R-BIAS-8", { "preferencia sexual", "homosexual", "homosexuales", "homosexualidad" }) -- lint-ok: not-ui
-- 5.9: socioeconomic status
add("en", "R-BIAS-9", { "the homeless", "welfare mothers", "poverty_stricken", "welfare_reliant" }) -- lint-ok: not-ui
add("es", "R-BIAS-9", { "madres de asistencia social", "sumido en la pobreza", "sumidos en la pobreza", -- lint-ok: not-ui
  "dependiente de la asistencia social", "dependientes de la asistencia social" }) -- lint-ok: not-ui
-- 5.6: participation in research
add("en", "R-BIAS-12", { "patient management", "patient placement", "participants were run", "subjects were run" }) -- lint-ok: not-ui
add("es", "R-BIAS-12", { "manejo del paciente", "ubicación del paciente" }) -- lint-ok: not-ui

-- the -ly adverbs of the closed list (6.12, Table 6.1: no hyphen after an -ly adverb)
local LY = {} -- lint-ok: not-ui
for _, w in ipairs{ "randomly", "widely", "highly", "newly", "previously", "significantly", "relatively", "recently", -- lint-ok: not-ui
                    "poorly", "strongly", "slightly", "partially", "fully", "clearly", "closely", "socially", "culturally", -- lint-ok: not-ui
                    "emotionally", "economically", "typically", "commonly", "frequently" } do LY[w] = true end -- lint-ok: not-ui
-- people nouns after "Oriental" (the adjective stays right for rugs and other objects)
local PEOPLE = {} -- lint-ok: not-ui
for _, w in ipairs{ "people", "person", "persons", "men", "man", "women", "woman", "participants", "students", "individuals", -- lint-ok: not-ui
                    "children", "americans", "population", "race" } do PEOPLE[w] = true end -- lint-ok: not-ui
local DATA = { data = true, criteria = true, phenomena = true, curricula = true } -- lint-ok: not-ui
local SING = { is = true, was = true, has = true, does = true } -- lint-ok: not-ui
-- contractions: a closed list of stems for 're, 've, 'll, 'm, 'd and 's
local PRON = {} -- lint-ok: not-ui
for _, w in ipairs{ "i", "you", "we", "they", "he", "she", "it", "who", "that", "there", "what" } do PRON[w] = true end -- lint-ok: not-ui
local APOS_S = {} -- lint-ok: not-ui
for _, w in ipairs{ "it", "let", "that", "there", "here", "what", "who", "where", "he", "she" } do APOS_S[w] = true end -- lint-ok: not-ui
local APOS = { re = true, ve = true, ll = true, m = true, d = true } -- lint-ok: not-ui

-- ---- compile the lists ------------------------------------------------------------------------
local function compile(phrase)
  local out = {}
  for ch in phrase:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if ch == " " then out[#out + 1] = "%s+"
    elseif ch == "_" then out[#out + 1] = "[%s%-]+"
    elseif #ch == 1 and ch:match("%p") then out[#out + 1] = "%" .. ch
    else out[#out + 1] = ch end
  end
  return table.concat(out)
end
local COMPILED = { en = {}, es = {} }
for lang, list in pairs(L) do
  for _, e in ipairs(list) do COMPILED[lang][#COMPILED[lang] + 1] = { rule = e.rule, pat = compile(e.phrase), not_next = e.not_next } end
end

-- ---- helpers ----------------------------------------------------------------------------------
local function ctxflags(run)
  local l = {}
  for f in pairs(run.flags) do l[#l + 1] = f end
  table.sort(l)
  return table.concat(l, ",")
end
local function snip(text, s, e, before, after)
  local a, b = math.max(1, s - (before or 0)), math.min(#text, e + (after or 0))
  while a > 1 and a < #text and text:byte(a) >= 0x80 and text:byte(a) < 0xC0 do a = a + 1 end   -- keep UTF-8 whole
  while b < #text and text:byte(b + 1) and text:byte(b + 1) >= 0x80 and text:byte(b + 1) < 0xC0 do b = b + 1 end
  return text:sub(a, b)
end
local function rep(id, run, text, s, e, before, after)
  C.report(id, { quote = snip(text, s, e, before, after), context = ctxflags(run) })
end

-- a letter (also an accented one) next to the match means the match is only part of a longer word
local function wordchar_at(text, pos, forward)
  if pos < 1 or pos > #text then return false end
  local b = text:byte(pos)
  if b < 0x80 then return text:sub(pos, pos):match("%w") ~= nil end
  if not forward then   -- go back to the first byte of the character
    local i = pos
    while i > 1 and text:byte(i) >= 0x80 and text:byte(i) < 0xC0 do i = i - 1 end
    pos = i
  end
  local ok, cp = pcall(utf8.codepoint, text, pos)
  return ok and ((cp >= 0xC0 and cp <= 0x24F) or (cp >= 0xDF and cp <= 0xFF)) and cp ~= 0xD7 and cp ~= 0xF7
end

-- same length as the input: quotations (“ ”, « »), italic text (a title of a work, a mention), and text
-- already read by another rule are replaced by filler bytes. Then one reading copy: lower case (ASCII and
-- Latin-1 capitals, same byte length), non-breaking space and hyphen, curly apostrophe.
local function reading_copy(run)
  local t = run.text
  local function mask_pairs(txt, open, close)   -- plain finds: a bracket class would split the UTF-8 bytes
    local out, pos = {}, 1
    while true do
      local a, b = txt:find(open, pos, true)
      if not a then break end
      local c, d = txt:find(close, b + 1, true)
      if not c then break end
      out[#out + 1] = txt:sub(pos, a - 1)
      out[#out + 1] = ("\1"):rep(d - a + 1)
      pos = d + 1
    end
    out[#out + 1] = txt:sub(pos)
    return table.concat(out)
  end
  t = mask_pairs(mask_pairs(t, "“", "”"), "«", "»")
  for _, r in ipairs(run.ital or {}) do
    t = t:sub(1, r[1] - 1) .. ("\1"):rep(r[2] - r[1] + 1) .. t:sub(r[2] + 1)
  end
  t = t:lower():gsub("\195([\128-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end)
  t = t:gsub("\194\160", " "):gsub("\226\128\145", "-"):gsub("\226\128\147", "-")
  t = t:gsub("\226\128\153", "'")
  return t
end

-- find each whole-word match of a compiled pattern
local function each_match(text, pat, fn)
  local init = 1
  while true do
    local s, e = text:find(pat, init)
    if not s then return end
    if not wordchar_at(text, s - 1, false) and not wordchar_at(text, e + 1, true) then fn(s, e) end
    init = s + 1
  end
end

-- a word of the text with its position: text:gmatch over letters, apostrophes and hyphens
local function each_word(text, fn)
  for s, w, e in text:gmatch("()([%a\128-\255][%a\128-\255'%-]*)()") do fn(s, w, e) end
end

local BASE_SKIP = { bib = true, quote = true, front = true, mono = true, math = true, measure = true, ignore = true }
local function skipped(run, with_floats)
  for f in pairs(run.flags) do
    if BASE_SKIP[f] then return true end
    if with_floats and (f == "float" or f == "cell") then return true end
  end
  return false
end

-- ---- the checks -------------------------------------------------------------------------------
local STYLE = { ["R-STYLE-3"] = true, ["R-STYLE-6"] = true, ["R-STYLE-14"] = true, ["R-STYLE-25"] = true,
                ["R-STYLE-26"] = true, ["R-STYLE-27"] = true, ["R-SPELL-3"] = true, ["R-SPELL-4"] = true,
                ["R-CAP-2"] = true }   -- tables and captions are left alone for these

local function check_run(run)
  local lang = run.lang
  if lang ~= "en" and lang ~= "es" then return end
  local text = reading_copy(run)
  local nofloat = skipped(run, true)
  local function allowed(id) return C.enabled(id) and (not STYLE[id] or not nofloat) end

  for _, e in ipairs(COMPILED[lang]) do
    if allowed(e.rule) then
      each_match(text, e.pat, function(s, f)
        local nxt = e.not_next and text:match("^%s+(%a+)", f + 1)   -- a legitimate continuation (data base rate)
        if not (nxt and e.not_next[nxt]) then rep(e.rule, run, text, s, f, 0, 0) end
      end)
    end
  end

  if lang == "en" then
    if allowed("R-STYLE-6") then
      each_word(text, function(s, w, e)
        local stem, suf = w:match("^(%a+)'(%a+)$")
        local hit = false
        if w:match("^%a+n't$") then hit = true
        elseif stem and APOS[suf] and PRON[stem] then hit = true
        elseif stem and suf == "s" and APOS_S[stem] then hit = true end
        if hit then rep("R-STYLE-6", run, text, s, e - 1, 0, 0) end
      end)
    end
    if allowed("R-SPELL-3") then
      each_word(text, function(s, w, e)
        local nxt = DATA[w] and text:match("^%s+(%a+)", e)
        if nxt and SING[nxt] then rep("R-SPELL-3", run, text, s, e + #nxt, 0, 0) end
      end)
    end
    if allowed("R-SPELL-4") then
      for s, w, e in text:gmatch("()(%a+)()%-%a") do
        if LY[w] and not wordchar_at(text, s - 1, false) then rep("R-SPELL-4", run, text, s, e + 8, 0, 0) end
      end
    end
    if allowed("R-BIAS-7") then
      for s, w, e, nxt in text:gmatch("()(oriental)()%s+(%a+)") do
        if PEOPLE[nxt] and not wordchar_at(text, s - 1, false) then rep("R-BIAS-7", run, text, s, e + #nxt + 1, 0, 0) end
      end
    end
    -- both ... as well as, with no "and" between
    if allowed("R-STYLE-27") then
      for s, e in text:gmatch("()%f[%a]both%f[%A]()") do
        local stop = text:find("[%.%?!;:]", e) or #text + 1
        local seg = text:sub(e, stop - 1)
        local aw = seg:find("%f[%a]as%s+well%s+as%f[%A]")
        if aw and #seg < 200 and not seg:sub(1, aw):find("%f[%a]and%f[%A]") then
          rep("R-STYLE-27", run, text, s, e + aw + 8, 0, 0)
        end
      end
    end
  else
    if allowed("R-STYLE-27") then
      for s, e in text:gmatch("()%f[%a]tanto%f[%A]()") do
        local stop = text:find("[%.%?!;:]", e) or #text + 1
        local seg = text:sub(e, stop - 1)
        local aw = seg:find("así%s+como")
        if aw and #seg < 200 and not seg:sub(1, aw):find("%f[%a]como%f[%A]") then
          rep("R-STYLE-27", run, text, s, e + aw + 8, 0, 0)
        end
      end
    end
  end
  -- between 2.5-4.0 / entre 2.5-4.0
  if allowed("R-STYLE-27") then
    local word = lang == "es" and "entre" or "between"
    for s, e in text:gmatch("()%f[%a]" .. word .. "%s+%d[%d%.,]*%s*%-%s*%d[%d%.,]*()") do
      rep("R-STYLE-27", run, text, s, e - 1, 0, 0)
    end
  end
  if allowed("R-CAP-2") then
    for _, sym in ipairs{ "\226\132\162", "\194\174" } do   -- U+2122, U+00AE
      for s, e in text:gmatch("()" .. sym .. "()") do rep("R-CAP-2", run, text, s, e - 1, 12, 0) end
    end
  end
end

C.on("paragraph", function(head, ctx)
  if not C.enabled("R-BIAS-11") and not C.enabled("R-STYLE-3") then return end
  for _, run in ipairs(ctx.runs{ all = true }) do
    if not skipped(run, false) then check_run(run) end
  end
end)

-- title that begins with "A Study of" (2.4): only at the start or after a colon, never in the middle
-- (a title such as "Lessons From a Study of Twins" is fine)
C.on("titlepage", function(p)
  if not C.enabled("R-TITLE-11") or not p.title then return end
  local t = tostring(p.title):gsub("\\%a+%s*", " "):gsub("[{}~]", " "):lower():gsub("%s+", " ")
  t = " " .. t:gsub("^%s+", "")
  local phrases = C.lang == "es" and { "un estudio de", "una investigación experimental sobre" } -- lint-ok: not-ui
                                   or { "a study of", "an experimental investigation of" } -- lint-ok: not-ui
  for _, ph in ipairs(phrases) do
    local s = t:find("^ " .. ph .. " ") or (t:find(": " .. ph .. " ", 1, true))
    if s then C.report("R-TITLE-11", { quote = ph, page = p.page, once = true }) end
  end
end)

return C
