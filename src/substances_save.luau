-- Substances Overhaul: the compact text stored inside the game's story saves.
--
-- VISE keeps at most 4096 bytes per mod in each story save, so the bodies
-- (one per character, as Core.serialize returns them) are written as plain
-- numbers in a fixed order:
--
--   SO1;jason=lungs,minSinceSmoke,heart|cocaine fields|nicotine fields|thc fields;lucia=...
--
-- Each substance: level,tolerance,dependence,minSinceBuzzDose,rush,doses,crash.
-- A field this version does not know is simply left out when reading.
-- Written in plain Lua 5.1 syntax (valid Luau) so it can be tested outside the game.

local M = {}

M.TAG = "SO1"
M.TOP = { "lungs", "minSinceSmoke", "heart" }
M.SUBS = { "cocaine", "nicotine", "thc" }
M.SUB_FIELDS = { "level", "tolerance", "dependence", "minSinceBuzzDose", "rush", "doses", "crash" }

local function num(v)
    v = tonumber(v) or 0
    if v ~= v then v = 0 end                  -- NaN
    if v >= 1e8 then return "X" end            -- "a long time ago" (1e9 in the core)
    if v == math.floor(v) and math.abs(v) < 1e7 then return string.format("%d", v) end
    local s = string.format("%.3f", v)
    s = string.gsub(s, "0+$", "")
    s = string.gsub(s, "%.$", "")
    return s
end

local function unnum(s)
    if s == "X" then return 1e9 end
    return tonumber(s) or 0
end

-- bodies = { [characterKey] = Core.serialize(...) }  ->  string
function M.encode(bodies)
    local keys = {}
    for k in pairs(bodies) do table.insert(keys, k) end
    table.sort(keys)
    local parts = { M.TAG }
    for _, key in ipairs(keys) do
        local b = bodies[key]
        local groups = {}
        local top = {}
        for _, f in ipairs(M.TOP) do table.insert(top, num(b[f])) end
        table.insert(groups, table.concat(top, ","))
        for _, sub in ipairs(M.SUBS) do
            local s = (b.subs or {})[sub] or {}
            local vals = {}
            for _, f in ipairs(M.SUB_FIELDS) do table.insert(vals, num(s[f])) end
            table.insert(groups, table.concat(vals, ","))
        end
        table.insert(parts, key .. "=" .. table.concat(groups, "|"))
    end
    return table.concat(parts, ";")
end

local function split(s, sep)
    local out, start = {}, 1
    while true do
        local i = string.find(s, sep, start, true)
        if not i then
            table.insert(out, string.sub(s, start))
            return out
        end
        table.insert(out, string.sub(s, start, i - 1))
        start = i + 1
    end
end

-- string -> bodies (nil if it is not ours)
function M.decode(text)
    if type(text) ~= "string" then return nil end
    local parts = {}
    for piece in string.gmatch(text, "[^;]+") do table.insert(parts, piece) end
    if parts[1] ~= M.TAG then return nil end
    local bodies = {}
    for i = 2, #parts do
        local key, rest = string.match(parts[i], "^([%w_]+)=(.*)$")
        if key then
            local groups = {}
            for g in string.gmatch(rest, "[^|]+") do table.insert(groups, g) end
            local b = { v = 1, subs = {} }
            local top = split(groups[1] or "", ",")
            for j, f in ipairs(M.TOP) do
                if top[j] and top[j] ~= "" then b[f] = unnum(top[j]) end
            end
            for j, sub in ipairs(M.SUBS) do
                local g = groups[j + 1]
                if g then
                    local vals = split(g, ",")
                    local s = {}
                    for k, f in ipairs(M.SUB_FIELDS) do
                        if vals[k] and vals[k] ~= "" then s[f] = unnum(vals[k]) end
                    end
                    b.subs[sub] = s
                end
            end
            bodies[key] = b
        end
    end
    return bodies
end

return M
