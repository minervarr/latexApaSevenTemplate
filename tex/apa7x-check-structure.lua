-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check-structure.lua -- structure checks of the conformance checker (task P6-15): title page,
-- running head, abstract, keywords, headings, appendices, order of pages. A plugin of apa7x-check.lua
-- (plugin API 2); it reports, it never changes the text. A false alarm is worse than a miss.
-- Rules implemented (messages: apa7x-lang-check-structure-{en,es}.def):
--   R-RHEAD-1 (2.8, 2.1)   manuscript (mode man only) without \shorttitle (running head on)
--   R-RHEAD-4 (2.8)        running head typed with the APA 6 label ``Running head:''
--   R-TITLE-6 (2.2, 2.3)   student title page without course, instructor or due date
--   R-TITLE-12 (2.5)       title or degree in the byline; suffix after a comma (provisional ID)
--   R-TITLE-13 (2.6)       more than two affiliations for one author; affiliation ids that do not match
--                          (provisional ID)
--   R-ETH-8 (1.20, 2.7)    author note without disclosures (advisory)
--   R-TITLE-14 (2.7)       author note without contact; email followed by a period; ORCID with a wrong
--                          check digit or without the URL (provisional ID)
--   R-ABS-3 (2.9)          abstract with more than one paragraph (man, jou, stu)
--   R-ABS-4 (2.9)          abstract of more than 250 words (man, jou, stu)
--   R-ABS-5 (2.10)         keywords: final period, semicolons, fewer than three or more than five (advisory)
--   R-TEXT-3 (2.11)        first heading is ``Introduction'' (any case, final period; ES ``Introduccion'')
--   R-HEAD-6 (2.27)        heading typed with a number (``1. Method'')
--   R-HEAD-P604-a (2.26)   a section with exactly one subsection (provisional ID, advisory)
--   R-CAP-5 (6.17)         English headings in title case: capitalized minor word, lowercase word of four
--                          letters or more; Spanish headings: title case copied from English (advisory)
--   R-APPX-7 (2.14)        appendix never mentioned in the text; letters not in the order of first mention
--   R-A11Y-6 (--)          language of the PDF differs from lang= (provisional ID)
--   R-TEXT-1 (2.17)        body headings after the reference list; the reference list printed twice
--   R-LONG-2 (2.18)        mode=long: the page numbers restart right after the title page
-- Silent in: mode long for the checks of the other modes, masked papers (identity cleared),
-- code, math, \apaxcheckignore. Not built (ambiguous or needs a class change): see the task log.
local C = ...

local R = function(id, sec_en, sec_es, msg, sev, tier)
  C.rule{ id = id, area = "structure", msg = msg, sec_en = sec_en, sec_es = sec_es, severity = sev, tier = tier }
end
R("R-RHEAD-1", "2.8, 2.1", "2.8, 2.1", "chk-struct-rhead1")
R("R-RHEAD-4", "2.8", "2.8", "chk-struct-rhead4")
R("R-TITLE-6", "2.2, 2.3", "2.2, 2.3", "chk-struct-stutitle", "advisory")
R("R-TITLE-12", "2.5", "2.5", "chk-struct-name")
R("R-TITLE-13", "2.6", "2.6", "chk-struct-affil")
R("R-ETH-8", "1.20, 2.7", "1.20, 2.7", "chk-struct-disclosure", "advisory")
R("R-TITLE-14", "2.7", "2.7", "chk-struct-note", "advisory")
R("R-ABS-3", "2.9", "2.9", "chk-struct-abspar")
R("R-ABS-4", "2.9", "2.9", "chk-struct-abswords")
R("R-ABS-5", "2.10", "2.10", "chk-struct-keywords", "advisory")
R("R-TEXT-3", "2.11", "2.11", "chk-struct-intro")
R("R-HEAD-6", "2.27", "2.27", "chk-struct-headnum")
R("R-HEAD-P604-a", "2.26", "2.26", "chk-struct-lone", "advisory")
R("R-CAP-5", "6.17", "6.17", "chk-struct-case", "advisory", "style")
R("R-APPX-7", "2.14", "2.14", "chk-struct-appx")
R("R-APPX-2", "2.14", "2.14", "chk-struct-appxorder")
R("R-A11Y-6", "2.1", "2.1", "chk-struct-pdflang")
R("R-TEXT-1", "2.17", "2.17", "chk-struct-order")
R("R-LONG-2", "2.18", "2.18", "chk-struct-frontmatter")

-- ---- helpers -------------------------------------------------------------------------------
local function opt(name) return token.get_macro("g_apax_opt_" .. name .. "_tl") or "" end
local function set(list) local s = {} for _, w in ipairs(list) do s[w] = true end return s end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- top-level brace groups of a string: "{a}{b {c}}" -> { "a", "b {c}" }
local function groups(s)
  local out, depth, start = {}, 0, nil
  local i = 1
  while i <= #s do
    local ch = s:sub(i, i)
    if ch == "\\" then i = i + 1   -- an escaped character (\{ \}) is no brace
    elseif ch == "{" then
      if depth == 0 then start = i + 1 end
      depth = depth + 1
    elseif ch == "}" then
      depth = depth - 1
      if depth == 0 and start then out[#out + 1] = s:sub(start, i - 1); start = nil end
      if depth < 0 then depth = 0 end
    end
    i = i + 1
  end
  return out
end

-- comma list with braces: "a={x, y}, b=z" -> { { "a", "x, y" }, { "b", "z" } }
local function keyvals(s)
  local items, depth, cur = {}, 0, {}
  for i = 1, #s do
    local ch = s:sub(i, i)
    if ch == "{" then depth = depth + 1 elseif ch == "}" then depth = depth - 1 end
    if ch == "," and depth == 0 then items[#items + 1] = table.concat(cur); cur = {}
    else cur[#cur + 1] = ch end
  end
  items[#items + 1] = table.concat(cur)
  local out = {}
  for _, it in ipairs(items) do
    local k, v = it:match("^%s*([%w%-]+)%s*=%s*(.-)%s*$")
    if k then
      if v:sub(1, 1) == "{" and v:sub(-1) == "}" then v = v:sub(2, -2) end
      out[k] = v
    end
  end
  return out
end

-- ---- title page -----------------------------------------------------------------------------
local TITLES = set{ "Dr.", "Dr", "Mr.", "Mr", "Mrs.", "Mrs", "Ms.", "Prof.", "Prof", "PhD", "Ph.D.", "EdD", "Ed.D.", -- lint-ok: not-ui
                    "MD", "M.D.", "MA", "MSc", "RN", "Dra.", "Lic.", "Mtro.", "Mtra.", "Ing.", "Dra" } -- lint-ok: not-ui

local function orcid_ok(digits)   -- ISO 7064 mod 11-2 over the first 15 digits
  local total = 0
  for i = 1, 15 do total = (total + tonumber(digits:sub(i, i))) * 2 end
  local r = (12 - total % 11) % 11
  return digits:sub(16, 16) == (r == 10 and "X" or tostring(r))
end

local function check_authors(p)
  local seq = token.get_macro("g_apax_authors_seq") or ""
  local affs = token.get_macro("g_apax_affiliations_seq") or ""
  local authors, affids = {}, {}
  for _, item in ipairs(groups(seq)) do
    local g = groups(item)
    if #g >= 2 then authors[#authors + 1] = { ids = trim(g[1]), name = g[2] } end
  end
  for _, item in ipairs(groups(affs)) do
    local g = groups(item)
    if #g >= 1 then affids[#affids + 1] = trim(g[1]) end
  end
  local idlist = function(s)
    local t = {}
    for id in s:gmatch("[^,%s]+") do t[#t + 1] = id end
    return t
  end
  local used = {}
  for _, a in ipairs(authors) do
    local plain = a.name:gsub("\\%a+", " "):gsub("[{}]", " ")
    -- a title or a degree as a whole token (case-sensitive: the name ``Ma'' alone is not MA)
    for tok in plain:gmatch("[^%s,]+") do
      if TITLES[tok] then
        C.report("R-TITLE-12", { quote = trim(plain), page = p.page, once = true }); break
      end
    end
    if plain:find(",%s*Jr%.?%s*$") or plain:find(",%s*Sr%.?%s*$") or plain:find(",%s*I[IV]?I?%s*$") then
      C.report("R-TITLE-12", { quote = trim(plain), page = p.page, once = true })
    end
    local ids = idlist(a.ids)
    if #ids > 2 then C.report("R-TITLE-13", { quote = trim(plain) .. " (" .. a.ids .. ")", page = p.page, once = true }) end
    for _, id in ipairs(ids) do used[id] = true end
  end
  -- ids that do not match: only when both sides use ids
  local known, anyaffid = {}, false
  for _, id in ipairs(affids) do if id ~= "" then known[id] = true; anyaffid = true end end
  local anyauthid = false
  for _, a in ipairs(authors) do if a.ids ~= "" then anyauthid = true end end
  if anyaffid and anyauthid then
    for _, id in ipairs(affids) do
      if id ~= "" and not used[id] then
        C.report("R-TITLE-13", { quote = "affiliation " .. id, page = p.page, once = true })
      end
    end
    for _, a in ipairs(authors) do
      for _, id in ipairs(idlist(a.ids)) do
        if not known[id] then C.report("R-TITLE-13", { quote = "author id " .. id, page = p.page, once = true }) end
      end
    end
  end
end

local function check_note(p, mode)
  local raw = token.get_macro("apax@authornote") or ""
  if raw:gsub("%s", "") == "" then return end
  local kv = keyvals(raw)
  local function has(k) return kv[k] ~= nil and trim(kv[k]) ~= "" end
  if mode == "man" or mode == "jou" then
    if not has("disclosures") then
      C.report("R-ETH-8", { quote = "disclosures", page = p.page, once = true })
    end
    if not has("correspondence") and not has("email") then
      C.report("R-TITLE-14", { quote = "correspondence", page = p.page, once = true })
    end
  end
  -- an email address never ends with a period: the sentence period was typed inside the address
  for addr in raw:gmatch("[%w%._%+%-]+@[%w%-][%w%-%.]*") do
    if addr:sub(-1) == "." and addr:find("%.%a%a+%.$") then
      C.report("R-TITLE-14", { quote = addr, page = p.page, once = true })
    end
  end
  local from = 1
  while true do
    local s, e = raw:find("%d%d%d%d%-%d%d%d%d%-%d%d%d%d%-%d%d%d[%dX]", from)
    if not s then break end
    from = e + 1
    local num = raw:sub(s, e)
    local pre = raw:sub(math.max(1, s - 18), s - 1)
    if not orcid_ok((num:gsub("%-", ""))) then
      C.report("R-TITLE-14", { quote = num, page = p.page, once = true })
    elseif pre:sub(-1):find("%s") then
      C.report("R-TITLE-14", { quote = num, page = p.page, once = true })
    end
  end
end

local function on_titlepage(p)
  if opt("masked") == "true" then return end   -- the identity was cleared on purpose
  local mode = opt("mode")
  if mode == "man" and opt("runninghead") ~= "false" and not p.runninghead then
    C.report("R-RHEAD-1", { page = p.page, once = true })
  end
  if p.runninghead then
    local low = p.runninghead:lower():gsub("^%s+", "")
    if low:find("^running%s+head%s*:") or low:find("^t[ií]tulo%s+abreviado%s*:") or low:find("^t\195\173tulo%s+abreviado%s*:") then
      C.report("R-RHEAD-4", { quote = p.runninghead, page = p.page, once = true })
    end
  end
  if mode == "stu" then
    local missing = {}
    if not p.course then missing[#missing + 1] = C.str("chk-struct-q-course") end
    if not p.instructor then missing[#missing + 1] = C.str("chk-struct-q-instructor") end
    if not p.duedate then missing[#missing + 1] = C.str("chk-struct-q-duedate") end
    if #missing > 0 then C.report("R-TITLE-6", { quote = table.concat(missing, ", "), page = p.page, once = true }) end
  end
  check_authors(p)
  check_note(p, mode)
end
C.on("titlepage", function(p) C.tp_seen = true; on_titlepage(p) end)

-- ---- abstract and keywords --------------------------------------------------------------------
C.on("abstract", function(p)
  local mode = opt("mode")
  if mode == "long" then return end   -- theses and reports have limits of their own
  if p.words and p.words > 250 then
    C.report("R-ABS-4", { quote = p.words .. " words", page = p.page, once = true })
  end
  C.abs_pars = math.max(C.abs_pars or 0, p.paragraphs or 0)
  C.abs_page = C.abs_page or p.page
end)

local function on_keywords(p)
  C.kw_seen = true
  local text = p.text or ""
  if text:gsub("%s", "") == "" then return end
  local last = trim(text:match("([^,]*)$") or "")
  local lastword = last:match("(%a+)%.$")
  if lastword and #lastword >= 3 and not set{ "etc", "inc", "vs", "al", "ltd", "corp" }[lastword:lower()] then -- lint-ok: not-ui
    C.report("R-ABS-5", { quote = last, page = p.page, once = true })
  end
  local semi = text:find(";") ~= nil
  if semi then C.report("R-ABS-5", { quote = text, page = p.page, once = true }) end
  local mode = opt("mode")
  if (mode == "man" or mode == "jou") and not semi and (p.count < 3 or p.count > 5) then
    C.report("R-ABS-5", { quote = p.count .. " keywords", page = p.page, once = true })
  end
end
C.on("keywords", on_keywords)

-- ---- headings ---------------------------------------------------------------------------------
local head = { open = {}, kids = {}, skipped = {}, intro_done = false, refs = 0, appx = false, afterrefs = false }

local function close_section(l)
  if head.open[l] and head.kids[l] == 1 and not head.skipped[l] then
    C.report("R-HEAD-P604-a", { quote = "level " .. l, page = head.page, once = false })
  end
  head.open[l], head.kids[l], head.skipped[l] = nil, nil, nil
end
local function close_from(l) for k = 5, l, -1 do close_section(k) end end

C.on("heading", function(p)
  local L = p.level
  head.page = p.page
  if not L then return end
  close_from(L)
  head.open[L], head.kids[L], head.skipped[L] = true, 0, false
  if L > 1 then
    if head.open[L - 1] then
      if not (head.appx and L >= 4) then head.kids[L - 1] = head.kids[L - 1] + 1 end
    else
      for k = L - 2, 1, -1 do if head.open[k] then head.skipped[k] = true; break end end
    end
  end
  local title = trim(p.title or "")
  if title:find("^%d+[%.%)]%s+%S") then
    C.report("R-HEAD-6", { quote = title, page = p.page, once = true })
  end
  if L == 1 and not head.intro_done and not head.appx then
    head.intro_done = true
    local word = title:gsub("%.$", ""):lower()
    if word == "introduction" or word == "introducci\195\179n" or word == "introduccion" then
      C.report("R-TEXT-3", { quote = title, page = p.page, once = true })
    end
  end
  if head.afterrefs and not head.appx and opt("mode") ~= "long" then
    C.report("R-TEXT-1", { quote = title, page = p.page, once = true })
  end
end)

C.on("references", function(p)
  close_from(1)
  head.refs = head.refs + 1
  if head.refs == 2 and opt("mode") ~= "long" then
    C.report("R-TEXT-1", { quote = "references", page = p.page, once = true })
  end
  head.afterrefs = true
end)

-- ---- appendices -------------------------------------------------------------------------------
local appx = { list = {}, order = {}, mention = {}, unknown = false }

C.on("appendix", function(p)
  close_from(1)
  head.appx = true
  local letter = trim(p.label or "")
  if letter ~= "" then appx.list[#appx.list + 1] = { letter = letter, page = p.page } end
end)

local APPX_WORDS = { "Appendices", "appendices", "Appendix", "appendix", "Ap\195\169ndices", "ap\195\169ndices", -- lint-ok: not-ui
                     "Ap\195\169ndice", "ap\195\169ndice", "Apendice", "apendice" } -- lint-ok: not-ui
local CONNECT = set{ "and", "y", "e", "or", "o", "to", "a", "through", "hasta", "&" } -- lint-ok: not-ui
local RANGEW = set{ "to", "a", "through", "hasta" } -- lint-ok: not-ui

local function scan_appendix(text, infoot)
  local found, pos, seq = {}, 0, 0
  local function note(l, prev)   -- a mention; the order of first mention ignores footnotes
    local first = prev and prev:byte() or l:byte()
    for c = first, l:byte() do
      seq = seq + 1
      found[#found + 1] = { pos, seq, string.char(c) }
    end
  end
  for _, w in ipairs(APPX_WORDS) do
    local from = 1
    while true do
      local s, e = text:find(w, from, true)
      if not s then break end
      from = e + 1
      pos = s
      local before = s > 1 and text:sub(s - 1, s - 1) or " "
      if not before:find("[%w\128-\255]") then
        local rest = text:sub(e + 1)
        if rest:find("^%s+%?%?") then appx.unknown = true end
        local letter, tail = rest:match("^%s+([A-Z])%f[%A]()")
        if letter then
          note(letter)
          local prev = letter
          rest = rest:sub(tail)
          while true do
            local l2, t2 = rest:match("^%s*[%-\226\128\147\226\128\148]+%s*([A-Z])%f[%A]()")
            local isrange = l2 ~= nil
            if not l2 then l2, t2 = rest:match("^%s*,?%s*([A-Z])%f[%A]()") end
            local c2
            if not l2 then
              c2, l2, t2 = rest:match("^%s*,?%s*(%a+)%s+([A-Z])%f[%A]()")
              if not (c2 and CONNECT[c2]) then l2 = nil end
              if l2 and RANGEW[c2] then isrange = true end   -- ``A through D'' is a range too
            end
            if not l2 then break end
            if isrange and l2 >= prev then note(l2, prev) else note(l2) end
            prev = l2
            rest = rest:sub(t2)
          end
        end
      end
    end
  end
  table.sort(found, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
  for _, f in ipairs(found) do
    local x = f[3]
    appx.mention[x] = true
    if not infoot and not appx.order[x] then appx.order[#appx.order + 1] = x; appx.order[x] = true end
  end
end

-- ---- paragraphs: headings (case), appendix mentions, page numbers after the title page ----------
local MINOR = set{ "a", "an", "the", "and", "as", "but", "for", "if", "nor", "or", "so", "yet", "at", -- lint-ok: not-ui
                   "of", "per", "to", "via" } -- lint-ok: not-ui
local ES_FUNC = set{ "De", "Del", "En", "Para", "Con", "Por" } -- lint-ok: not-ui
local ES_ART = set{ "La", "Las", "El", "Los", "Un", "Una" } -- lint-ok: not-ui

-- the words of a heading, with a flag that says whether each one starts a new sentence part
local function heading_words(text)
  text = text:gsub("[\226\128\148\226\128\147]", " \1 ")   -- em and en dash separate parts
  local out, boundary = {}, true
  for tok in text:gmatch("%S+") do
    if tok == "\1" then boundary = true
    else
      local core = tok:gsub("^[%(%[\"'\226\128\156\226\128\152]+", ""):gsub("[%)%]\"'\226\128\157\226\128\153,;:%.%?!]+$", "")
      out[#out + 1] = { word = core, raw = tok, boundary = boundary }
      boundary = tok:find("[:%?!%.]$") ~= nil
    end
  end
  return out
end

local function check_case_en(text)
  local words = heading_words(text)
  for i, w in ipairs(words) do
    local first = w.word:match("^[%a%-'\226\128\153]+$") and w.word:match("^[^%-]+") or nil
    if first and not first:find("%d") then
      local rest = first:sub(2)
      local internal = rest:find("%u") ~= nil
      if not internal and #w.word == #first then   -- not the first part of a hyphenated word
        if i > 1 and not w.boundary and first:find("^%u") and MINOR[first:lower()] and #first >= 2 then
          return first
        end
      end
      if not internal and first:find("^%l") and #first >= 4 and w.word:sub(-1) ~= "." then
        return first
      end
    end
  end
end

local function check_case_es(text)
  local words = heading_words(text)
  local capmid = 0
  for i, w in ipairs(words) do
    if i > 1 and not w.boundary and w.word:find("^%u%l") then capmid = capmid + 1 end
  end
  for i, w in ipairs(words) do
    if i > 1 and not w.boundary and ES_FUNC[w.word] then
      local nxt = words[i + 1]
      if (nxt and ES_ART[nxt.word]) or capmid >= 3 then return w.word end
    end
  end
end

C.on("paragraph", function(head_, ctx)
  local flags = ctx.flags()
  -- page numbers right after the title page (mode long)
  -- the page after a one-page title page gets the same number as the title page (mode long)
  if not C.fm_done and opt("mode") == "long" and (status.total_pages or 0) < 1 then
    C.pg_fmt = C.pg_fmt or token.get_macro("thepage")
  end
  if not C.fm_done and opt("mode") == "long" and (status.total_pages or 0) >= 1 then
    C.fm_done = true
    -- same numeral style too (the chapters restart at 1 in arabic numerals after roman front matter)
    if status.total_pages == 1 and tex.count[0] <= 1 and C.pg_fmt == token.get_macro("thepage") then
      C.report("R-LONG-2", { quote = "page " .. tex.count[0], page = 1 })
    end
  end
  -- abstract paragraphs as typeset (the stored text may have lost its paragraph breaks)
  if flags.abstract and opt("mode") ~= "long" then
    local t = ctx.text{ all = true }
    local label = token.get_macro("g_apax_str_keywords_tl")
    if not (label and t:find(label, 1, true) == 1) and t:find("%S") then C.abs_flagged = (C.abs_flagged or 0) + 1 end
  end
  -- appendix mentions
  for _, r in ipairs(ctx.runs{ skip = { "heading", "bib" } }) do scan_appendix(r.text, r.flags.footnote) end
  -- heading case
  if flags.heading then
    local parts, lang = {}, nil
    for _, r in ipairs(ctx.runs{ all = true }) do
      if r.flags.heading then
        lang = lang or r.lang
        if r.flags.mono or r.flags.math then parts[#parts + 1] = "\2" else parts[#parts + 1] = r.text end
      end
    end
    local text = table.concat(parts)
    if text:find("%a") then
      if lang == "en" then
        local bad = check_case_en(text)
        if bad then C.report("R-CAP-5", { quote = text .. " [" .. bad .. "]", once = true }) end
      elseif lang == "es" then
        local bad = check_case_es(text)
        if bad then C.report("R-CAP-5", { quote = text .. " [" .. bad .. "]", once = true }) end
      end
    end
  end
end)

-- ---- end of the document ----------------------------------------------------------------------
C.on("finish", function()
  close_from(1)
  -- the journal mode prints its own title block and keywords line: read the stored metadata
  if opt("mode") == "jou" then
    local function m(k) local v = token.get_macro(k); return (v and v ~= "") and v or nil end
    if not C.tp_seen then
      on_titlepage{ page = 1, runninghead = m("apax@shorttitle"), course = m("apax@course"),
                    instructor = m("apax@instructor"), duedate = m("apax@duedate") }
    end
    local kw = m("apax@keywords")
    if kw and not C.kw_seen then
      local n = 0
      for item in kw:gmatch("[^,]+") do if item:find("%S") then n = n + 1 end end
      on_keywords{ text = kw, count = n, page = 1 }
    end
  end
  local npar = math.max(C.abs_pars or 0, C.abs_flagged or 0)
  if npar > 1 then C.report("R-ABS-3", { quote = npar .. " paragraphs", page = C.abs_page or 1, once = true }) end
  -- appendices
  if #appx.list > 1 and opt("mode") ~= "long" and not appx.unknown then
    local missing = {}
    for _, a in ipairs(appx.list) do
      if not appx.mention[a.letter] then missing[#missing + 1] = a end
    end
    for _, a in ipairs(missing) do
      C.report("R-APPX-7", { quote = a.letter, page = a.page, once = true })
    end
    if #missing == 0 then
      local expected, same = {}, true
      for _, a in ipairs(appx.list) do expected[#expected + 1] = a.letter end
      local seen = {}
      for _, l in ipairs(appx.order) do
        for _, a in ipairs(appx.list) do if a.letter == l then seen[#seen + 1] = l end end
      end
      for i, l in ipairs(expected) do if seen[i] ~= l then same = false end end
      if #seen < #expected then same = true end   -- a letter named only in a footnote: order unknown
      if not same then
        C.report("R-APPX-2", { quote = table.concat(seen, ", "), page = appx.list[1].page, once = true })
      end
    end
  end
  -- language of the PDF
  local props = token.get_macro("g__pdfmanagement_documentproperties_prop")
  local pdflang = props and props:match("document/lang%s*\\s__prop%s*{([^}]*)}")
  if pdflang and pdflang ~= "" and opt("tagged") ~= "false" then
    if pdflang:sub(1, 2):lower() ~= (C.lang or ""):sub(1, 2):lower() then
      C.report("R-A11Y-6", { quote = pdflang .. " / " .. C.lang, page = 1 })
    end
  end
end)

return C
