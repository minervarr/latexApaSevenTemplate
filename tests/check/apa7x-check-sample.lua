-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Sample check plugin of tests/check (P6-12). Rules: R-TEST-1, R-TEST-2, R-TEST-3 (test rules, not APA rules).
local C = ...
C.rule{ id = "R-TEST-1", area = "sample", msg = "chk-sample-1", sec_en = "9.1", sec_es = "9.2" }
C.rule{ id = "R-TEST-2", area = "sample", msg = "chk-sample-2", sec_en = "9.3", sec_es = "9.4", severity = "advisory" }
C.rule{ id = "R-TEST-3", area = "sample", msg = "chk-sample-3", sec_en = "9.5", sec_es = "9.6", severity = "advisory" }
C.on("paragraph", function(head, ctx)
  local t = ctx.text()
  if C.enabled("R-TEST-1") and t:find("forbiddenword", 1, true) then
    C.report("R-TEST-1", { quote = "forbiddenword" })
  end
  if t:find("advisoryword", 1, true) then C.report("R-TEST-2", { quote = "advisoryword" }) end
end)
C.on("finish", function() C.report("R-TEST-3", { quote = "", page = 1 }) end)
