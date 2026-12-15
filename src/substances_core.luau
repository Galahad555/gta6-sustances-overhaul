-- Substances Overhaul: the simulation core.
--
-- Pure logic: no natives, no game calls. The game layer (substances_overhaul.luau)
-- calls Core.update every tick, Core.use when the player takes something, and
-- reads Core.modifiers to know what to do to the player.
-- Written in plain Lua 5.1 syntax (valid Luau) so it can be tested outside the game.

local Core = {}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function newSubstanceState()
    return {
        level = 0,
        tolerance = 0,
        dependence = 0,
        buzzes = {},              -- { { left = seconds, strength = n } }
        minSinceBuzzDose = 1e9,   -- minutes since the last product that gives a buzz
        doses = 0,                -- lifetime count
    }
end

-- data = the table returned by substances_data.luau
function Core.new(data)
    local self = {
        data = data,
        subs = {},
        lungs = 0,
        minSinceSmoke = 1e9,
        clockMin = 0,
    }
    for id in pairs(data.substances) do
        self.subs[id] = newSubstanceState()
    end
    return self
end

-- Snapshot for vise.storage (plain numbers only).
function Core.serialize(self)
    local out = { v = 1, lungs = self.lungs, minSinceSmoke = self.minSinceSmoke, subs = {} }
    for id, s in pairs(self.subs) do
        out.subs[id] = {
            level = s.level,
            tolerance = s.tolerance,
            dependence = s.dependence,
            minSinceBuzzDose = s.minSinceBuzzDose,
            doses = s.doses,
        }
    end
    return out
end

function Core.load(self, saved)
    if type(saved) ~= "table" then return end
    self.lungs = tonumber(saved.lungs) or 0
    self.minSinceSmoke = tonumber(saved.minSinceSmoke) or 1e9
    if type(saved.subs) == "table" then
        for id, sv in pairs(saved.subs) do
            local s = self.subs[id]
            if s and type(sv) == "table" then
                s.level = tonumber(sv.level) or 0
                s.tolerance = tonumber(sv.tolerance) or 0
                s.dependence = tonumber(sv.dependence) or 0
                s.minSinceBuzzDose = tonumber(sv.minSinceBuzzDose) or 1e9
                s.doses = tonumber(sv.doses) or 0
            end
        end
    end
end

-- How well a dose works with this tolerance (1 = full, 0.3 = 30%).
function Core.effectiveness(self, subId)
    local def = self.data.substances[subId]
    local s = self.subs[subId]
    return 1 - def.toleranceMaxReduction * clamp(s.tolerance, 0, 100) / 100
end

-- Debug: put a substance straight into a given state.
-- opts = { level, tolerance, dependence, lungs, buzzSec }
function Core.debugSet(self, subId, opts)
    local s = self.subs[subId]
    if not s then return end
    if opts.level then s.level = opts.level end
    if opts.tolerance then s.tolerance = clamp(opts.tolerance, 0, 100) end
    if opts.dependence then s.dependence = clamp(opts.dependence, 0, 100) end
    if opts.lungs then self.lungs = clamp(opts.lungs, 0, 100) end
    s.buzzes = {}
    if opts.buzzSec and opts.buzzSec > 0 then
        table.insert(s.buzzes, { left = opts.buzzSec, total = opts.buzzSec, strength = Core.effectiveness(self, subId) })
        s.minSinceBuzzDose = 0
    else
        s.minSinceBuzzDose = 1e9
    end
end

-- The player takes a product. Returns a small report for messages.
function Core.use(self, productId)
    local p = self.data.products[productId]
    if not p then return nil end
    local subId = p.substance
    local def = self.data.substances[subId]
    local s = self.subs[subId]

    local eff = Core.effectiveness(self, subId)
    s.level = s.level + p.dose
    s.tolerance = clamp(s.tolerance + def.toleranceGainPerDose * (p.toleranceMult or 1), 0, 100)
    s.dependence = clamp(s.dependence + def.dependenceGainPerDose * (p.dependenceMult or 1), 0, 100)
    s.doses = s.doses + 1

    if p.buzz then
        s.minSinceBuzzDose = 0
        local dur = def.buzzDurationSec * (p.buzzDurationMult or 1)
        table.insert(s.buzzes, { left = dur, total = dur, strength = eff })
    end
    if (p.lungDamage or 0) > 0 then
        self.lungs = clamp(self.lungs + p.lungDamage, 0, 100)
        self.minSinceSmoke = 0
    end

    local st = Core.status(self, subId)
    return {
        product = productId,
        effectiveness = eff,
        overdose = st.stage == "overdose",
        stage = st.stage,
    }
end

-- Advance time. dtSec = seconds of game time since the last call.
function Core.update(self, dtSec)
    if dtSec <= 0 then return end
    local dtMin = dtSec / 60
    self.clockMin = self.clockMin + dtMin

    for id, s in pairs(self.subs) do
        local def = self.data.substances[id]
        -- Exponential decay of the blood level.
        s.level = s.level * (0.5 ^ (dtMin / def.halfLifeMin))
        if s.level < 0.01 then s.level = 0 end
        -- Tolerance fades all the time.
        s.tolerance = clamp(s.tolerance - def.toleranceDecayPerMin * dtMin, 0, 100)
        -- Dependence fades only after a while without a buzz product.
        s.minSinceBuzzDose = s.minSinceBuzzDose + dtMin
        if s.minSinceBuzzDose >= def.dependenceDecayDelayMin then
            s.dependence = clamp(s.dependence - def.dependenceDecayPerMin * dtMin, 0, 100)
        end
        -- Buzzes run out.
        local keep = {}
        for _, b in ipairs(s.buzzes) do
            b.left = b.left - dtSec
            if b.left > 0 then table.insert(keep, b) end
        end
        s.buzzes = keep
    end

    -- Lungs recover slowly after a long time without smoking.
    self.minSinceSmoke = self.minSinceSmoke + dtMin
    local L = self.data.lungs
    if self.minSinceSmoke >= L.recoveryDelayMin then
        self.lungs = clamp(self.lungs - L.recoveryPerMin * dtMin, 0, 100)
    end
end

-- Stage of one substance and the strength (0..1) of each part.
function Core.status(self, subId)
    local def = self.data.substances[subId]
    local s = self.subs[subId]

    -- Buzz: sum of active buzzes, each fading out over its last third.
    local buzz = 0
    for _, b in ipairs(s.buzzes) do
        local fade = clamp(b.left / (b.total / 3), 0, 1)
        buzz = buzz + b.strength * fade
    end
    buzz = clamp(buzz, 0, def.buzzMaxStack)

    -- Craving / withdrawal.
    local threshold = s.dependence * def.cravingScale
    local need = 0
    if s.dependence >= def.cravingMinDependence and threshold > 0 and s.level < threshold then
        need = (threshold - s.level) / threshold
    end
    local craving = clamp(need / def.withdrawalAt, 0, 1)
    local withdrawal = clamp((need - def.withdrawalAt) / (1 - def.withdrawalAt), 0, 1)

    -- Overdose.
    local odLimit = def.overdoseAt + s.tolerance * def.overdoseTolBonus
    local overdose = clamp((s.level - odLimit) / def.overdoseRange, 0, 1)

    local stage = "normal"
    if overdose > 0 then
        stage = "overdose"
    elseif withdrawal > 0 then
        stage = "withdrawal"
    elseif need > 0 then
        stage = "craving"
    elseif buzz > 0.05 then
        stage = "buzz"
    end

    return {
        stage = stage,
        buzz = buzz,
        craving = craving,
        withdrawal = withdrawal,
        overdose = overdose,
        level = s.level,
        threshold = threshold,
        tolerance = s.tolerance,
        dependence = s.dependence,
        effectiveness = Core.effectiveness(self, subId),
    }
end

-- Combine a multiplier with strength t: mult 0.6 at t=1 -> 0.6, at t=0.5 -> 0.8.
local function blend(mult, t)
    return 1 + (mult - 1) * t
end

-- Everything the game layer has to apply right now.
function Core.modifiers(self)
    local m = {
        focusDrainMult = 1,
        focusRegen = true,
        focusBoost = false,
        inaccuracyMult = 1,
        aimTremor = 0,
        dizziness = 0,
        staminaRechargeMult = 1,
        healthRechargeMult = 1,
        coughPerMin = 0,
    }

    for id in pairs(self.subs) do
        local def = self.data.substances[id]
        local st = Core.status(self, id)
        local E = def.effects

        local function apply(fx, t)
            if not fx or t <= 0 then return end
            if fx.focusDrainMult then m.focusDrainMult = m.focusDrainMult * blend(fx.focusDrainMult, t) end
            if fx.inaccuracyMult then m.inaccuracyMult = m.inaccuracyMult * blend(fx.inaccuracyMult, t) end
            if fx.staminaRechargeMult then m.staminaRechargeMult = m.staminaRechargeMult * blend(fx.staminaRechargeMult, t) end
            if fx.focusRegen == false and t >= 0.25 then m.focusRegen = false end
            if fx.focusBoost and t >= 0.3 then m.focusBoost = true end
            if fx.aimTremor then m.aimTremor = m.aimTremor + fx.aimTremor * t end
            if fx.dizziness then m.dizziness = m.dizziness + fx.dizziness * t end
        end

        -- Buzz only counts when you are not in withdrawal (it is what pulls you out).
        apply(E.buzz, clamp(st.buzz, 0, 1.5) * (1 - st.withdrawal))
        apply(E.craving, st.craving * (1 - st.withdrawal))
        apply(E.withdrawal, st.withdrawal)
        apply(E.overdose, st.overdose)
    end

    local L = self.data.lungs
    if self.lungs > L.coughFrom then
        local t = (self.lungs - L.coughFrom) / (100 - L.coughFrom)
        m.coughPerMin = L.coughPerMinAtMax * t
        m.staminaRechargeMult = m.staminaRechargeMult * blend(L.staminaRechargeAtMax, t)
    end
    if self.lungs > L.healthFrom then
        local t = (self.lungs - L.healthFrom) / (100 - L.healthFrom)
        m.healthRechargeMult = blend(L.healthRechargeAtMax, t)
    end

    m.aimTremor = clamp(m.aimTremor, 0, 1)
    m.dizziness = clamp(m.dizziness, 0, 1)
    m.focusDrainMult = clamp(m.focusDrainMult, 0.2, 4)
    m.inaccuracyMult = clamp(m.inaccuracyMult, 0.3, 3)
    m.staminaRechargeMult = clamp(m.staminaRechargeMult, 0.5, 2)
    m.healthRechargeMult = clamp(m.healthRechargeMult, 0.2, 2)
    return m
end

return Core
