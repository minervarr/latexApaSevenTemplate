-- SPDX-License-Identifier: AGPL-3.0-or-later
-- P4-04: check docs/api.json against the loaded class, for the mode in \apaxapimode.
-- Prints APAX-API-MISSING lines to the log for every drift, and APAX-API-CHECKED: N at the end.
require("lualibs")
local path = os.getenv("APAX_API_JSON") or "docs/api.json"
local f = assert(io.open(path, "r"), "cannot open " .. path)
local api = utilities.json.tolua(f:read("a"))
f:close()
local mode = token.get_macro("apaxapimode")
local n, bad = 0, 0

local function inmode(item)
  for _, m in ipairs(item.modes or {}) do if m == mode then return true end end
  return false
end
local function report(what)
  bad = bad + 1
  texio.write_nl("log", "APAX-API-MISSING: " .. what .. " (mode " .. mode .. ")")
end
local function def(cs) return token.is_defined(cs) end

for _, m in ipairs(api.macros or {}) do
  local cs = m.name:sub(2)
  n = n + 1
  if inmode(m) then
    if not def(cs) then report("macro " .. m.name) end
  elseif m.exclusive and def(cs) then
    report("macro " .. m.name .. " must not exist outside its modes")
  end
end
for _, e in ipairs(api.environments or {}) do
  n = n + 1
  if inmode(e) then
    if not (def(e.name) and def("end" .. e.name)) then report("environment " .. e.name) end
  elseif e.exclusive and def(e.name) then
    report("environment " .. e.name .. " must not exist outside its modes")
  end
end
for _, c in ipairs(api.columntypes or {}) do
  n = n + 1
  if inmode(c) and not def("NC@rewrite@" .. c.name) then report("column type " .. c.name) end
end
-- options: each key must be accepted by \apaxsetup, with every listed value (mode and lang are
-- fixed by \documentclass and not changed here); the default is set last.
for _, o in ipairs(api.options or {}) do
  n = n + 1
  if inmode(o) and o.key ~= "mode" and o.key ~= "lang" then
    local vals = {}
    if type(o.values) == "table" then
      for _, v in ipairs(o.values) do vals[#vals + 1] = v end
    else
      vals[1] = o.example
    end
    for _, v in ipairs(vals) do tex.sprint("\\apaxsetup{" .. o.key .. "=" .. v .. "}") end
  end
end
-- \authornote keys
for _, k in ipairs(api.authornote_keys or {}) do
  n = n + 1
  if inmode(k) then tex.sprint("\\apaxapiakey{" .. k.key .. "}") end
end
tex.sprint("\\apaxapifinish{" .. n .. "}{" .. bad .. "}")
