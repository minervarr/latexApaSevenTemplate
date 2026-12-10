-- SPDX-License-Identifier: AGPL-3.0-or-later
-- apa7x-check-bib.lua -- bibliography checks of the conformance checker (task P6-16): the
-- correspondence between the citations and the reference list. A plugin of apa7x-check.lua
-- (plugin API 2); it reports, it never changes the list (R-REF-8: biblatex-apa decides the format).
-- The data checks of the .bib file itself (fields, entry types, names, case, legal entries) are in
-- scripts/apax-bib-lint.py, which needs no compile.
-- Rules implemented (messages: apa7x-lang-check-bib-{en,es}.def):
--   R-CITE-3 (8.4)        a reference-list entry that no citation uses (it came in by \nocite); optional
--                         (tier style, advisory): \nocite is also used on purpose to list works
--   R-CITE-P616-a (8.4)   a citation whose key is in no .bib file (biblatex warns too; this names the
--                         rule); provisional ID, P6-18 assigns the final one
--   R-CITE-1 (8.1)        \printreferences prints nothing because nothing is cited, though a .bib file
--                         with entries is loaded (advisory)
-- Silent: \nocite{*}; entries with the keyword meta (included studies of a meta-analysis, 9.52); text
-- typed by hand (personal communications, mentions of websites) because only cite commands count;
-- the first run (no .bbl yet): a key is reported only when it is in no .bib file at all.
local C = ...

C.rule{ id = "R-CITE-3", area = "bib", msg = "chk-bib-uncited", sec_en = "8.4", sec_es = "8.4", tier = "style" }
C.rule{ id = "R-CITE-P616-a", area = "bib", msg = "chk-bib-missing", sec_en = "8.4", sec_es = "8.4" }
C.rule{ id = "R-CITE-1", area = "bib", msg = "chk-bib-empty", sec_en = "8.1", sec_es = "8.1", severity = "advisory" }

-- an etoolbox list (\listgadd) is a macro "a|b|c|"
local function list(name)
  local v = token.get_macro(name)
  local out = {}
  if v then
    for item in v:gmatch("[^|]+") do out[#out + 1] = (item:gsub("^%s+", ""):gsub("%s+$", "")) end
  end
  return out
end

-- keys of the entries in the .bib files that biblatex was asked to read, and their number;
-- false when a file cannot be read (then nothing is concluded from the files)
local function bibkeys()
  local keys, n = {}, 0
  for _, name in ipairs(list("blx@bibfiles")) do
    local path = kpse.find_file(name, "bib") or kpse.find_file(name) or name
    local fh = io.open(path, "r")
    if not fh then return false, 0 end
    local text = "\n" .. fh:read("a")
    fh:close()
    for typ, key in text:gmatch("@(%a+)%s*[{(]%s*([^,%s}]+)%s*,") do
      local t = typ:lower()
      if t ~= "comment" and t ~= "string" and t ~= "preamble" then keys[key] = true; n = n + 1 end
    end
  end
  return keys, n
end

-- keywords of an entry in the .bbl of the previous run ("" when unknown)
local function keywords(key)
  local fh = io.open(C.jobfile("bbl"), "r")
  if not fh then return "" end
  local text = fh:read("a")
  fh:close()
  local from = text:find("\\entry{" .. (key:gsub("%p", "%%%0")) .. "}{")
  if not from then return "" end
  local to = text:find("\\endentry", from, true) or #text
  return text:sub(from, to):match("\\keyw{([^}]*)}") or ""
end

local refpage

C.on("references", function(p) refpage = refpage or p.page end)

C.on("finish", function()
  local nocites, direct, all = list("blx@nocites"), {}, false
  local cites = list("blx@directcites")
  for _, k in ipairs(cites) do direct[k] = true end
  -- a cited key that is in no .bib file (AtEveryCitekey never runs for it; biblatex keeps the list)
  if C.enabled("R-CITE-P616-a") then
    local known = bibkeys()
    if known then
      for _, k in ipairs(cites) do
        if k ~= "*" and not known[k] then C.report("R-CITE-P616-a", { quote = k, once = true }) end
      end
    end
  end
  for _, k in ipairs(nocites) do if k == "*" then all = true end end
  local known = bibkeys()
  if C.enabled("R-CITE-3") and not all and known then
    for _, k in ipairs(nocites) do
      if not direct[k] and known[k] and not keywords(k):find("meta", 1, true) then
        C.report("R-CITE-3", { quote = k, page = refpage or tex.count[0], once = true })
      end
    end
  end
  if C.enabled("R-CITE-1") and refpage and not all and #nocites == 0 and next(direct) == nil then
    local keys, n = bibkeys()
    if keys and n > 0 then
      C.report("R-CITE-1", { quote = "", page = refpage, once = true })
    end
  end
end)

return C
