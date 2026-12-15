-- Substances Overhaul: substances and products.
--
-- A SUBSTANCE is the chemical (nicotine, alcohol, ...): how it builds up in the
-- body, how tolerance and dependence grow, and what it does at each stage.
-- A PRODUCT is how you take it (cigarette, cigar, vape, patch...): how much of
-- the substance it gives and what extra harm it does.
--
-- To add a new substance later: add one substance table and at least one product.
-- All times are in real minutes of game time (the game timer stops while paused).

local M = {}

M.substances = {
    nicotine = {
        label = "Nicotine",

        -- Blood level (0..100+): halves every halfLifeMin minutes.
        halfLifeMin = 10,

        -- What your body asks for: threshold = dependence * cravingScale.
        -- Dependence 0 -> you never crave. Dependence 100 -> you crave below 50.
        cravingScale = 0.5,
        -- Below this dependence you never get craving, whatever the level.
        cravingMinDependence = 10,
        -- Deficit (0..1 of the threshold) at which craving becomes withdrawal.
        withdrawalAt = 0.5,

        -- Tolerance (0..100): grows with each dose, fades when you stop.
        toleranceGainPerDose = 6,
        toleranceDecayPerMin = 1 / 3,
        -- How much of the effect tolerance can take away (0.7 = at 100 it works at 30%).
        toleranceMaxReduction = 0.7,

        -- Dependence (0..100): grows slowly, fades very slowly and only while
        -- you have not taken a "buzz" product for dependenceDecayDelayMin minutes.
        dependenceGainPerDose = 4,
        dependenceDecayPerMin = 1 / 5,
        dependenceDecayDelayMin = 30,

        -- Buzz after a dose that gives one. Its strength depends on how much
        -- nicotine you have ABOVE what your body needs (the craving threshold):
        -- buzzFullAbove over the threshold = full buzz, more stacks up to
        -- buzzMaxStack. Smoking in withdrawal mostly just makes you feel normal.
        buzzDurationSec = 120,
        buzzFullAbove = 35,
        buzzMaxStack = 1.5,

        -- Overdose: level above overdoseAt (+ tolerance * overdoseTolBonus).
        overdoseAt = 110,
        overdoseTolBonus = 0.3,
        -- Level over the limit that means full-strength overdose.
        overdoseRange = 40,

        -- Gameplay effects. Each is applied with the strength of its stage (0..1).
        effects = {
            buzz = {
                focusDrainMult = 0.6,   -- Focus drains 40% slower while active (stronger buzz: up to 60%)
            },
            craving = {
                focusRegen = false,     -- Focus does not fill by itself
            },
            withdrawal = {
                focusDrainMult = 2.0,   -- Focus drains twice as fast
                focusRegen = false,
                aimTremor = 1.0,        -- shaky hands (always, stronger when aiming)
                staminaRechargeMult = 0.8,
            },
            overdose = {
                aimTremor = 0.6,
                dizziness = 1.0,        -- drunk walk + camera sway
            },
        },
    },
}

M.products = {
    -- The game's own cigarette. There is one brand in GTA VI.
    cigarette = {
        label = "Cigarette",
        substance = "nicotine",
        dose = 40,
        buzz = true,
        dependenceMult = 1.0,
        toleranceMult = 1.0,
        lungDamage = 1.0,
    },
    -- Ready for later (cigar / vape / patch). Not detected in game yet.
    cigar = {
        label = "Cigar",
        substance = "nicotine",
        dose = 55,
        buzz = true,
        buzzDurationMult = 2.0,
        dependenceMult = 1.2,
        toleranceMult = 1.0,
        lungDamage = 2.5,
    },
    vape = {
        label = "Vape",
        substance = "nicotine",
        dose = 15,
        buzz = true,
        buzzDurationMult = 0.5,
        dependenceMult = 0.8,
        toleranceMult = 0.6,
        lungDamage = 0.3,
    },
    patch = {
        label = "Patch",
        substance = "nicotine",
        dose = 30,
        buzz = false,
        dependenceMult = 0.0,
        toleranceMult = 0.3,
        lungDamage = 0.0,
    },
}

-- Long-term lung damage (0..100), shared by every smoked product.
M.lungs = {
    -- Recovers only after this many minutes without smoking.
    recoveryDelayMin = 60,
    recoveryPerMin = 1 / 30,
    -- Above this, coughing starts and stamina suffers.
    coughFrom = 30,
    -- Coughs per minute at 100 damage (scales linearly from coughFrom).
    coughPerMinAtMax = 3,
    -- Stamina recharge multiplier at 100 damage (scales from coughFrom).
    staminaRechargeAtMax = 0.55,
    -- Health regen multiplier at 100 damage (scales from healthFrom).
    healthFrom = 60,
    healthRechargeAtMax = 0.5,
}

return M
