-- ============================================================================
-- Guided test session.
--
-- The player goes through a fixed list of actions (one cigarette puff, the
-- rest of the cigarette, a joint, the vape, cocaine...) and marks the start
-- and the end of each one with a key. While a step is open, every change in
-- what the game reports (health, the item in use, Focus, stamina, drunk
-- level) goes to vise.log on lines starting with "TEST", with the time since
-- the step started. Each step ends with a one-line summary.
--
-- That tells us, for each item, how the game shows it: which item id, how
-- much health a use takes, whether it touches Focus, how long it lasts.
--
-- Keys (set in main.luau CONFIG):
--   testModeKey (panel open)  start / stop the test session
--   testMarkKey               start the step / the step is done
--   testRedoKey               step open: something got in the way, redo it
--                             step not started: I don't have this item, skip
-- ============================================================================

local M = {}

-- What the player does at each step. "es" is shown when the messages are in
-- Spanish, "en" otherwise.
M.STEPS = {
    { id = "idle", en = "Stand still ~15 s, do nothing", es = "Quedate quieto unos 15 s, sin hacer nada" },
    { id = "cig_puff", en = "Cigarette: take ONE puff only", es = "Cigarrillo: da UNA sola pitada" },
    { id = "cig_rest", en = "Same cigarette: smoke the rest to the end", es = "El mismo cigarrillo: fumalo hasta el final" },
    { id = "cig_half", en = "New cigarette: 4 puffs, then put it away", es = "Cigarrillo nuevo: 4 pitadas y guardalo o tiralo" },
    { id = "joint_puff", en = "Joint: take ONE puff only", es = "Porro: da UNA sola pitada" },
    { id = "joint_rest", en = "Same joint: smoke the rest to the end", es = "El mismo porro: fumalo hasta el final" },
    { id = "vape_puff", en = "Vape: ONE puff only", es = "Vape: UNA sola pitada" },
    { id = "vape_rest", en = "Vape: keep going until the game stops it (or 5 puffs)", es = "Vape: seguí hasta que el juego lo corte (o 5 pitadas)" },
    { id = "coke", en = "Cocaine: take ONE baggie", es = "Cocaína: tomate UNA bolsita" },
    { id = "after", en = "Wait ~1 min, walk and run a bit", es = "Esperá 1 minuto, caminá y corré un poco" },
}

-- Which sample fields are logged, and the smallest change worth a line.
local FIELDS = {
    { "health", 1 }, { "item", 0 }, { "itemId", 0 }, { "prop", 0 }, { "using", 0 }, { "vehicle", 0 },
    { "busy", 0 }, { "focus", 0.25 }, { "stamina", 0.05 }, { "staminaMax", 0.05 }, { "drunk", 0.05 },
    { "doses", 0.01 }, { "cigs", 0 }, { "stage", 0 },
}

local function fmt(v)
    if type(v) == "number" then
        if v == math.floor(v) then return string.format("%d", v) end
        return string.format("%.2f", v)
    end
    return tostring(v)
end

local function changed(a, b, eps)
    if type(a) == "number" and type(b) == "number" then
        if eps == 0 then return a ~= b end
        return math.abs(a - b) >= eps
    end
    return a ~= b
end

local function snapshot(s)
    local parts = {}
    for _, f in ipairs(FIELDS) do
        table.insert(parts, f[1] .. "=" .. fmt(s[f[1]]))
    end
    return table.concat(parts, " ")
end

-- cfg: { log = function(text), spanish = function() -> bool,
--        keys = { toggle =, mark =, redo = },
--        labels = { toggle =, mark =, redo = } }   -- key names as shown on screen
function M.new(cfg)
    return setmetatable({ cfg = cfg, active = false, step = 1, open = nil, last = nil, done = 0 },
        { __index = M })
end

function M:log(text)
    self.cfg.log("TEST " .. text)
end

function M:label(i)
    local s = M.STEPS[i]
    if not s then return "" end
    return self.cfg.spanish() and s.es or s.en
end

function M:start(sample, nowMs)
    self.active = true
    self.step = 1
    self.open = nil
    self.done = 0
    self.last = sample
    self:log(string.format("session start (%d steps) | %s", #M.STEPS, snapshot(sample)))
end

function M:stop(reason)
    if self.open then self:log("step " .. self.step .. " left open (" .. reason .. ")") end
    self:log(string.format("session end (%s): %d of %d steps done", reason, self.done, #M.STEPS))
    self.active = false
    self.open = nil
end

function M:openStep(sample, nowMs)
    local s = M.STEPS[self.step]
    self.open = { t0 = nowMs, first = sample, drops = 0, dropSum = 0, items = {}, busyMs = 0, focusMax = sample.focus,
        focusMin = sample.focus }
    self:log(string.format(">>> START step %d/%d %s: %s | %s", self.step, #M.STEPS, s.id, s.en, snapshot(sample)))
end

function M:closeStep(sample, nowMs)
    local s, o = M.STEPS[self.step], self.open
    local secs = (nowMs - o.t0) / 1000
    local items = {}
    for k in pairs(o.items) do table.insert(items, k) end
    table.sort(items)
    local function delta(name)
        local a, b = o.first[name], sample[name]
        if type(a) ~= "number" or type(b) ~= "number" then return "?" end
        return string.format("%+.2f", b - a)
    end
    self:log(string.format("<<< END step %d %s (%.1f s): health drops %d (total -%d), net health %s, items [%s], "
        .. "focus %s (min %s max %s), stamina %s (max %s), drunk %s, cigarettes counted by the mod %s, cigarettes finished %s, "
        .. "paused %.1f s | %s",
        self.step, s.id, secs, o.drops, o.dropSum, delta("health"), table.concat(items, ", "),
        delta("focus"), fmt(o.focusMin), fmt(o.focusMax), delta("stamina"), delta("staminaMax"), delta("drunk"),
        delta("doses"), delta("cigs"), o.busyMs / 1000, snapshot(sample)))
    self.open = nil
    self.done = self.done + 1
    self:advance()
end

function M:advance()
    self.step = self.step + 1
    if self.step > #M.STEPS then
        self:stop("all steps done")
        self.finished = true
    end
end

-- Called every tick by main with a sampler (only used while active) and
-- whether the debug panel is open.
function M:update(input, panelOpen, nowMs, sampler)
    local k = self.cfg.keys
    if panelOpen and input.just_pressed(k.toggle) then
        if self.active then
            self:stop("stopped by the player")
        elseif self.finished then
            self.finished = false
        else
            self:start(sampler(), nowMs)
        end
        return
    end
    if not self.active then return end
    local sample = sampler()
    local o = self.open

    -- Log every change: inside a step with its time, outside only the item.
    local prev = self.last or sample
    for _, f in ipairs(FIELDS) do
        local name, eps = f[1], f[2]
        if changed(prev[name], sample[name], eps) and (o or name == "item" or name == "itemId" or name == "prop" or name == "using") then
            local extra = ""
            if name == "health" and type(prev.health) == "number" and type(sample.health) == "number" then
                local d = sample.health - prev.health
                extra = string.format(" (%+d)", d)
                if o and d < 0 then
                    o.drops = o.drops + 1
                    o.dropSum = o.dropSum - d
                end
            end
            local where = o and string.format("step %d +%.1fs", self.step, (nowMs - o.t0) / 1000) or "between steps"
            self:log(string.format("%s %s %s -> %s%s", where, name, fmt(prev[name]), fmt(sample[name]), extra))
        end
    end
    if o then
        if sample.item ~= nil and sample.item ~= 0 then o.items["item " .. fmt(sample.item)] = true end
        if sample.itemId ~= nil and sample.itemId ~= 0 then o.items["id " .. fmt(sample.itemId)] = true end
        if sample.prop ~= nil and sample.prop ~= 0 then o.items["prop " .. fmt(sample.prop)] = true end
        if type(sample.focus) == "number" then
            o.focusMin = math.min(o.focusMin or sample.focus, sample.focus)
            o.focusMax = math.max(o.focusMax or sample.focus, sample.focus)
        end
        if sample.busy then o.busyMs = o.busyMs + math.max(0, nowMs - (self.lastMs or nowMs)) end
    end
    self.last = sample
    self.lastMs = nowMs

    if input.just_pressed(k.mark) then
        if o then self:closeStep(sample, nowMs) else self:openStep(sample, nowMs) end
    elseif input.just_pressed(k.redo) then
        if o then
            self:log(string.format("xxx REDO step %d %s: interrupted, discarded after %.1f s",
                self.step, M.STEPS[self.step].id, (nowMs - o.t0) / 1000))
            self.open = nil
        else
            self:log(string.format("--- SKIP step %d %s: skipped by the player (does not have it)", self.step, M.STEPS[self.step].id))
            self:advance()
        end
    end
end

-- What the HUD shows (the render thread cannot call natives).
function M:hud(nowMs)
    if not self.active and not self.finished then return nil end
    local es = self.cfg.spanish()
    local k = self.cfg.labels or self.cfg.keys
    if not self.active then
        return { title = es and "PRUEBA TERMINADA - pasame el vise.log" or "TEST DONE - send vise.log",
            hint = es and ("Panel END + " .. k.toggle .. " para cerrar este aviso")
                or ("END panel + " .. k.toggle .. " to hide this"),
            open = false }
    end
    local title = string.format("%s %d/%d: %s", es and "PRUEBA" or "TEST", self.step, #M.STEPS, self:label(self.step))
    local hint
    if self.open then
        local secs = math.floor((nowMs - self.open.t0) / 1000)
        hint = es and string.format("EN CURSO %d s   %s = terminé   %s = me interrumpieron, repetir", secs, k.mark, k.redo)
            or string.format("RUNNING %d s   %s = done   %s = interrupted, redo", secs, k.mark, k.redo)
    else
        hint = es and string.format("%s = empiezo   %s = no lo tengo, saltar", k.mark, k.redo)
            or string.format("%s = start   %s = I don't have it, skip", k.mark, k.redo)
    end
    return { title = title, hint = hint, open = self.open ~= nil }
end

return M
