-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Test plugin of tests/check (P6-12): turns every class event and every context flag into an advisory
-- finding, so the tests can read them in the report file. Rules: R-TEST-4, R-TEST-5, R-TEST-6 (test rules).
local C = ...
C.rule{ id = "R-TEST-4", area = "events", msg = "chk-events-ev", sec_en = "9.7", sec_es = "9.8", severity = "advisory" }
C.rule{ id = "R-TEST-5", area = "events", msg = "chk-events-run", sec_en = "9.9", sec_es = "9.10", severity = "advisory" }
C.rule{ id = "R-TEST-6", area = "events", msg = "chk-events-style", sec_en = "9.11", sec_es = "9.12", tier = "style" }
local function ev(s) C.report("R-TEST-4", { quote = s }) end
C.on("heading", function(p) ev("heading level=" .. p.level .. " title=" .. p.title) end)
C.on("caption", function(p) ev("caption " .. p.kind .. " " .. p.number .. " title=" .. p.title) end)
C.on("appendix", function(p) ev("appendix label=" .. p.label) end)
C.on("abstract", function(p) ev("abstract words=" .. p.words .. " paragraphs=" .. p.paragraphs) end)
C.on("keywords", function(p) ev("keywords count=" .. p.count .. " text=" .. p.text) end)
C.on("titlepage", function(p)
  ev("titlepage authors=" .. p.authors .. " affiliations=" .. p.affiliations .. " runninghead=" .. tostring(p.runninghead)
     .. " authornote=" .. tostring(p.authornote) .. " course=" .. tostring(p.course)) end)
C.on("citation", function(p) ev("citation key=" .. p.key .. " kind=" .. p.kind) end)
C.on("references", function(p) ev("references cited=" .. table.concat(p.cited, "+")) end)
C.on("finish", function() local l = C.label("tab:ev"); ev("finish label=" .. (l and (l.number .. "@" .. l.page) or "none")) end)
-- every run of a paragraph that contains PROBE: language and flags (all runs, also code and math)
C.on("paragraph", function(head, ctx)
  for _, r in ipairs(ctx.runs{ all = true }) do
    if r.text:find("PROBE", 1, true) then
      local f = {}
      for k in pairs(r.flags) do f[#f + 1] = k end
      table.sort(f)
      C.report("R-TEST-5", { quote = r.lang .. " [" .. table.concat(f, ",") .. "] " .. r.text:match("PROBE%S*") })
    end
  end
  -- the style tier: reported only when checktiers={style} is set
  if C.enabled("R-TEST-6") and ctx.text():find("STYLEWORD", 1, true) then
    C.report("R-TEST-6", { quote = "STYLEWORD" })
  end
end)
