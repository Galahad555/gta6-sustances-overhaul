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

    cocaine = {
        label = "Cocaine",

        -- Same two numbers as nicotine: blood level (slow) and kick (fast).
        -- A bag adds its dose (40) to both. Compared to a cigarette the high
        -- is longer and stronger, there is a comedown after it, and the
        -- habit can grab you on any bag (dependenceRoll).

        -- Blood level halves every 10 min: you are clean again ~40 min after a bag.
        halfLifeMin = 10,

        -- Craving below dependence * 0.25 (from dependence 20, two or three bags
        -- if you are unlucky). Dependence 40 -> craving ~20 min after a bag,
        -- withdrawal ~10 min later. Dependence 100 -> craving ~7 min after.
        cravingScale = 0.25,
        cravingMinDependence = 20,
        withdrawalAt = 0.5,

        -- Tolerance builds fast in a binge (+6 a bag) and fades in hours (6 per hour).
        toleranceGainPerDose = 6,
        toleranceDecayPerMin = 1 / 10,
        toleranceMaxReduction = 0.6,

        -- Dependence: a roll every bag. { chance, min, max }:
        --   30% nothing, 40% +5..10, 22% +10..15, 8% +20..30 (the one that hooks you).
        -- About +8 a bag on average: 10-12 bags and you are hooked.
        dependenceGainPerDose = 8,   -- only used if dependenceRoll is removed
        dependenceRoll = {
            { 0.30, 0, 0 },
            { 0.40, 5, 10 },
            { 0.22, 10, 15 },
            { 0.08, 20, 30 },
        },
        -- A roll this big is something you notice ("I want another one already").
        dependenceBigRoll = 18,
        -- It fades slowly: 3 points per hour, only after 2 hours clean.
        dependenceDecayPerMin = 1 / 20,
        dependenceDecayDelayMin = 120,

        -- High. With a 40 kick: ~6.5 min the first times, ~3 min at tolerance 100.
        -- A second bag on top stacks: stronger and longer.
        rushHalfLifeMin = 2.5,
        buzzKickAt = 5,
        buzzKickAtMaxTol = 15,
        buzzFullAbove = 35,
        buzzMaxStack = 1.5,

        -- Comedown after the high: every bag adds its dose; one bag = half
        -- strength, two or more in a row = full. It wears off (halves every
        -- 6 min) only once the high is over: one bag ~15 min, a binge longer.
        crash = {
            fullAt = 80,
            halfLifeMin = 6,
        },

        -- Overdose: three bags close together (four or more with tolerance).
        overdoseAt = 95,
        overdoseTolBonus = 0.4,
        overdoseRange = 45,
        -- A damaged heart (see M.heart) lowers that limit: at heart 100 it is
        -- 30 lower, so two bags close together can already be too much.
        heartOverdoseDrop = 30,
        -- An overdose strains the heart: +10 per minute at full strength.
        heartOverdosePerMin = 10,

        effects = {
            buzz = {
                staminaDepletionMult = 0.5,        -- stamina lasts twice as long
                staminaDepletionMultStrong = 0.3,  -- ...even more with a bag on top
                staminaRechargeMult = 1.5,
                staminaRechargeMultStrong = 1.8,
            },
            crash = {
                staminaRechargeMult = 0.7,
                staminaDepletionMult = 1.3,
                healthRechargeMult = 0.85,
            },
            craving = {
                staminaRechargeMult = 0.85,
            },
            withdrawal = {
                staminaRechargeMult = 0.6,    -- wiped out
                staminaDepletionMult = 1.5,
                focusDrainMult = 1.3,
                healthRechargeMult = 0.8,
            },
            overdose = {
                aimTremor = 0.8,           -- heart racing, jittery hands
                dizziness = 0.3,
                healthDrainPerSec = 0.5,   -- slowly losing health (never below cocaineOverdoseMinHealth)
            },
        },
    },

    -- THC (joints). Not very addictive: dependence grows slowly and only
    -- heavy, constant use leads to (mild) withdrawal. The high lasts longer
    -- than a cigarette's buzz and tolerance builds fast and fades slowly.
    thc = {
        label = "THC",

        -- Blood level: halves every 25 min. Drives the "greening out" (too
        -- much at once) and, for heavy users, craving and withdrawal.
        halfLifeMin = 25,

        -- Craving only from dependence 30 (about 20 joints without a long
        -- break). Nicotine starts at 15 (about 8 cigarettes).
        cravingScale = 0.3,
        cravingMinDependence = 30,
        withdrawalAt = 0.5,

        -- Tolerance: +6 per joint, fades 3 points per hour. At 100 a joint
        -- works at 40%.
        toleranceGainPerDose = 6,
        toleranceDecayPerMin = 1 / 20,
        toleranceMaxReduction = 0.6,

        -- Dependence: +1.5 per joint; after 2 hours without smoking it fades
        -- 1 point per hour.
        dependenceGainPerDose = 1.5,
        dependenceDecayPerMin = 1 / 60,
        dependenceDecayDelayMin = 120,

        -- The high: the kick halves every 4.5 min. First joints ~9 min,
        -- tolerance 50 ~5 min, tolerance 100 ~3 min.
        rushHalfLifeMin = 4.5,
        buzzKickAt = 8,
        buzzKickAtMaxTol = 25,
        buzzFullAbove = 35,
        buzzMaxStack = 1.5,

        -- Greening out: 3 joints in a row when you are not used to it
        -- (4 or more with tolerance 50).
        overdoseAt = 90,
        overdoseTolBonus = 0.6,
        overdoseRange = 30,

        effects = {
            buzz = {
                focusDrainMult = 0.75,        -- Focus drains at 0.75 speed while high
                focusDrainMultStrong = 0.6,   -- ...0.6 with two joints stacked
                healthRechargeMult = 1.5,     -- relaxed, less pain: health comes back faster
                staminaDepletionMult = 1.25,  -- a bit lazy: stamina runs out sooner
                sway = 1.0,                   -- light camera sway, only with a strong high
            },
            craving = {},
            withdrawal = {
                focusDrainMult = 1.2,         -- irritable: Focus drains a bit faster
                healthRechargeMult = 0.85,
                staminaRechargeMult = 0.9,
            },
            overdose = {
                dizziness = 0.8,              -- greening out: wobbly walk
                staminaRechargeMult = 0.7,
                focusRegen = false,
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
    -- The game's joint.
    joint = {
        label = "Joint",
        substance = "thc",
        dose = 40,
        buzz = true,
        dependenceMult = 1.0,
        toleranceMult = 1.0,
        lungDamage = 0.8,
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

-- The game's bag of cocaine (inventory item).
M.products.cocaine_bag = {
    label = "Bag of cocaine",
    substance = "cocaine",
    dose = 40,
    buzz = true,
    dependenceMult = 1.0,
    toleranceMult = 1.0,
    lungDamage = 0.0,
    heartDamage = 1.5,     -- 20 bags = heart 30, where chest pains start
}

-- Long-term heart damage (0..100), from cocaine. Like the lungs for smoking:
-- it builds up bag after bag (and much faster in an overdose) and heals very
-- slowly once you stay clean.
M.heart = {
    -- Heals only after this many minutes without a bag: 1.5 points per hour.
    recoveryDelayMin = 120,
    recoveryPerMin = 1 / 40,
    -- Above this, chest pains start: a few health points and a jolt.
    painFrom = 30,
    -- Episodes per minute at 100 damage, clean (scales linearly from painFrom).
    painPerMinAtMax = 0.1,
    -- While high they come this many times more often (x3 at a full high,
    -- x5 in an overdose).
    painStimMult = 2,
    -- Health lost in one episode (never below cocaineOverdoseMinHealth).
    painHealth = 6,
    -- Health regen multiplier at 100 damage (scales from healthFrom).
    healthFrom = 50,
    healthRechargeAtMax = 0.6,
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
