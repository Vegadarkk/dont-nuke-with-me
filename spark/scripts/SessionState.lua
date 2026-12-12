-- SessionState: simple key/value store for this run (tools owned, doors forced, items picked up).
-- Lives on the persistent Game Session. A full inventory replaces the tool flags in step 4.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): set, get, getNum, has, add, reset, all, loadAll, dump, loadDump
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local data = {}

function set(k, v) data[k] = v end
function get(k) return data[k] end
function getNum(k) return data[k] or 0 end
function has(k) return data[k] ~= nil and data[k] ~= false end
function add(k, n)
  data[k] = (data[k] or 0) + n
  return data[k]
end
function reset() data = {} end
-- the save slot keeps the whole run state (simple values only)
function all()
  local out = {}
  for k, v in pairs(data) do local t = type(v); if t == "string" or t == "number" or t == "boolean" then out[k] = v end end
  return out
end
function loadAll(t) for k, v in pairs(t or {}) do data[k] = v end end
-- one line per value: key, type (s/n/b), value; newlines and tabs in text are escaped
function dump()
  local lines = {}
  for k, v in pairs(data) do
    local t = type(v)
    if t == "string" then table.insert(lines, k .. "\t" .. "s" .. "\t" .. (string.gsub(string.gsub(v, "\\", "\\\\"), "\n", "\\n")))
    elseif t == "number" then table.insert(lines, k .. "\tn\t" .. tostring(v))
    elseif t == "boolean" then table.insert(lines, k .. "\tb\t" .. (if v then "1" else "0")) end
  end
  return table.concat(lines, "\n")
end
function loadDump(s)
  for line in string.gmatch(s or "", "[^\n]+") do
    local k, t, v = string.match(line, "^([^\t]+)\t(%a)\t(.*)$")
    if k then
      if t == "n" then data[k] = tonumber(v)
      elseif t == "b" then data[k] = v == "1"
      else data[k] = (string.gsub(string.gsub(v, "\\n", "\n"), "\\\\", "\\")) end
    end
  end
end
