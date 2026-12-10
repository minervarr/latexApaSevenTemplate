-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check-floats.lua -- checks of tables, figures and cross-references of the conformance checker
-- (task P6-14). A plugin of apa7x-check.lua (plugin API 2); it reports, it never changes the text.
-- A false alarm is worse than a miss: every pattern is narrow, and each check lists its silent cases.
-- Rules implemented (messages: apa7x-lang-check-floats-{en,es}.def):
--   R-TABLE-7, R-FIG-21 (7.10, 7.24)  float numbers are not in the order of the first mention in the text
--   R-TABLE-16 (7.5)                  a table or figure is never called out by its number
--   R-TABLE-P601-c (7.5)              location words instead of the number ("the table above", "on page 3",
--                                     "place Table 1 here"); provisional ID of P6-01, merged with R-FIG-P602-a
--   R-CAP-7 (6.19)                    "table 2", "figure 3", "appendix B", "chapter 4" in lowercase
--   R-LANG-2 (7.5)                    a Spanish paper that types "Table 2" or "Figure 3" (English words)
--   R-TABLE-19 (7.19)                 "Table 1A": no sub-tables with letters
--   R-TABLE-3 (7.17)                  table body with \hline or vertical rules, or without top/bottom rule
--   R-TABLE-13 (7.14)                 specific-note letters out of order, marks without note, notes without mark,
--                                     a note mark or footnote in the table title
--   R-TABLE-18 (7.16)                 confidence intervals in a table with no confidence level
--   R-TABLE-14, R-FIG-8 (7.7, 12.18)  copyright attribution without "From"/"Adapted from", or mixed wording
--   R-FIG-12 (7.28)                   error bars or confidence intervals in a figure note that do not say what they are
--                                     (provisional ID of P6-02)
-- The first group reads the text of paragraphs (what the reader sees). The second group reads the raw
-- argument of the float environments: this plugin wraps \apax@float@typeset (it calls the original at once
-- with the same arguments, so the output does not change), because the core has no event for it.
-- Silent in: code, math, \apaxcheckignore, references, headings, quotations (also text between quotation
-- marks), the title page, the abstract, lists of tables and figures, and a mention of a table of another
-- work ("Table 2 in Smith (2020)"). Not built (needs the image, the source or a class change): the order
-- of callouts against the position of the float (R-FIG-6), landscape table width (R-TABLE-10), the
-- abbreviations of a table (R-TABLE-17), title case of float titles, probability marks (R-TABLE-P601-b),
-- alt text quality, the size of \figurefont.
local C = ...

local R = function(id, sec_en, sec_es, msg, sev, tier)
  C.rule{ id = id, area = "floats", msg = msg, sec_en = sec_en, sec_es = sec_es, severity = sev, tier = tier }
end
R("R-TABLE-7", "7.10", "7.10", "chk-floats-order-table")
R("R-FIG-21", "7.24", "7.24", "chk-floats-order-figure")
R("R-TABLE-16", "7.5", "7.5", "chk-floats-nocallout")
R("R-TABLE-P601-c", "7.5", "7.5", "chk-floats-place")
R("R-CAP-7", "6.19", "6.19", "chk-floats-lower")
R("R-LANG-2", "7.5", "7.5", "chk-floats-foreign")
R("R-TABLE-19", "7.19", "7.19", "chk-floats-subtable")
R("R-TABLE-3", "7.17", "7.17", "chk-floats-rules")
R("R-TABLE-13", "7.14", "7.14", "chk-floats-notes")
R("R-TABLE-18", "7.16", "7.16", "chk-floats-cilevel")
R("R-TABLE-14", "7.7, 12.18", "7.7, 12.18", "chk-floats-attrib")
R("R-FIG-8", "7.7, 12.18", "7.7, 12.18", "chk-floats-attrib")
R("R-FIG-12", "7.28", "7.28", "chk-floats-errorbars")

-- ---- helpers --------------------------------------------------------------------------------
local function set(list) local s = {} for _, w in ipairs(list) do s[w] = true end return s end
local function snip(text, s, e, before, after)
  local a, b = math.max(1, s - (before or 0)), math.min(#text, e + (after or 0))
  while a > 1 and a < #text and text:byte(a) >= 0x80 and text:byte(a) < 0xC0 do a = a + 1 end
  while b < #text and text:byte(b + 1) and text:byte(b + 1) >= 0x80 and text:byte(b + 1) < 0xC0 do b = b + 1 end
  return text:sub(a, b)
end
local function ctxflags(run)
  local l = {}
  for f in pairs(run.flags) do l[#l + 1] = f end
  table.sort(l)
  return table.concat(l, ",")
end
local SKIP = { "bib", "quote", "heading", "front", "abstract", "epigraph" }   -- never read for text checks

-- same length as the input: text between quotation marks becomes filler bytes
local function mask_quotes(t)
  local function fill(m) return ("\1"):rep(#m) end
  t = t:gsub("\194\160", "  ")
  t = t:gsub("“[^”]*”", fill)
  t = t:gsub("«[^»]*»", fill)
  t = t:gsub('"[^"]*"', fill)
  return t
end

-- is byte position pos inside an italic range of the run? (titles of works)
local function in_ital(run, pos)
  for _, r in ipairs(run.ital or {}) do
    if pos >= r[1] and pos <= r[2] then return true end
  end
  return false
end

-- ---- the words and the numbers that follow them -----------------------------------------------
local WORD = {
  en = { Table = { "table", false }, Tables = { "table", true }, Figure = { "figure", false }, -- lint-ok: not-ui
         Figures = { "figure", true } },
  es = { Tabla = { "table", false }, Tablas = { "table", true }, Figura = { "figure", false }, -- lint-ok: not-ui
         Figuras = { "figure", true },
         -- English words count as callouts in Spanish text: R-LANG-2 reports them, R-TABLE-16 stays quiet
         Table = { "table", false }, Tables = { "table", true }, Figure = { "figure", false }, -- lint-ok: not-ui
         Figures = { "figure", true } },
}
local LOWWORD = {   -- lowercase forms that the book capitalizes (6.19)
  en = set{ "table", "tables", "figure", "figures", "appendix", "appendixes", "appendices", "chapter", "chapters" },
  es = set{ "tabla", "tablas", "figura", "figuras", "apéndice", "apéndices", "capítulo", "capítulos" }, -- lint-ok: not-ui
}
local CALLOUT_NEXT = set{ "and", "or", "to", "through", "shows", "show", "presents", "present", "displays", "lists", "reports",
                         "summarizes", "illustrates", "depicts", "is", "are", "was", "were", "has", "have", "gives", "contains",
                         "y", "o", "e", "muestra", "muestran", "presenta", "presentan", "es", "son", "contiene", "resume", "ilustra" } -- lint-ok: not-ui
local FOREIGN = { es = { Table = true, Tables = true, Figure = true, Figures = true, Appendix = true } }  -- lint-ok: not-ui
local CONNECT_EN = set{ "and", "or", "to", "through", "&" }
local CONNECT_ES = set{ "y", "e", "o", "a" }

-- numbers after a word at position p (just after the word): list of integers, end position
local function numbers(text, p, plural, lang)
  local list, pos = {}, p
  local s, e, d = text:find("^%s+(%d+)", pos)
  if not s then return nil end
  local nxt = text:sub(e + 1, e + 1)
  if nxt == "." and text:sub(e + 2, e + 2):match("%d") then return nil end   -- 2.1
  list[1] = tonumber(d)
  pos = e + 1
  if plural then
    while true do
      local ok = false
      local s2, e2 = text:find("^%s*,%s*", pos)
      if s2 then
        local s3, e3, d3 = text:find("^(%d+)", e2 + 1)
        if s3 and not text:sub(e3 + 1, e3 + 1):match("[%.%d]%d") then
          list[#list + 1] = tonumber(d3); pos = e3 + 1; ok = true
        else
          s2 = nil
        end
      end
      if not ok then
        local conn = (lang == "es") and CONNECT_ES or CONNECT_EN
        local s4, e4, w, d4 = text:find("^%s+(%a+)%s+(%d+)", pos)
        if s4 and conn[w] then
          list[#list + 1] = tonumber(d4); pos = e4 + 1; ok = true
          if w == "to" or w == "through" or w == "a" then   -- a range: all numbers in between count
            local a, b = list[#list - 1], list[#list]
            if a and b and b > a and b - a < 60 then
              list[#list] = nil
              for k = a + 1, b do list[#list + 1] = k end
            end
          end
        else
          local s5, e5, d5 = text:find("^%s*[\226\128\147\226\128\148%-]%s*(%d+)", pos)   -- 1-3, 1–3
          if s5 then
            local a, b = list[#list], tonumber(d5)
            if b > a and b - a < 60 then for k = a + 1, b do list[#list + 1] = k end end
            pos = e5 + 1; ok = true
          end
        end
      end
      if not ok then break end
    end
  end
  return list, pos
end

-- mentions in a text: { kind, nums, pos }, skipping other works' tables ("Table 2 in Smith (2020)")
local function mentions(text, lang, run)
  local out = {}
  local words = WORD[lang]
  if not words then return out end
  for s, w, e in text:gmatch("()(%a+)()") do
    local info = words[w]
    if info and (s == 1 or not text:sub(s - 1, s - 1):match("[%a%d\128-\255%-]")) then
      local nums, pos = numbers(text, e, info[2], lang)
      if nums and not (run and in_ital(run, s)) then
        local after = text:sub(pos, pos + 18)
        local before = text:sub(math.max(1, s - 14), s - 1)
        local lw2 = after:lower():match("^%s*,?%s*[a-z]+%s+([a-z\195\128-\255]+)") or ""
        local lw3 = after:lower():match("^%s*,?%s*[a-z]+%s+the%s+([a-z\195\128-\255]+)") or ""
        local PART = { chapter = 1, study = 1, experiment = 1, appendix = 1, section = 1, part = 1, phase = 1,
                       ["cap\195\173tulo"] = 1, estudio = 1, experimento = 1, ["ap\195\169ndice"] = 1,
                       ["secci\195\179n"] = 1, parte = 1, fase = 1, capitulo = 1, apendice = 1 }
        local inpart = PART[lw2] or PART[lw3]
        local foreign = (not inpart) and (after:find("^%s*[,]?%s*of%s+%u") or after:find("^%s*[,]?%s*in%s+%u")
                        or after:find("^%s*[,]?%s*from%s+%u") or after:find("^%s*[,]?%s*de%s+%u")
                        or after:find("^%s*[,]?%s*en%s+%u") or before:find("%u[%l]+['’]s%s+$")
                        or before:find("%u[%l]+['’]%s+$"))
        if not foreign then out[#out + 1] = { kind = info[1], nums = nums, pos = s } end
      end
    end
  end
  return out
end

-- ---- the floats of the document, in order, and the mentions ------------------------------------
local floats = { table = {}, figure = {} }    -- kind -> list of { number = int }
local isfloat = { table = {}, figure = {} }   -- kind -> set of numbers
local order = { table = {}, figure = {} }     -- kind -> numbers in order of first mention in the running text
local seenorder = { table = {}, figure = {} }
local called = { table = {}, figure = {} }    -- kind -> set of numbers mentioned anywhere (not own caption)
local lists_skipped = 0
local unresolved = false   -- a "??" in the text: references are not resolved yet (first pass)

local function note_mention(m, infloat, noorder)
  for _, n in ipairs(m.nums) do
    called[m.kind][n] = true
    if not infloat and not noorder and not seenorder[m.kind][n] then
      seenorder[m.kind][n] = true
      order[m.kind][#order[m.kind] + 1] = n
    end
  end
end

-- location words (7.5): list of the matched texts
local function location_words(t, lang)
  local l = t:lower()
  local found = {}
  if lang == "en" then
    for _, pat in ipairs{
      "%f[%a](the)%s+(table)%s+(above)%f[%A]", "%f[%a](the)%s+(table)%s+(below)%f[%A]",
      "%f[%a](this)%s+(table)%s+(above)%f[%A]", "%f[%a](this)%s+(table)%s+(below)%f[%A]",
      "%f[%a](the)%s+(figure)%s+(above)%f[%A]", "%f[%a](the)%s+(figure)%s+(below)%f[%A]",
      "%f[%a](this)%s+(figure)%s+(above)%f[%A]", "%f[%a](this)%s+(figure)%s+(below)%f[%A]",
      "%f[%a](table)%s+(on)%s+page%s+%d", "%f[%a](figure)%s+(on)%s+page%s+%d",
      "%f[%a](table)%s+%d+%s+(on)%s+page%s+%d", "%f[%a](figure)%s+%d+%s+(on)%s+page%s+%d",
      "%f[%a](place)%s+table%s+%d+%s+here", "%f[%a](put)%s+table%s+%d+%s+here", "%f[%a](insert)%s+table%s+%d+%s+here",
      "%f[%a](place)%s+figure%s+%d+%s+here", "%f[%a](put)%s+figure%s+%d+%s+here", "%f[%a](insert)%s+figure%s+%d+%s+here",
    } do
      local from = 1
      while true do
        local s, e = l:find(pat, from)
        if not s then break end
        -- above and below are place words only at the end of the phrase ("the figure above average" is silent)
        local keep = true
        if l:sub(s, e):find("above$") or l:sub(s, e):find("below$") then
          local nxt = l:sub(e + 1)
          keep = nxt:find("^%s*$") or nxt:find("^%s*[%.,;:%)%?!]") or nxt:find("^%s+and%f[%A]") or nxt:find("^%s+or%f[%A]")
                 or nxt:find("^%s+for%f[%A]") or nxt:find("^%s+shows?%f[%A]") or nxt:find("^%s+is%f[%A]")
                 or nxt:find("^%s+are%f[%A]") or nxt:find("^%s+was%f[%A]") or nxt:find("^%s+were%f[%A]")
                 or nxt:find("^%s+but%f[%A]") or nxt:find("^%s+which%f[%A]")
        end
        if l:sub(s, e):find("%d$") and l:find("^%s+of%f[%A]", e + 1) then keep = false end   -- "page 5 of the manual"
        if keep then found[#found + 1] = t:sub(s, e) end
        from = e + 1
      end
    end
  else
    for _, pat in ipairs{
      "%f[%a](la)%s+tabla%s+de%s+arriba%f[%A]", "%f[%a](la)%s+tabla%s+de%s+abajo%f[%A]",
      "%f[%a](esta)%s+tabla%s+de%s+arriba%f[%A]", "%f[%a](la)%s+figura%s+de%s+arriba%f[%A]",
      "%f[%a](la)%s+figura%s+de%s+abajo%f[%A]", "%f[%a](esta)%s+figura%s+de%s+arriba%f[%A]",
      "%f[%a](tabla)%s+%d+%s+de%s+la%s+p[\195]?[\161]?gina%s+%d", "%f[%a](figura)%s+%d+%s+de%s+la%s+p[\195]?[\161]?gina%s+%d",
      "%f[%a](tabla)%s+de%s+la%s+p[\195]?[\161]?gina%s+%d", "%f[%a](figura)%s+de%s+la%s+p[\195]?[\161]?gina%s+%d",
      "%f[%a](tabla)%s+%d+%s+en%s+la%s+p[\195]?[\161]?gina%s+%d", "%f[%a](figura)%s+%d+%s+en%s+la%s+p[\195]?[\161]?gina%s+%d",
      "%f[%a](tabla)%s+en%s+la%s+p[\195]?[\161]?gina%s+%d", "%f[%a](figura)%s+en%s+la%s+p[\195]?[\161]?gina%s+%d",
      "%f[%a](poner)%s+la%s+tabla%s+%d+%s+aqu", "%f[%a](colocar)%s+la%s+tabla%s+%d+%s+aqu",
      "%f[%a](insertar)%s+la%s+tabla%s+%d+%s+aqu", "%f[%a](poner)%s+la%s+figura%s+%d+%s+aqu",
      "%f[%a](colocar)%s+la%s+figura%s+%d+%s+aqu", "%f[%a](insertar)%s+la%s+figura%s+%d+%s+aqu",
    } do
      local from = 1
      while true do
        local s, e = l:find(pat, from)
        if not s then break end
        -- "the table below the line": above/below used as a preposition, not as a place word
        local prep = l:find("^%s+the%f[%A]", e + 1) or l:find("^%s+an?%f[%A]", e + 1) or l:find("^%s+th[ei][sm]e?%f[%A]", e + 1)
                     or l:find("^%s+that%f[%A]", e + 1) or l:find("^%s+%d", e + 1) or l:find("^%s+my%f[%A]", e + 1)
                     or l:find("^%s+our%f[%A]", e + 1) or l:find("^%s+its%f[%A]", e + 1)
        if not (prep and (l:sub(s, e):find("above$") or l:sub(s, e):find("below$"))) then
          found[#found + 1] = t:sub(s, e)
        end
        from = e + 1
      end
    end
  end
  return found
end

-- is the paragraph an entry of a list of tables or figures ("Table 1 Title ..... 12")?
local function is_list_entry(text)
  return text:find("^%s*%a+%s+%d+%s.-%s%d+%s*$") ~= nil and not text:find("%.%s*$")
end

C.on("paragraph", function(head, ctx)
  local fl = ctx.flags()
  if fl.float and fl.cell then
    -- cell text: a callout inside a table cell is a mention, never the first one for the order
    for _, r in ipairs(ctx.runs{ skip = SKIP }) do
      local t = mask_quotes(r.text)
      for _, m in ipairs(mentions(t, r.lang, r)) do note_mention(m, true) end
    end
    return
  end
  local runs = ctx.runs{ skip = SKIP }
  local text = ctx.text{ skip = SKIP }
  if text:find("??", 1, true) then unresolved = true end
  if #runs == 0 then return end
  if not fl.float and is_list_entry(text) then lists_skipped = lists_skipped + 1; return end
  for _, r in ipairs(runs) do
    local t = mask_quotes(r.text)
    local infloat = r.flags.float or false
    local ms = mentions(t, r.lang, r)
    for _, m in ipairs(ms) do
      -- the label of the float caption itself starts a float paragraph: not a callout
      if not (infloat and m.pos == 1) then
        note_mention(m, infloat, r.flags.footnote or false)
      end
    end
    -- the checks of the running text
    if not infloat then
      local lw = location_words(t, r.lang)
      for _, q in ipairs(lw) do C.report("R-TABLE-P601-c", { quote = q, context = ctxflags(r) }) end
    end
    if not infloat then
      -- Table 1A
      local pre = r.lang == "es" and "Tablas?" or "Tables?"
      for s, e in t:gmatch("()%f[%a]" .. pre .. "%s+%d+%u%f[%A]()") do
        C.report("R-TABLE-19", { quote = snip(t, s, e - 1, 0, 0), context = ctxflags(r) })
      end
      -- lowercase noun before a numeral (appendix: also before a capital letter)
      local low = LOWWORD[r.lang]
      if low then
        for s, w, e in t:gmatch("()([%a\128-\255]+)()") do
          if low[w] and (s == 1 or not t:sub(s - 1, s - 1):match("[%a%d\128-\255%-/]")) and not in_ital(r, s) then
            local isapp = w:find("^appendi") or w:find("^ap\195\169ndice")   -- lint-ok: not-ui
            local d = t:match("^%s+(%d+)", e)
            local nx = t:sub(e + 1, e + 8)
            local good = false
            if d and not nx:match("^%s+%d+[%.,]%d") then good = true end
            if isapp then
              local L = t:match("^%s+(%u)%f[%A]", e)
              if L and L ~= "I" then good = true end
            end
            -- a callout stands before the end of the phrase or a verb ("table 3 meters long", "figure 8 shape" are silent)
            if good then
              local after = t:sub(e):gsub("^%s+%d+", ""):gsub("^%s+%u%f[%A]", "")
              local okctx = after:find("^%s*$") or after:find("^%s*[%.,;:%)%?!]") or after:find("^%s+%a+")
              if after:find("^%s+%a+") then
                local nw = after:match("^%s+(%a+)")
                okctx = CALLOUT_NEXT[nw] or false
              end
              good = okctx and true or false
            end
            if good then
              local num = t:match("^%s+%d+", e) or t:match("^%s+%u", e) or ""
              C.report("R-CAP-7", { quote = w .. num, context = ctxflags(r) })
            end
          end
        end
      end
      -- English words in a Spanish paper
      if FOREIGN[r.lang] then
        for s, w, e in t:gmatch("()(%a+)()") do
          if FOREIGN[r.lang][w] and (s == 1 or not t:sub(s - 1, s - 1):match("[%a%d\128-\255%-]")) and not in_ital(r, s) then
            local d = t:match("^%s+(%d+)", e)
            local L = (w == "Appendix") and t:match("^%s+(%u)%f[%A]", e) -- lint-ok: not-ui
            if d or (L and L ~= "I") then
              C.report("R-LANG-2", { quote = w .. (t:match("^%s+%d+", e) or t:match("^%s+%u", e) or ""), context = ctxflags(r) })
            end
          end
        end
      end
    end
  end
end)

-- ---- captions: the floats of the document ---------------------------------------------------------
local pend   -- findings of the raw float that waits for its caption event
local function flush_pending(kind, number)
  if not pend then return end
  local word = C.str(kind == "figure" and "chk-floats-w-figure" or "chk-floats-w-table")
  local label = word .. " " .. (number or "?")
  for _, f in ipairs(pend) do
    C.report(f.id, { quote = label .. (f.extra and (": " .. f.extra) or ""), page = f.page })
  end
  pend = nil
end

C.on("caption", function(p)
  local kind = p.kind
  if kind ~= "table" and kind ~= "figure" then return end
  local n = tostring(p.number or ""):match("^(%d+)$")
  if n then
    n = tonumber(n)
    floats[kind][#floats[kind] + 1] = { number = n, page = p.page }
    isfloat[kind][n] = true
  end
  flush_pending(kind, tostring(p.number or "?"))
end)

-- ---- raw floats --------------------------------------------------------------------------------------
-- balanced group at position i (text:sub(i,i) == "{"): content, index after the closing brace
local function group(s, i)
  if s:sub(i, i) ~= "{" then return nil end
  local depth, j = 0, i
  while j <= #s do
    local ch = s:sub(j, j)
    if ch == "\\" then j = j + 1
    elseif ch == "{" then depth = depth + 1
    elseif ch == "}" then
      depth = depth - 1
      if depth == 0 then return s:sub(i + 1, j - 1), j + 1 end
    end
    j = j + 1
  end
  return nil
end

local function clean(s)
  return (s:gsub("\\%%", "%%"):gsub("\\&", "&"):gsub("~", " "):gsub("\\[%a]+%s*", " "):gsub("[{}]", " "):gsub("%s+", " "))
end

-- all arguments of \cmd (with optional star and optional [x]); returns list of { opt =, star =, text = }
local function command_args(s, cmd)
  local out = {}
  local from = 1
  while true do
    local a, b = s:find("\\" .. cmd .. "%f[%A]", from)
    if not a then break end
    local pos = b + 1
    local star = false
    local sp = s:match("^%s*", pos); pos = pos + #sp
    if s:sub(pos, pos) == "*" then star = true; pos = pos + 1; pos = pos + #s:match("^%s*", pos) end
    local opt
    if s:sub(pos, pos) == "[" then
      local c = s:find("]", pos, true)
      if c then opt = s:sub(pos + 1, c - 1); pos = c + 1; pos = pos + #s:match("^%s*", pos) end
    end
    local txt, nextpos = group(s, pos)
    if txt then out[#out + 1] = { opt = opt, star = star, text = txt, pos = a }; from = nextpos else from = b + 1 end
  end
  return out
end

-- remove the content of the first group argument of \apaxcheckignore (examples, mentions)
local function strip_ignore(s)
  local out, pos = {}, 1
  while true do
    local a, b = s:find("\\apaxcheckignore%f[%A]", pos)
    if not a then out[#out + 1] = s:sub(pos); break end
    out[#out + 1] = s:sub(pos, a - 1)
    local p = b + 1
    p = p + #s:match("^%s*", p)
    local _, nextp = group(s, p)
    pos = nextp or (b + 1)
  end
  return table.concat(out)
end

-- vertical rule in a column specification (nested groups such as p{3cm} and @{} removed)
local function colspec_has_bar(spec)
  local depth, out = 0, {}
  for ch in spec:gmatch(".") do
    if ch == "{" then depth = depth + 1
    elseif ch == "}" then depth = math.max(0, depth - 1)
    elseif depth == 0 then out[#out + 1] = ch end
  end
  return table.concat(out):find("|", 1, true) ~= nil
end

local function table_checks(raw, title, out)
  local body = raw
  local has_tab = body:find("\\begin%s*{tabular") or body:find("\\begin%s*{longtable") or body:find("__apax_lt_table")
  -- R-TABLE-3: rules
  if has_tab then
    local bad
    if body:find("\\vline%f[%A]") then bad = "\\vline" end
    for _, env in ipairs{ "tabular", "tabular%*", "tabularx", "longtable" } do
      for a, b in body:gmatch("()\\begin%s*{" .. env .. "}()") do
        local pos = b
        for _ = 1, 3 do
          pos = pos + #body:match("^%s*", pos)
          if body:sub(pos, pos) == "[" then local c = body:find("]", pos, true); pos = (c or pos) + 1 end
          pos = pos + #body:match("^%s*", pos)
          local g, np = group(body, pos)
          if not g then break end
          if colspec_has_bar(g) and not g:find("\\") then bad = "|"; break end
          pos = np
        end
      end
    end
    do   -- apalongtable: the column specification is the first argument of the inner macro
      local _, e = body:find("__apax_lt_table:nnn%s*")
      if e then
        local g = group(body, e + 1)
        if g and colspec_has_bar(g) then bad = "|" end
      end
    end
    for _, a in ipairs(command_args(body, "multicolumn")) do
      -- second group of \multicolumn is the column specification
      local _, p1 = group(body, body:find("{", a.pos, true))
      if p1 then
        p1 = p1 + #body:match("^%s*", p1)
        local spec = group(body, p1)
        if spec and colspec_has_bar(spec) then bad = "|" end
      end
    end
    if bad then
      out[#out + 1] = { id = "R-TABLE-3", extra = bad }
    elseif not body:find("\\specialrule") then
      local hl = body:find("\\hline%f[%A]") or body:find("\\Hline%f[%A]")   -- a plain \hline is a horizontal rule
      local top = hl or body:find("\\toprule%f[%A]")
      local bottom = hl or body:find("\\bottomrule%f[%A]")
      if not top or not bottom then
        out[#out + 1] = { id = "R-TABLE-3", extra = top and "\\bottomrule" or "\\toprule" }
      end
    end
    if (body:find("\\cellcolor") or body:find("\\rowcolor") or body:find("\\columncolor")) then
      local low = body:lower()
      if not (low:find("shad") or low:find("sombre")) then
        out[#out + 1] = { id = "R-TABLE-3", extra = "color" }
      end
    end
  end
  -- R-TABLE-13: letters of the specific notes
  local marks, seen, letters = {}, {}, true
  for _, a in ipairs(command_args(body, "tablenotemark")) do
    local lab = a.text:gsub("%s", "")
    if lab:match("^%l$") then
      if not seen[lab] then seen[lab] = true; marks[#marks + 1] = lab end
    else
      letters = false
    end
  end
  local specific = {}
  for _, a in ipairs(command_args(body, "tablenote")) do
    if a.opt then
      local lab = a.opt:gsub("%s", "")
      if lab:match("^%l$") then specific[lab] = true else letters = false end
    end
  end
  if letters and #marks > 0 then
    local inorder = true
    for i, m in ipairs(marks) do if m ~= string.char(96 + i) then inorder = false end end
    if not inorder then out[#out + 1] = { id = "R-TABLE-13", extra = table.concat(marks, ",") } end
    for _, m in ipairs(marks) do
      if not specific[m] then out[#out + 1] = { id = "R-TABLE-13", extra = m .. " (no note)" } end
    end
    for m in pairs(specific) do
      if not seen[m] then out[#out + 1] = { id = "R-TABLE-13", extra = m .. " (no mark)" } end
    end
  end
  if title and (title:find("\\tablenotemark") or title:find("\\footnote")) then
    out[#out + 1] = { id = "R-TABLE-13", extra = "title" }
  end
  -- R-TABLE-18: confidence intervals without a level
  local all = clean(title or "") .. " " .. clean(body)
  local low = all:lower()
  local ci = all:find("%f[%a]CI%f[%A]") or all:find("%f[%a]IC%f[%A]") or low:find("confidence interval")
             or low:find("intervalo de confianza") or low:find("intervalos de confianza")
  if ci then
    local level = all:find("%d%s*%%") or low:find("%d%s*percent") or low:find("%d%s*por ciento")
                  or low:find("confidence level") or low:find("nivel de confianza")
    if not level then out[#out + 1] = { id = "R-TABLE-18" } end
  end
end

-- general notes of a float: \tablenote{...} or \figurenote{...} without option or star
local function general_notes(raw, cmd)
  local t = {}
  for _, a in ipairs(command_args(raw, cmd)) do
    if not a.opt and not a.star then t[#t + 1] = a.text end
  end
  return t
end

local function attribution_checks(notes, id, out)
  if #notes == 0 then return end
  local txt = clean(table.concat(notes, " "))
  local low = txt:lower()
  local copy = low:find("copyright") or low:find("public domain") or low:find("creative commons")
               or low:find("cc by") or low:find("reprinted with permission") or low:find("adapted with permission")
               or low:find("derechos de autor") or low:find("dominio p\195\186blico")
               or low:find("reimpreso con permiso") or low:find("adaptado con permiso")
  if not copy then return end
  local adapted_from = low:find("adapted from") or low:find("adaptado de")
  local plain = txt:gsub("[Aa]dapted from", ""):gsub("[Aa]daptado de", "")
  local from = plain:find("%f[%a]From%f[%A]") or plain:find("%f[%a]De%f[%A]")
               or low:find("data from") or low:find("data are from") or low:find("datos de")
               or low:find("proceden de") or low:find("tomados de") or low:find("tomado de")
  local bad
  if not (from or adapted_from) then bad = "source"
  elseif adapted_from and (low:find("reprinted with permission") or low:find("reimpreso con permiso")) then
    bad = "mixed"
  elseif (not adapted_from) and (plain:find("%f[%a]From%f[%A]") or plain:find("%f[%a]De%f[%A]"))
         and (low:find("adapted with permission") or low:find("adaptado con permiso")) then
    bad = "mixed"
  end
  if bad then out[#out + 1] = { id = id, extra = bad } end
end

local function figure_checks(raw, out)
  local notes = general_notes(raw, "figurenote")
  attribution_checks(notes, "R-FIG-8", out)
  if #notes == 0 then return end
  local txt = clean(table.concat(notes, " "))
  local low = txt:lower()
  local bars = low:find("error bar") or low:find("barras de error")
  if bars then
    local says = low:find("standard") or low:find("est\195\161ndar") or low:find("estandar") or low:find("confidence")
                 or low:find("confianza") or low:find("range") or low:find("rango") or low:find("limit")
                 or low:find("l\195\173mite") or low:find("interval") or low:find("percentile") or low:find("quartile")
                 or low:find("desviaci") or low:find("t\195\173pic") or low:find("tipic") or txt:find("%f[%u]DT%f[%U]") or txt:find("%f[%u]ET%f[%U]") or low:find("percentil") or low:find("cuartil") or low:find("min") or low:find("m\195\173n")
                 or txt:find("%f[%u]SEM?%f[%U]") or txt:find("%f[%u]SD%f[%U]") or txt:find("%f[%u]CI%f[%U]")
                 or txt:find("%f[%u]IC%f[%U]") or txt:find("%f[%u]DE%f[%U]") or txt:find("%f[%u]EEM?%f[%U]")
                 or txt:find("%f[%u]IQR%f[%U]")
    if not says then out[#out + 1] = { id = "R-FIG-12", extra = "error bars" } end
  end
  local ci = low:find("confidence interval") or low:find("intervalo de confianza") or low:find("intervalos de confianza")
  if ci and not (txt:find("%d%s*%%") or low:find("%d%s*percent") or low:find("%d%s*por ciento")) then
    out[#out + 1] = { id = "R-FIG-12", extra = "confidence interval" }
  end
end

-- called from the wrapper of \apax@float@typeset (see the end of this file)
function C.rawfloat(kind, title, label, body)
  if C.mode == "off" or C.suspended > 0 then return end
  if pend then flush_pending(kind, "?") end
  if body:find("\\apaxchecksuspend") then return end
  body = strip_ignore(body)
  title = strip_ignore(title)
  local out = {}
  if kind == "table" then
    table_checks(body, title, out)
    attribution_checks(general_notes(body, "tablenote"), "R-TABLE-14", out)
  elseif kind == "figure" then
    figure_checks(body, out)
  end
  for _, f in ipairs(out) do f.page = nil end
  pend = (#out > 0) and out or nil
end

-- ---- the document is complete ------------------------------------------------------------------------
C.on("finish", function()
  if pend then flush_pending("table", "?") end
  for _, kind in ipairs{ "table", "figure" } do
    local word = C.str(kind == "figure" and "chk-floats-w-figure" or "chk-floats-w-table")
    local rule = kind == "figure" and "R-FIG-21" or "R-TABLE-7"
    if unresolved then break end
    -- numbers of the floats that were mentioned, in the order of the first mention
    local nums = {}
    for _, n in ipairs(order[kind]) do if isfloat[kind][n] then nums[#nums + 1] = n end end
    if #floats[kind] >= 2 and #nums >= 2 then
      local maxn = nums[1]
      for i = 2, #nums do
        if nums[i] < maxn then
          C.report(rule, { quote = word .. " " .. maxn .. " / " .. word .. " " .. nums[i] })
          break
        end
        maxn = nums[i]
      end
    end
    for _, f in ipairs(floats[kind]) do
      if not called[kind][f.number] then
        C.report("R-TABLE-16", { quote = word .. " " .. f.number, page = f.page })
      end
    end
  end
end)

-- ---- the wrapper of \apax@float@typeset ------------------------------------------------------------------
-- The original keeps its name with the suffix @orig and is called with the same four arguments.
tex.sprint([[\expandafter\let\csname apax@float@typeset@orig\expandafter\endcsname\csname apax@float@typeset\endcsname ]]
  .. [[\protected\long\expandafter\def\csname apax@float@typeset\endcsname#1#2#3#4{]]
  .. [[\directlua{apax_check.rawfloat([==[\detokenize{#1}]==],[==[\detokenize{#2}]==],[==[\detokenize{#3}]==],[==[\detokenize{#4}]==])}]]
  .. [[\csname apax@float@typeset@orig\endcsname{#1}{#2}{#3}{#4}}]])

return C
