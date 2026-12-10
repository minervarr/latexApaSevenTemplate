-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Test plugin of tests/check (P6-12.1). Rule: R-TEST-4 (test rule, not an APA rule).
-- Reports every probe string that ctx.text() contains exactly as typed, and the letters U+FB00-FB06 if any.
local C = ...
C.rule{ id = "R-TEST-4", area = "sample", msg = "chk-runs-1", sec_en = "9.1", sec_es = "9.2", severity = "advisory" }
local PROBES = { "pp. 4-7", "2020-12-07", "effect", "office", "Wolff-Ofsted", "shelf-life", "ffi" }
C.on("paragraph", function(head, ctx)
  local t = ctx.text()
  for _, p in ipairs(PROBES) do
    if t:find(p, 1, true) then C.report("R-TEST-4", { quote = "has " .. p }) end
  end
  if t:find("[\u{FB00}-\u{FB06}]") then C.report("R-TEST-4", { quote = "has ligature char" }) end
end)
