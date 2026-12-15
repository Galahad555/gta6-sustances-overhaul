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

        -- Two numbers move after each cigarette:
        --   * blood level: what your body has. Slow. Drives craving,
        --     withdrawal and overdose.
        --   * kick (rush): the fresh hit. Fast. Drives the buzz.
        -- A cigarette adds its dose (40) to both.

        -- Blood level (0..100+): halves every halfLifeMin minutes.
        halfLifeMin = 10,

        -- What your body asks for: threshold = dependence * cravingScale.
        -- Dependence 40 (about 20 cigarettes) -> you crave below 16, which is
        -- ~13 min after a cigarette. Dependence 100 -> you crave below 40.
        cravingScale = 0.4,
        -- Below this dependence you never crave (about 8 cigarettes).
        cravingMinDependence = 15,
        -- Deficit (0..1 of the threshold) at which craving becomes withdrawal.
        withdrawalAt = 0.5,

        -- Tolerance (0..100): +4 per cigarette, fades 4 points per hour.
        toleranceGainPerDose = 4,
        toleranceDecayPerMin = 1 / 15,
        -- How much of the effect tolerance can take away (0.7 = at 100 it works at 30%).
        toleranceMaxReduction = 0.7,

        -- Dependence (0..100): +2 per cigarette (10 cigarettes = 20, a minimal
        -- habit; 20 cigarettes = 40, a smoker). It only fades after
        -- dependenceDecayDelayMin minutes without smoking, 2 points per hour.
        dependenceGainPerDose = 2,
        dependenceDecayPerMin = 1 / 30,
        dependenceDecayDelayMin = 60,

        -- Buzz. The kick halves every rushHalfLifeMin minutes; you feel a buzz
        -- while it is above buzzKickAt (no tolerance) .. buzzKickAtMaxTol
        -- (tolerance 100). With a 40 kick that means:
        --   first cigarettes ~4.5 min, tolerance 35 ~2.5 min,
        --   tolerance 65 ~1.7 min, tolerance 100 ~1 min.
        -- Two in a row stack: stronger and ~1.5 min longer.
        rushHalfLifeMin = 1.5,
        buzzKickAt = 5,
        buzzKickAtMaxTol = 25,
        -- Kick above the needed one that gives a full-strength buzz.
        buzzFullAbove = 35,
        buzzMaxStack = 1.5,

        -- Overdose: blood level above overdoseAt (+ tolerance * overdoseTolBonus).
        -- Clean: 3 in a row. Experienced (tolerance 65): about 4 in a row.
        overdoseAt = 100,
        overdoseTolBonus = 0.3,
        -- Level over the limit that means full-strength overdose.
        overdoseRange = 40,

        -- Gameplay effects. Each is applied with the strength of its stage (0..1).
        effects = {
            buzz = {
                focusDrainMult = 0.6,         -- Focus drains at 0.6 speed during a normal buzz
                focusDrainMultStrong = 0.3,   -- ...down to 0.3 with a stacked, strong buzz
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
        rushMult = 0.7,        -- slower, longer smoke: softer kick
        dependenceMult = 1.2,
        toleranceMult = 1.0,
        lungDamage = 2.5,
    },
    vape = {
        label = "Vape",
        substance = "nicotine",
        dose = 15,
        buzz = true,
        rushMult = 0.6,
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
    -- Stamina drains this much faster at 100 damage (scales from coughFrom).
    staminaDepletionAtMax = 2.5,
    -- Health regen multiplier at 100 damage (scales from healthFrom).
    healthFrom = 60,
    healthRechargeAtMax = 0.5,
}

return M
