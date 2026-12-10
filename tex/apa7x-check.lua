-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check.lua -- conformance checker core (tasks P6-12; plugins P6-13 to P6-17).
-- Rules implemented here: R-NUM-4 (demo check: no space between a numeral and the percent sign).
-- The framework itself implements no other rule; the checks of P6-13 to P6-17 plug in.
--
-- The checker reads the paper while it is compiled and REPORTS; it never changes the author's text
-- or the typeset result. It is loaded only when check=warn|strict (apa7x-check.sty), so check=off
-- costs nothing: no Lua file is read and no callback is registered.
--
-- The plugin API (version 2) is documented in docs/spec/architecture.tex, section 7.2. Short form:
--   local C = ...                                  -- first line of docs/spec/.../apa7x-check-<area>.lua
--   C.rule{ id, msg, sec_en, sec_es, area, severity = "warn"|"advisory", tier = "core"|<name> }
--   C.on("paragraph", function(head, ctx) ... end) -- paragraphs and table cells; ctx.runs(), ctx.text()
--   C.on("heading"|"caption"|"appendix"|"abstract"|"keywords"|"titlepage"|"citation"|"references", fn(payload))
--   C.on("finish", fn)                             -- after the last page
--   C.report(id, { quote = ..., page = ..., context = ..., once = bool })
-- ---------------------------------------------------------------------------------------------

local C = apax_check or {}
apax_check = C

C.api = 2
C.mode = "off"          -- off | warn | strict (the current value)
C.maxmode = nil         -- the strictest mode that was active when a finding was recorded
C.active = false        -- the callbacks are registered
C.rules, C.order = {}, {}
C.findings, C.seen = {}, {}
C.disabled = {}
C.tiers = { core = true }
C.suspended = 0
C.handlers = {}
C.plugins = {}
C.lang = "en"
C.maxlog = 20           -- findings of one rule printed in the log (the report file lists all)
C.cited = { list = {}, count = {} }
C.batches = {}

local function logline(s) texio.write_nl("log", s) end
local RANK = { off = 0, warn = 1, strict = 2 }

-- ---- context flags ------------------------------------------------------------------------
-- A flag is a bit of the attribute apax_ctx, set (group-locally) by the class or the loader around
-- some material, or derived from the nodes (mono, math, footnote, cell).
C.attr = luatexbase.new_attribute("apax_ctx")
C.FLAG = { float = 1, heading = 2, quote = 4, front = 8, abstract = 16, cell = 32, footnote = 64,
           bib = 128, mono = 256, math = 512, measure = 1024, ignore = 2048,
           epigraph = 4096 }
local F = C.FLAG
local flagnames = {}
for k, v in pairs(F) do flagnames[#flagnames + 1] = { k, v } end
table.sort(flagnames, function(a, b) return a[2] < b[2] end)
local maskcache = {}
local function maskset(mask)
  local s = maskcache[mask]
  if not s then
    s = {}
    for _, kv in ipairs(flagnames) do if mask & kv[2] ~= 0 then s[kv[1]] = true end end
    maskcache[mask] = s
  end
  return s
end

-- called from TeX (\apax@ctx@flag): adds a flag to the current group
function C.flag(name)
  local bit = F[name]
  if not bit then return end
  local v = tex.attribute[C.attr]
  if v < 0 then v = 0 end
  tex.attribute[C.attr] = v | bit
end

-- ---- strings ---------------------------------------------------------------------------
function C.str(key)
  return token.get_macro("g_apax_str_" .. key .. "_tl") or ("??" .. key .. "??")
end

local function fill(s, a, b)
  return (s:gsub("@1@", function() return tostring(a) end):gsub("@2@", function() return tostring(b) end))
end

-- ---- registry --------------------------------------------------------------------------
function C.rule(t)
  assert(type(t) == "table" and t.id and t.msg and t.sec_en and t.sec_es,
         "apax_check.rule needs id, msg, sec_en, sec_es")
  assert(not C.rules[t.id], "apax_check: rule registered twice: " .. t.id)
  t.severity = t.severity or "warn"
  assert(t.severity == "warn" or t.severity == "advisory", "apax_check: bad severity for " .. t.id)
  t.tier = t.tier or "core"
  if t.tier ~= "core" then t.severity = "advisory" end  -- optional tiers are never escalated by strict
  C.rules[t.id] = t
  C.order[#C.order + 1] = t.id
end

function C.enabled(id)
  local r = C.rules[id]
  return r ~= nil and not C.disabled[id] and C.mode ~= "off" and C.suspended == 0
         and (r.tier == "core" or C.tiers[r.tier] == true)
end

local function split_list(list, fn)
  for item in tostring(list):gmatch("[^,%s]+") do fn(item) end
end
function C.disable(list) split_list(list, function(id) C.disabled[id] = true end) end
function C.enable_tiers(list) split_list(list, function(t) C.tiers[t] = true end) end

function C.suspend() C.suspended = C.suspended + 1 end
function C.resume() if C.suspended > 0 then C.suspended = C.suspended - 1 end end

function C.report(id, info)
  local r = C.rules[id]
  assert(r, "apax_check.report: unknown rule " .. tostring(id))
  if not C.enabled(id) then return end
  info = info or {}
  local quote = (info.quote or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if info.once then
    local key = id .. "|" .. quote
    if C.seen[key] then return end
    C.seen[key] = true
  end
  local f = { rule = r, page = info.page or tex.count[0], quote = quote, context = info.context or "",
              strict = (C.mode == "strict") }
  if RANK[C.mode] > (RANK[C.maxmode or "off"]) then C.maxmode = C.mode end
  C.findings[#C.findings + 1] = f
  -- findings of a paragraph get their exact page when the paragraph is shipped out
  if C.cur and not info.page then C.cur[#C.cur + 1] = f end
end

-- ---- events ----------------------------------------------------------------------------
function C.on(event, fn)
  C.handlers[event] = C.handlers[event] or {}
  table.insert(C.handlers[event], fn)
  if event == "paragraph" then C.ensure_callback() end
end

local failed = {}
function C.emit(event, ...)
  local hs = C.handlers[event]
  if not hs or C.suspended > 0 or C.mode == "off" then return end
  for i = 1, #hs do
    local ok, err = pcall(hs[i], ...)
    if not ok and not failed[hs[i]] then   -- a broken check must never stop the compile
      failed[hs[i]] = true
      logline("apa7x check: internal error in a '" .. event .. "' handler: " .. tostring(err))
    end
  end
end

-- ---- paragraphs and cells: runs of text with language and context ---------------------------
local T = { glyph = node.id("glyph"), glue = node.id("glue"), math = node.id("math"),
            hlist = node.id("hlist"), disc = node.id("disc") }

-- monospace fonts (\texttt, \verb, verbatim): same advance for i and m, or a typewriter font name
local monocache = {}
local function ismono(fid)
  local m = monocache[fid]
  if m == nil then
    m = false
    local f = font.getfont(fid)
    if f then
      local name = ((f.fullname or "") .. " " .. (f.name or "")):lower()
      if name:find("cursor") or name:find("mono") or name:find("courier") or name:find("typewriter") then
        m = true
      elseif f.characters and f.characters[0x69] and f.characters[0x6D] then
        local wi, wm = f.characters[0x69].width, f.characters[0x6D].width
        m = (wi ~= nil and wi == wm and wi > 0)
      end
    end
    monocache[fid] = m
  end
  return m
end

-- italic fonts (a title in italics); used for run.ital, the byte ranges of italic text of a run
local italcache = {}
local function isital(fid)
  local m = italcache[fid]
  if m == nil then
    m = false
    local f = font.getfont(fid)
    if f then
      local name = ((f.fullname or "") .. " " .. (f.name or "")):lower()
      if name:find("italic") or name:find("oblique") or (f.italicangle and f.italicangle ~= 0) then m = true end
    end
    italcache[fid] = m
  end
  return m
end

-- ligature characters read as the letters that were typed (P6-12.1)
local LIG = { [0xFB00] = "ff", [0xFB01] = "fi", [0xFB02] = "fl", [0xFB03] = "ffi", [0xFB04] = "ffl",
              [0xFB05] = "st", [0xFB06] = "st" }

-- The paragraph is read before line breaking, so a discretionary is still whole: its replace list holds
-- the unbroken form (the explicit hyphen, the ff ligature). Its pre list is the hyphen of a break, which is
-- not in the text. A discretionary already broken has put pre and post in the line as plain glyphs, and
-- its lists are empty, so the text reads as typed in both cases.
local function build_runs(head, group, cell)
  local runs, buf, key, run, inmath = {}, nil, nil, nil, false
  local base = 0
  local len = 0
  if group == "insert" then base = base | F.footnote end
  if cell then base = base | F.cell end
  local function flush() if run then run.text = table.concat(buf) end end
  local function put(piece, ital)
    buf[#buf + 1] = piece
    if ital then
      local last = run.ital[#run.ital]
      if last and last[2] == len then last[2] = len + #piece else run.ital[#run.ital + 1] = { len + 1, len + #piece } end
    end
    len = len + #piece
  end
  local function glyph(n)
    local m = base
    local a = node.has_attribute(n, C.attr)
    if a and a > 0 then m = m | a end
    if inmath then m = m | F.math end
    if ismono(n.font) then m = m | F.mono end
    local lang = (C.langmap or {})[n.lang] or C.lang
    local k = lang .. ":" .. m
    if k ~= key then
      flush()
      run = { lang = lang, mask = m, flags = maskset(m), ital = {} }
      buf = {}
      len = 0
      runs[#runs + 1] = run
      key = k
    end
    put(LIG[n.char] or utf8.char(n.char), isital(n.font))
  end
  local function walk(list)
    for n in node.traverse(list) do
      local id = n.id
      if id == T.glyph then
        glyph(n)
      elseif id == T.disc then
        if n.replace then
          for g in node.traverse(n.replace) do
            if g.id == T.glyph then glyph(g) end
          end
        end
      elseif id == T.glue then
        local st = n.subtype
        if run and not inmath and (st == 0 or st == 13 or st == 14) then put(" ", false) end
      elseif id == T.math then
        inmath = (n.subtype == 0)
      elseif id == T.hlist and n.list then
        walk(n.list)
      end
    end
  end
  walk(head)
  flush()
  return runs
end

local function make_ctx(head, group, cell)
  local ctx = { page = tex.count[0], group = group, cell = cell or false }
  local runs
  local function all() runs = runs or build_runs(head, group, cell); return runs end
  -- ctx.runs{ all = bool, lang = "en", skip = {"float", ...} }: the runs of text of the paragraph.
  -- By default code (mono) and math runs are left out; each run is { text, lang, flags = set }.
  function ctx.runs(opts)
    opts = opts or {}
    local skip = { }
    if not opts.all then skip.mono = true; skip.math = true; skip.measure = true; skip.ignore = true end
    for _, f in ipairs(opts.skip or {}) do skip[f] = true end
    local out = {}
    for _, r in ipairs(all()) do
      local ok = (not opts.lang or r.lang == opts.lang)
      if ok then for f in pairs(r.flags) do if skip[f] then ok = false; break end end end
      if ok then out[#out + 1] = r end
    end
    return out
  end
  function ctx.text(opts)
    local t = {}
    for _, r in ipairs(ctx.runs(opts)) do t[#t + 1] = r.text end
    return table.concat(t)
  end
  -- union of the flags of the whole paragraph
  function ctx.flags()
    local u = {}
    for _, r in ipairs(all()) do for f in pairs(r.flags) do u[f] = true end end
    return u
  end
  return ctx
end

local function dispatch(head, group, cell)
  C.pend = nil
  if C.suspended > 0 or C.mode == "off" or not C.handlers.paragraph then return end
  C.cur = {}
  C.emit("paragraph", head, make_ctx(head, group, cell))
  local pending = C.cur
  C.cur = nil
  if #pending == 0 then return end
  if cell then   -- a cell has no lines: the marker goes to its start
    C.batches[#C.batches + 1] = pending
    local w = node.new("whatsit", "late_lua")
    w.data = "apax_check.setpage(" .. #C.batches .. ")"
    node.insert_after(head, head, w)
  else
    C.pend = pending   -- post_linebreak_filter puts the markers on the lines that hold the matches
  end
end

C.exact = 0
function C.setpage(i)
  for _, f in ipairs(C.batches[i] or {}) do f.page = tex.count[0]; C.exact = C.exact + 1 end
  C.batches[i] = nil
end

-- text of one line (same rules as the runs: glyphs, interword glue as a space)
local function line_text(list)
  local t = {}
  local function walk(l)
    for n in node.traverse(l) do
      if n.id == T.glyph then t[#t + 1] = utf8.char(n.char)
      elseif n.id == T.glue and (n.subtype == 0 or n.subtype == 13 or n.subtype == 14) then t[#t + 1] = " "
      elseif n.id == T.hlist and n.list then walk(n.list) end
    end
  end
  walk(list)
  return table.concat(t)
end

-- After line breaking: a late whatsit at the start of the line that holds the end of each match
-- tells the exact page at shipout (a paragraph may span pages). It prints nothing.
local function mark_lines(head)
  local pending = C.pend
  C.pend = nil
  if not pending then return end
  local lines, flat, lineof = {}, {}, {}
  for n in node.traverse_id(node.id("hlist"), head) do
    local k = #lines + 1
    lines[k] = n
    local txt = line_text(n.list):gsub("%s+", " ")
    if #flat > 0 and flat[#flat] ~= " " then flat[#flat + 1] = " "; lineof[#flat] = k - 1 end
    for ch in txt:gmatch(utf8.charpattern) do
      if not (ch == " " and flat[#flat] == " ") then flat[#flat + 1] = ch; lineof[#flat] = k end
    end
  end
  if #lines == 0 then return end
  local text, from, bylines = table.concat(flat), {}, {}
  -- byte offset -> line: build from character index
  local starts, pos = {}, 1
  for i, ch in ipairs(flat) do starts[i] = pos; pos = pos + #ch end
  local function line_at(byte)
    local lo, hi = 1, #starts
    while lo < hi do
      local mid = (lo + hi + 1) // 2
      if starts[mid] <= byte then lo = mid else hi = mid - 1 end
    end
    return lineof[lo] or 1
  end
  for _, f in ipairs(pending) do
    local q = f.quote
    local k = 1
    if q ~= "" then
      local s, e = text:find(q, from[q] or 1, true)
      if s then from[q] = e + 1; k = line_at(e) end
    end
    bylines[k] = bylines[k] or {}
    table.insert(bylines[k], f)
  end
  for k, list in pairs(bylines) do
    C.batches[#C.batches + 1] = list
    local w = node.new("whatsit", "late_lua")
    w.data = "apax_check.setpage(" .. #C.batches .. ")"
    local l = lines[k]
    l.list = node.insert_before(l.list, l.list, w)
  end
end

function C.ensure_callback()
  if C.active then return end
  C.active = true
  luatexbase.add_to_callback("pre_linebreak_filter", function(head, group)
    dispatch(head, group, false)
    return head
  end, "apax.check")
  luatexbase.add_to_callback("post_linebreak_filter", function(head)
    if C.pend then mark_lines(head) end
    return head
  end, "apax.check")
  -- table cells (l, c, r columns) are boxes, not paragraphs
  luatexbase.add_to_callback("hpack_filter", function(head, group)
    if group == "align_set" then dispatch(head, group, true) end
    return true
  end, "apax.check")
end

-- ---- events sent by the class (through \apax@check@emit{name}{a}{b}{c}) ----------------------
local function count_par(s)
  if not s or s:gsub("%s", "") == "" then return 0 end
  local n = 1
  for _ in s:gmatch("\\par[^%a]") do n = n + 1 end
  return n
end

function C.tex_event(name, a, b, c)
  local page = tex.count[0]
  local p
  if name == "heading" then p = { level = tonumber(a), title = b, page = page }
  elseif name == "caption" then p = { kind = a, number = b, title = c, page = page }
  elseif name == "appendix" then p = { label = a, page = page }
  elseif name == "abstract" then
    local raw = token.get_macro("apax@abstracttext") or ""
    p = { words = tonumber(a), paragraphs = count_par(raw), text = raw, page = page }
  elseif name == "keywords" then
    local n = 0
    for item in a:gmatch("[^,]+") do if item:find("%S") then n = n + 1 end end
    p = { text = a, count = n, page = page }
  elseif name == "titlepage" then
    local function m(k) local v = token.get_macro(k); return (v and v ~= "") and v or nil end
    p = { title = m("@title"), runninghead = m("apax@shorttitle"), authors = tonumber(a),
          affiliations = tonumber(b), authornote = m("apax@authornote") ~= nil, course = m("apax@course"),
          instructor = m("apax@instructor"), duedate = m("apax@duedate"), documenttype = m("apax@documenttype"),
          page = page }
  elseif name == "citation" then
    local k = a
    C.cited.count[k] = (C.cited.count[k] or 0) + 1
    if C.cited.count[k] == 1 then C.cited.list[#C.cited.list + 1] = k end
    local cmd = b:gsub("%*$", "")
    local kind = "parenthetical"
    if cmd:find("^textcite") then kind = "narrative"
    elseif cmd:find("^citeauthor") then kind = "author"
    elseif cmd:find("^citeyear") then kind = "year" end
    p = { key = k, kind = kind, command = cmd, page = page }
  elseif name == "references" then p = { cited = C.cited.list, count = C.cited.count, page = page }
  else p = { a = a, b = b, c = c, page = page } end
  C.emit(name, p)
end

-- ---- helpers for whole-document checks ------------------------------------------------------
local function outpath(name)
  local dir = status.output_directory or os.getenv("TEXMF_OUTPUT_DIRECTORY")
  if dir and dir ~= "" then return dir .. "/" .. name end
  return name
end
-- path of <jobname>.<ext> in the output directory (aux, bbl, bcf, ...)
function C.jobfile(ext) return outpath(tex.jobname .. "." .. ext) end

-- a label of the previous run (read by LaTeX from <jobname>.aux at \begin{document}):
-- C.label("tab:x") -> { number = "1", page = 3 } or nil when unknown (first run, or no such label)
function C.label(key)
  local v = token.get_macro("r@" .. key)
  if not v then return nil end
  local num, pg = v:match("^{(.-)}{(.-)}")
  if not num then return nil end
  return { number = num, page = tonumber(pg) or pg }
end

-- ---- loading plugins -------------------------------------------------------------------
-- "text" -> apa7x-check-text.lua; "dir/sub/x" -> dir/sub/apa7x-check-x.lua (own plugin directory)
local function plugin_name(area)
  local dir, base = area:match("^(.*/)([^/]+)$")
  return (dir or "") .. "apa7x-check-" .. (base or area) .. ".lua"
end

function C.load(area)
  if C.plugins[area] ~= nil then return C.plugins[area] end
  local path = kpse.find_file(plugin_name(area), "tex")
  if not path then C.plugins[area] = false; return false end
  local chunk, err = loadfile(path)
  if not chunk then
    logline("apa7x check: cannot load " .. path .. ": " .. tostring(err))
    C.plugins[area] = false; return false
  end
  local ok, err2 = pcall(chunk, C)
  if not ok then
    logline("apa7x check: error while loading " .. path .. ": " .. tostring(err2))
    C.plugins[area] = false; return false
  end
  C.plugins[area] = true
  return true
end

-- called from TeX: sets \g__apax_check_found_tl to 1 when the plugin exists
function C.tex_load(area)
  if C.load(area) then token.set_macro("g__apax_check_found_tl", "1", "global") end
end

-- ---- configuration (called from apa7x-check.sty) ----------------------------------------
local function build_langmap()
  local map = {}
  local names = { english = "en", american = "en", USenglish = "en", british = "en",
                  canadian = "en", australian = "en", spanish = "es" }
  for name, code in pairs(names) do
    local t = token.create("l@" .. name)
    if t.cmdname ~= "undefined_cs" then
      local n = t.index or t.mode
      if type(n) == "number" and map[n] == nil then map[n] = code end
    end
  end
  return map
end

function C.configure(mode, lang, disabled, tiers)
  C.mode, C.lang = mode, lang
  C.langmap = C.langmap or build_langmap()
  C.disable(disabled)
  C.enable_tiers(tiers)
end

-- ---- end of the document: log summary, report file, strict error --------------------------
function C.finish()
  if C.finished or (C.mode == "off" and #C.findings == 0) then return end
  C.finished = true
  if token.create("apax@testmode").cmdname ~= "undefined_cs" then logline("APATEST:check-exact=" .. C.exact) end
  C.emit("finish")
  local list = C.findings
  for i, f in ipairs(list) do f.seq = i end
  table.sort(list, function(a, b)   -- by page, then in order of appearance (stable)
    if a.page ~= b.page then return a.page < b.page end
    return a.seq < b.seq
  end)
  local nwarn, nadv, nblock, shown = 0, 0, 0, {}
  for _, f in ipairs(list) do
    if f.rule.severity == "advisory" then nadv = nadv + 1
    else nwarn = nwarn + 1; if f.strict then nblock = nblock + 1 end end
  end
  local reportname = tex.jobname .. ".apax-report"
  local fh = io.open(outpath(reportname), "w")
  if fh then
    fh:write("# apa7x conformance report; check=", C.maxmode or C.mode, "; lang=", C.lang, "\n")
    fh:write("# severity\trule\tpage\tmanual-EN\tmanual-ES\tmessage\tquote\tcontext\n")
  end
  for _, f in ipairs(list) do
    local r = f.rule
    local msg = C.str(r.msg)
    if fh then
      fh:write(r.severity, "\t", r.id, "\t", f.page, "\t", r.sec_en, "\t", r.sec_es, "\t", msg, "\t",
               f.quote, "\t", f.context, "\n")
    end
    shown[r.id] = (shown[r.id] or 0) + 1
    if shown[r.id] <= C.maxlog then
      local head = r.severity == "advisory" and "Package apa7x Info: " or "Package apa7x Warning: "
      logline(head .. "[" .. r.id .. "] " .. msg .. " (" .. C.str("chk-page") .. " " .. f.page .. "; "
        .. C.str("chk-sec-en") .. r.sec_en .. "; " .. C.str("chk-sec-es") .. r.sec_es .. ")"
        .. (f.quote ~= "" and (": \"" .. f.quote .. "\"") or ""))
    elseif shown[r.id] == C.maxlog + 1 then
      logline("Package apa7x Info: [" .. r.id .. "] " .. fill(C.str("chk-more"), reportname))
    end
  end
  if fh then
    fh:write("# ", #list, " findings (", nwarn, " warn, ", nadv, " advisory)\n")
    fh:close()
  end
  logline("Package apa7x Info: " .. fill(C.str("chk-summary"), #list, reportname))
  if nblock > 0 then
    tex.sprint("\\csname apax@check@strict\\endcsname{" .. nblock .. "}")
  end
end

-- ================================================================================================
-- Demo check, R-NUM-4: "50 %" (a space between a numeral and the percent sign). The manual writes
-- the symbol directly after the numeral in both languages (EN 6.32, 6.44; ES 6.33, 6.44).
-- Only a real space counts (an interword glue, also a tie "50~%"); a thin space "50\,%" is a kern
-- and stays silent (a false alarm is worse than a miss). Code (verbatim, \texttt) and math are
-- never read, because ctx.runs() leaves them out.
-- ================================================================================================
C.rule{ id = "R-NUM-4", area = "core", msg = "chk-core-numpct", sec_en = "6.32, 6.44", sec_es = "6.33, 6.44" }

C.on("paragraph", function(head, ctx)
  if not C.enabled("R-NUM-4") then return end
  for _, run in ipairs(ctx.runs()) do
    local text, from, prev_end = run.text, 1, 0
    while true do
      local s, e = text:find("%d%s+%%", from)
      if not s then break end
      local i, spaces = s, 0   -- quote: the numeral and the two words before it
      while i > prev_end + 1 and s - i < 40 do
        if text:sub(i - 1, i - 1) == " " then spaces = spaces + 1; if spaces == 3 then break end end
        i = i - 1
      end
      local ctxflags = {}
      for f in pairs(run.flags) do ctxflags[#ctxflags + 1] = f end
      table.sort(ctxflags)
      C.report("R-NUM-4", { quote = text:sub(i, e), context = table.concat(ctxflags, ",") })
      from = e + 1
      prev_end = e
    end
  end
end)

return C
