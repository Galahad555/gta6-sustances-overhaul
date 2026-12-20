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
        rush = 0,                 -- fresh nicotine "kick" (fast, drives the buzz)
        minSinceBuzzDose = 1e9,   -- minutes since the last product that gives a buzz
        doses = 0,                -- lifetime count
        crash = 0,                -- comedown waiting for the high to end (substances with def.crash)
        lastRoll = 0,             -- dependence gained by the last dose (random for some substances)
    }
end

-- data = the table returned by substances_data.luau
-- rng = optional function returning 0..1 (random dependence rolls); math.random by default.
function Core.new(data, rng)
    local self = {
        data = data,
        rng = rng or math.random,
        subs = {},
        lungs = 0,
        minSinceSmoke = 1e9,
        heart = 0,                -- long-term heart damage (cocaine), 0..100
        clockMin = 0,
    }
    for id in pairs(data.substances) do
        self.subs[id] = newSubstanceState()
    end
    return self
end

-- Snapshot for vise.storage (plain numbers only).
function Core.serialize(self)
    local out = { v = 1, lungs = self.lungs, minSinceSmoke = self.minSinceSmoke, heart = self.heart, subs = {} }
    for id, s in pairs(self.subs) do
        out.subs[id] = {
            level = s.level,
            tolerance = s.tolerance,
            dependence = s.dependence,
            minSinceBuzzDose = s.minSinceBuzzDose,
            rush = s.rush,
            doses = s.doses,
            crash = s.crash,
        }
    end
    return out
end

function Core.load(self, saved)
    if type(saved) ~= "table" then return end
    self.lungs = tonumber(saved.lungs) or 0
    self.minSinceSmoke = tonumber(saved.minSinceSmoke) or 1e9
    self.heart = tonumber(saved.heart) or 0
    if type(saved.subs) == "table" then
        for id, sv in pairs(saved.subs) do
            local s = self.subs[id]
            if s and type(sv) == "table" then
                s.level = tonumber(sv.level) or 0
                s.tolerance = tonumber(sv.tolerance) or 0
                s.dependence = tonumber(sv.dependence) or 0
                s.minSinceBuzzDose = tonumber(sv.minSinceBuzzDose) or 1e9
                s.rush = tonumber(sv.rush) or 0
                s.doses = tonumber(sv.doses) or 0
                s.crash = tonumber(sv.crash) or 0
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

-- How much fresh kick you need to feel a buzz (grows with tolerance).
function Core.kickNeeded(self, subId)
    local def = self.data.substances[subId]
    local tol = clamp(self.subs[subId].tolerance, 0, 100) / 100
    return def.buzzKickAt + (def.buzzKickAtMaxTol - def.buzzKickAt) * tol
end

-- Seconds of buzz left (0 = none). The kick halves every rushHalfLifeMin, and
-- the buzz counts while it is a little above the kick you need.
function Core.buzzSecondsLeft(self, subId)
    local def = self.data.substances[subId]
    local s = self.subs[subId]
    local need = Core.kickNeeded(self, subId) + 0.05 * def.buzzFullAbove
    if s.rush <= need then return 0 end
    return def.rushHalfLifeMin * 60 * math.log(s.rush / need) / math.log(2)
end

-- Death: what is in your blood is gone; tolerance, dependence and lungs stay.
function Core.clearBlood(self)
    for _, s in pairs(self.subs) do
        s.level = 0
        s.rush = 0
        s.crash = 0
    end
end

-- Debug: put a substance straight into a given state.
-- opts = { level, tolerance, dependence, lungs, rush }
function Core.debugSet(self, subId, opts)
    local s = self.subs[subId]
    if not s then return end
    if opts.level then s.level = opts.level end
    if opts.tolerance then s.tolerance = clamp(opts.tolerance, 0, 100) end
    if opts.dependence then s.dependence = clamp(opts.dependence, 0, 100) end
    if opts.lungs then self.lungs = clamp(opts.lungs, 0, 100) end
    if opts.heart then self.heart = clamp(opts.heart, 0, 100) end
    s.crash = opts.crash or 0
    s.rush = opts.rush or 0
    s.minSinceBuzzDose = s.rush > 0 and 0 or 1e9
end

-- Dependence one dose adds. Fixed (dependenceGainPerDose) or, when the
-- substance has dependenceRoll, a roll: { { chance, min, max }, ... }.
function Core.rollDependence(self, subId)
    local def = self.data.substances[subId]
    local roll = def.dependenceRoll
    if not roll then return def.dependenceGainPerDose end
    local r = self.rng()
    local acc = 0
    for i, band in ipairs(roll) do
        acc = acc + band[1]
        if r < acc or i == #roll then
            return band[2] + (band[3] - band[2]) * self.rng()
        end
    end
    return 0
end

-- The player takes a product. Returns a small report for messages.
-- amount: how much of the product (1 = a whole cigarette, 1/9 = one puff).
function Core.use(self, productId, amount)
    local p = self.data.products[productId]
    local k = amount or 1
    if not p then return nil end
    local subId = p.substance
    local def = self.data.substances[subId]
    local s = self.subs[subId]

    local eff = Core.effectiveness(self, subId)
    s.level = s.level + p.dose * k
    s.tolerance = clamp(s.tolerance + def.toleranceGainPerDose * (p.toleranceMult or 1) * k, 0, 100)
    local gain = Core.rollDependence(self, subId) * (p.dependenceMult or 1) * k
    s.lastRoll = gain
    s.dependence = clamp(s.dependence + gain, 0, 100)
    s.doses = s.doses + k
    if def.crash then
        s.crash = s.crash + p.dose * k
    end

    if p.buzz then
        s.minSinceBuzzDose = 0
        s.rush = s.rush + p.dose * (p.rushMult or 1) * k
    end
    if (p.lungDamage or 0) > 0 then
        self.lungs = clamp(self.lungs + p.lungDamage * k, 0, 100)
        self.minSinceSmoke = 0
    end
    if (p.heartDamage or 0) > 0 then
        self.heart = clamp(self.heart + p.heartDamage * k, 0, 100)
    end

    local st = Core.status(self, subId)
    return {
        product = productId,
        dependenceGain = gain,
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
        -- The kick fades fast.
        s.rush = s.rush * (0.5 ^ (dtMin / def.rushHalfLifeMin))
        if s.rush < 0.01 then s.rush = 0 end
        -- The comedown only starts to wear off once the high is over.
        if def.crash and s.crash > 0 and s.rush <= Core.kickNeeded(self, id) then
            s.crash = s.crash * (0.5 ^ (dtMin / def.crash.halfLifeMin))
            if s.crash < 0.01 then s.crash = 0 end
        end
    end

    -- Heart: an overdose strains it while it lasts; it heals very slowly
    -- once you have been clean for a while.
    local H = self.data.heart
    if H then
        for id, def in pairs(self.data.substances) do
            if def.heartOverdosePerMin then
                local od = Core.status(self, id).overdose
                if od > 0 then
                    self.heart = clamp(self.heart + def.heartOverdosePerMin * od * dtMin, 0, 100)
                end
            end
        end
        local coke = self.subs.cocaine
        if not coke or coke.minSinceBuzzDose >= H.recoveryDelayMin then
            self.heart = clamp(self.heart - H.recoveryPerMin * dtMin, 0, 100)
        end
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

    local threshold = s.dependence * def.cravingScale

    -- Buzz: the fresh kick above what you are used to. Tolerance raises the
    -- bar, so the same cigarette pegs shorter and softer as you get used to it.
    local kickNeeded = Core.kickNeeded(self, subId)
    local buzz = clamp((s.rush - kickNeeded) / def.buzzFullAbove, 0, def.buzzMaxStack)

    -- Craving / withdrawal.
    local need = 0
    if s.dependence >= def.cravingMinDependence and threshold > 0 and s.level < threshold then
        need = (threshold - s.level) / threshold
    end
    local craving = clamp(need / def.withdrawalAt, 0, 1)
    local withdrawal = clamp((need - def.withdrawalAt) / (1 - def.withdrawalAt), 0, 1)

    -- Overdose.
    local odLimit = def.overdoseAt + s.tolerance * def.overdoseTolBonus
    -- A damaged heart gives out sooner.
    if def.heartOverdoseDrop then
        odLimit = odLimit - def.heartOverdoseDrop * clamp(self.heart or 0, 0, 100) / 100
    end
    local overdose = clamp((s.level - odLimit) / def.overdoseRange, 0, 1)

    -- Comedown: after the high, as strong as the binge was big.
    local crash = 0
    if def.crash and buzz <= 0.05 then
        crash = clamp(s.crash / def.crash.fullAt, 0, 1)
        if crash < 0.1 then crash = 0 end
    end

    local stage = "normal"
    if overdose > 0 then
        stage = "overdose"
    elseif withdrawal > 0 then
        stage = "withdrawal"
    elseif crash > 0 then
        stage = "crash"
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
        crash = crash,
        level = s.level,
        threshold = threshold,
        tolerance = s.tolerance,
        dependence = s.dependence,
        lastRoll = s.lastRoll,
        effectiveness = Core.effectiveness(self, subId),
        rush = s.rush,
        kickNeeded = kickNeeded,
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
        aimTremor = 0,
        dizziness = 0,
        staminaRechargeMult = 1,
        healthRechargeMult = 1,
        coughPerMin = 0,
        staminaDepletionMult = 1,
        healthDrainPerSec = 0,
        sway = 0,                 -- light camera sway (a strong high), 0..1
        chestPainPerMin = 0,      -- damaged heart: chest pain episodes per minute
    }
    local stim = 0                -- how hard a stimulant is pushing the heart right now

    for id in pairs(self.subs) do
        local def = self.data.substances[id]
        local st = Core.status(self, id)
        local E = def.effects

        local function apply(fx, t)
            if not fx or t <= 0 then return end
            -- A buzz gives a flat multiplier while it lasts ("x" at a normal
            -- high, "xStrong" when stacked); everything else scales with t.
            local function mult(key)
                local v = fx[key]
                if not v then return 1 end
                local strong = fx[key .. "Strong"]
                if strong then
                    if t <= 0.05 then return 1 end
                    local extra = clamp((t - 1) / 0.5, 0, 1)
                    return v + (strong - v) * extra
                end
                return blend(v, math.min(t, 1))
            end
            m.focusDrainMult = m.focusDrainMult * mult("focusDrainMult")
            m.staminaRechargeMult = m.staminaRechargeMult * mult("staminaRechargeMult")
            m.staminaDepletionMult = m.staminaDepletionMult * mult("staminaDepletionMult")
            m.healthRechargeMult = m.healthRechargeMult * mult("healthRechargeMult")
            -- Sway only once the high is strong (above half strength).
            if fx.sway then m.sway = m.sway + fx.sway * clamp((t - 0.5) / 0.75, 0, 1) end
            if fx.focusRegen == false and t >= 0.25 then m.focusRegen = false end
            if fx.aimTremor then m.aimTremor = m.aimTremor + fx.aimTremor * math.min(t, 1) end
            if fx.dizziness then m.dizziness = m.dizziness + fx.dizziness * math.min(t, 1) end
            if fx.healthDrainPerSec then m.healthDrainPerSec = m.healthDrainPerSec + fx.healthDrainPerSec * math.min(t, 1) end
        end

        -- Buzz only counts when you are not in withdrawal (it is what pulls you out).
        apply(E.buzz, clamp(st.buzz, 0, 1.5) * (1 - st.withdrawal))
        apply(E.crash, st.crash * (1 - st.withdrawal))
        apply(E.craving, st.craving * (1 - st.withdrawal))
        apply(E.withdrawal, st.withdrawal)
        apply(E.overdose, st.overdose)
        if def.heartOverdosePerMin then
            stim = math.max(stim, clamp(st.buzz, 0, 1), st.overdose * 2)
        end
    end

    local H = self.data.heart
    if H and self.heart > H.painFrom then
        local t = (self.heart - H.painFrom) / (100 - H.painFrom)
        m.chestPainPerMin = H.painPerMinAtMax * t * (1 + H.painStimMult * stim)
    end
    if H and self.heart > H.healthFrom then
        local t = (self.heart - H.healthFrom) / (100 - H.healthFrom)
        m.healthRechargeMult = m.healthRechargeMult * blend(H.healthRechargeAtMax, t)
    end

    local L = self.data.lungs
    if self.lungs > L.coughFrom then
        local t = (self.lungs - L.coughFrom) / (100 - L.coughFrom)
        m.coughPerMin = L.coughPerMinAtMax * t
        m.staminaRechargeMult = m.staminaRechargeMult * blend(L.staminaRechargeAtMax, t)
        m.staminaDepletionMult = m.staminaDepletionMult * blend(L.staminaDepletionAtMax, t)
    end
    if self.lungs > L.healthFrom then
        local t = (self.lungs - L.healthFrom) / (100 - L.healthFrom)
        m.healthRechargeMult = m.healthRechargeMult * blend(L.healthRechargeAtMax, t)
    end

    m.aimTremor = clamp(m.aimTremor, 0, 1)
    m.dizziness = clamp(m.dizziness, 0, 1)
    m.sway = clamp(m.sway, 0, 1)
    m.focusDrainMult = clamp(m.focusDrainMult, 0.2, 4)
    m.staminaRechargeMult = clamp(m.staminaRechargeMult, 0.5, 2)
    m.healthRechargeMult = clamp(m.healthRechargeMult, 0.2, 2)
    m.staminaDepletionMult = clamp(m.staminaDepletionMult, 0.2, 4)
    return m
end

return Core
