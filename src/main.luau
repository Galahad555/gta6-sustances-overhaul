-- ============================================================================
-- Substances Overhaul (GTA VI, VISE Luau) - v1.9: cigarettes, joints and cocaine
--
-- Smoking stops being "a bit of Focus and a bit less health":
--   * Buzz: Focus drains slower while you use it. The more nicotine you have
--     above what your body needs, the stronger. Your Focus boost is never touched.
--   * Tolerance: each cigarette works a little less.
--   * Dependence: if you don't smoke, craving (Focus stops refilling by
--     itself) and then withdrawal (Focus drains twice as fast, shaky hands,
--     slower stamina regen).
--   * Chain smoking: overdose - you walk like a drunk and the camera sways.
--   * Lungs: damage builds up -> coughing, slower stamina and health regen.
--   * Joints (THC) and cocaine have their own highs, comedowns and habits.
--   * Heart: cocaine wears it down -> chest pains, earlier overdoses.
--   * Hospital: a paid check-up treats lungs and heart, and detoxes you.
--
-- You smoke with the game's own inventory cigarette. Each puff costs a few
-- health points; the mod recognises that pattern, gives most of that health
-- back, and counts the cigarette.
--
-- Keys (change them below). Playing normally you need none of them.
--   END            open/close the debug panel
--   With the debug panel open:
--     HOME         "test" smoke without a cigarette
--     INSERT       "test" bag of cocaine without the item
--     PAGEUP       "test" joint
--     DELETE+HOME  reset the current character
--     NUMPAD1..8   jump to a stage (clean, buzz, craving, withdrawal...)
--     NUMPAD9      automatic test of every stage (results go to vise.log)
--     DELETE+INSERT  cocaine: jump to the next stage
--     NUMPAD0      freeze/unfreeze the addiction clock
--     DECIMAL      change the language of the messages (numpad "." key)
--     MULTIPLY     sound probe: plays the game's pain sounds to find a cough (numpad "*")
--     PAGEDOWN     "that was a joint" / "no, it was a cigarette"
--     DELETE + PAGEDOWN  joint stages: high, greening out, craving, withdrawal, clean
--     DIVIDE       guided test session (numpad "/"): then numpad "+" marks the
--                  start/end of each step and numpad "-" redoes or skips it
-- ============================================================================

-- ---------------------------------------------------------------- CONFIG ----
local CONFIG = {
    debugKey = "END",
    testSmokeKey = "HOME",
    testJointKey = "PAGEUP",
    relabelKey = "PAGEDOWN",    -- panel open: the last smoke was a joint (or, again, a cigarette)
                                -- panel open, with resetModifierKey held: cycle the joint stages
    resetModifierKey = "DELETE",
    -- The "test" keys (HOME, PAGEUP, INSERT, DELETE + HOME) only work with the
    -- debug panel open, so nobody gets a free smoke or loses their progress
    -- by accident. false = they work any time (as before v1.9).
    testKeysNeedPanel = true,
    -- Guided test session (see README): start it with the panel open, then
    -- mark the start and end of each action. Lines go to vise.log as "TEST".
    testModeKey = "DIVIDE",      -- numpad /
    testMarkKey = "ADD",         -- numpad +
    testRedoKey = "SUBTRACT",    -- numpad -

    -- "auto" follows the game's language. Or force one: "en", "es", "pt",
    -- "fr", "de", "it", "pl", "ru".
    language = "auto",
    showDebugAtStart = false,
    messages = true,         -- character thoughts on screen
    messageStyle = "subtitle", -- "subtitle" (bottom centre) or "notice" (the game's side notices)
    subtitleSec = 4,
    subtitleY = 0.86,        -- fraction of screen height
    -- Cough sounds: numbers from the sound probe (numpad * in the debug panel)
    -- that sound like a cough. One is picked at random. {} = silent cough.
    coughSounds = { 3, 6 },
    verboseLog = true,       -- detailed lines in vise.log (stage changes, status)
    statusLogSec = 10,       -- status line every N seconds while something is going on

    -- How much of the game's own health loss from smoking we give back.
    -- 0.85 = the immediate loss stays at 15%; the real cost is the long-term damage.
    vanillaHealthRefund = 0.85,

    -- Detecting the game's cigarette: a "smoking session" of small health
    -- drops (puffs). The game takes 3 health per puff, with pauses of up to a
    -- few seconds (longer if you walk), and raises Focus at the end.
    autoDetect = true,
    puffsPerCigarette = 9,   -- a whole cigarette in the game
    puffDropMin = 2,         -- a puff costs 3 health (2..4 allows a regen tick in between)
    puffDropMax = 4,
    detectFocusRise = 0.5,   -- the game raises Focus when you finish the cigarette
    cigaretteIdleMs = 120000, -- no puff for 2 min = you put it out
    -- Against false alarms (a bump in the car, a fall). The game tells us
    -- when you are using an item: a health drop while you use one is a puff
    -- and counts right away, even a single one; a drop without it is ignored.
    -- Only if this build doesn't give that signal: small health drops wait
    -- and count once 3 of them come within 2 minutes on foot.
    itemUseGraceMs = 2500,     -- a drop this soon after item use still counts
    puffsToConfirm = 3,
    puffConfirmGapMs = 120000, -- longest gap between puffs before they are confirmed
    puffMinGapMs = 400,       -- puffs are never closer than this
    -- Item ids (from "item" in the puff lines of vise.log) that are NOT
    -- cigarettes, e.g. joints. Their puffs are ignored.
    ignoreItems = {},
    -- Joints are smoked like cigarettes (puffs that cost a little health).
    -- Item ids listed here count as joints. The mod also learns them: after
    -- smoking a joint, open the debug panel and press PAGEDOWN.
    jointItems = {},
    puffsPerJoint = 9,
    jointCoughBelowTolerance = 30, -- not used to it: a puff can make you cough
    jointCoughChance = 0.35,
    relabelWithinMin = 30,         -- PAGEDOWN fixes a smoke up to this long ago

    -- Cocaine: the game's bag of cocaine from the inventory. Every item you
    -- use is written to vise.log ("ITEM used: ...") with its id and what it
    -- did. A bag is recognised by its prop (the bag model), by a known id,
    -- or, the first time, by what it does: the game's stamina boost with no
    -- puffs. Then its id is remembered.
    cocaineItems = {},           -- item ids that are cocaine
    notCocaineItems = {},        -- item ids that must never count as cocaine (an energy drink, say)
    cocaineLearn = true,         -- remember the id of an item recognised as cocaine by its effect
    cocaineDetectByBoost = true, -- if the game never reports item use: a stamina boost without smoking counts as a bag
    itemSettleMs = 2500,         -- after an item use ends, wait this long for its effect
    itemMinUseMs = 800,          -- shorter item uses were cancelled
    boostJump = 0.5,             -- max stamina going up by this much = the game's stamina boost
    cocaineOverdoseMinHealth = 25, -- a cocaine overdose drains health down to here, never lower
    testCocaineKey = "INSERT",   -- "test" bag. DELETE + INSERT: next cocaine stage with the
                                 -- debug panel open, forget the learned items with it closed

    -- Shaky hands (camera shake amplitude) at full withdrawal.
    tremorIdleAmplitude = 0.3,  -- always, while walking around
    tremorAimAmplitude = 0.6,   -- while aiming
    -- Overdose: drunk walk strength (0..1) and camera sway.
    drunkMax = 1.0,
    dizzyCameraAmplitude = 0.4,
    highSwayAmplitude = 0.12,   -- a strong joint high: very light camera sway
    coughShakeAmplitude = 0.4,
    chestPainShakeAmplitude = 0.6, -- damaged heart: the jolt of a chest pain
    chestPainSounds = {},          -- pain sound ids for a chest pain (see MULTIPLY); none by default

    -- Nicotine bar: shows how much buzz you have left, as one more row under
    -- the game's health / Focus / stamina bars (top left), always the last one.
    bar = true,
    -- Match the game's HUD setting: "dynamic" (bars show when they change or
    -- when you press down), "always" or "never".
    hudMode = "dynamic",
    hudPeekKey = "DOWN",         -- keyboard: arrow down shows the HUD
    hudPeekPad = "DPAD_DOWN",    -- pad: D-pad down
    hudPeekSec = 13,             -- how long the game keeps it after the press
    hudWheelKey = "TAB",         -- the item wheel shows every bar while it is open
    hudWheelPad = "LB",
    hudMeterShowSec = 4.5,       -- how long a bar stays after its value changes
    hudOrder = { "health", "stamina", "focus" },  -- the game's rows, top to bottom
    -- Sizes in pixels at 1080p (they scale with the screen height), measured
    -- on the game's own bars.
    barX = 63,               -- left edge of the bars
    barY = 28,               -- top of the FIRST row
    barRowStep = 30,         -- from one row to the next
    barWidth = 167,          -- a full bar
    barHeight = 15,          -- including the dark outline
    barOutline = 1.5,
    barIcon = true,          -- the round icon on the left, like the game's
    barIconX = 45,           -- icon centre
    barIconSize = 24,
    barColor = { 240, 184, 104 },     -- ember amber, in the game's pastel style
    barOverdoseColor = { 226, 120, 110 },
    jointBar = true,                  -- a second bar for the joint high, under the nicotine one
    jointBarColor = { 150, 206, 120 }, -- soft green
    jointBarOverdoseColor = { 196, 214, 110 },
    cocaineBar = true,                -- a bar for the cocaine high, under the joint one
    cocaineBarColor = { 172, 214, 240 }, -- ice blue
    cocaineBarOverdoseColor = { 226, 120, 110 },
    barBlinkBelow = 0.15,
    barWithdrawalColor = { 230, 70, 60 },
    withdrawalFlashSec = 2,            -- each flash of the empty bar
    withdrawalFlashEverySec = { 60, 20 }, -- start of withdrawal .. full withdrawal
    cravingFlashSec = 1,               -- craving: one short, soft flash
    cravingFlashEverySec = 90,

    autoTestStepSec = 10,
    saveEverySec = 15,

    -- Each protagonist has their own body. Where a new one starts:
    characterStart = {
        jason = { tolerance = 20 },   -- Jason has smoked before
        lucia = {},
    },
    -- Pause the mod's effects in cutscenes, black screens and character switches.
    pauseInCutscenes = true,
    -- Sleeping / skipping time: each game hour skipped counts as this many
    -- minutes for your body (blood clears, cravings grow, lungs heal).
    sleepMinutesPerHour = 15,

    -- Medical check-up at a hospital: walk up on foot and pay. The doctor
    -- treats the lungs and the heart (most of the damage, never below
    -- checkupLeavesAt) and, if you are hooked on something, detoxes you.
    checkup = true,
    checkupFrom = 15,            -- offered when lung or heart damage is above this
    checkupLeavesAt = 15,        -- lung / heart damage after the check-up (at most)
    checkupPrices = { { 40, 250 }, { 70, 800 }, { 101, 2000 } },  -- { up to this damage, price }, lungs and heart each
    detox = true,                -- also offered when you are hooked (dependence where craving starts)
    detoxPricePerPoint = 25,     -- $ per point of dependence (cocaine 60 = $1500)
    detoxHours = 6,              -- extra hours in there
    detoxLeavesBelow = 3,        -- dependence ends this far under where craving starts: one slip and it's back
    detoxToleranceKeep = 0.3,    -- tolerance left after detox (careful: the old dose hits much harder)
    introMessage = true,         -- one short line the very first time the mod runs
    -- Progress lives inside each story save (VISE 0.5.0+, Windows): a save
    -- where you never smoked has a clean body. Without that VISE feature it
    -- falls back to one progress for every save (scripts/.data). false = always that.
    perSaveProgress = true,
    checkupGamePrompt = true,    -- use the game's own "press Y" prompt when it can
    checkupHoldKey = "F",        -- otherwise: hold this key (or pad button) near the hospital
    checkupHoldPad = "Y",
    checkupHoldSec = 1.5,
    checkupRadius = 25,          -- metres from the hospital point
    checkupHours = 2,            -- the clock moves on while you are in there
    hospitals = {
        { -1100.2, 947.0, 6.6 },     -- Vice City Hospital
        { 986.1, 2153.1, 3.9 },      -- St. Vitus Medical
        { 1026.8, 2078.6, 3.2 },     -- St. Vitus Medical (second entrance)
    },
}

-- --------------------------------------------------------------- MODULES ----
local Data = require("substances_data")
local Core = require("substances_core")
local Lang = require("substances_lang")
local TestMode = require("substances_testmode")
local SaveFmt = require("substances_save")

local TAG = "[SubstancesOverhaul] "
local SAVE_NAME = "Substances Overhaul"   -- our blob in the game's story saves
local VERSION = "1.9.1"
local HAND_SHAKE = 0xEC6AA82D   -- JOAAT32("HAND_SHAKE"), verified in 1.0.2.1
local DRUNK_SHAKE = 0x38208C89  -- JOAAT32("DRUNK_SHAKE"), verified in 1.0.2.1
local FOCUS_SLOT = 0            -- Focus = special ability slot 0 (as vise-menu uses it)
local WALLET = 0x96F2DE61       -- PATHSET_PLAYER_CURRENCY (VISE cookbook)
local PROMPT_DEFINITION = 0x86466347 -- the game's plain "press" world prompt (1.0.2.1)
local NO_ENTITY = string.rep("\0", 16)
local MODEL_KEYS = {
    ["0xb7431d4f0c0a634f"] = "jason", -- vise-validate: model-hash
    ["0xa6b910d64a400959"] = "lucia", -- vise-validate: model-hash
}

-- Props the game puts in your hand, by model (from the VISE catalogue).
local ITEM_MODELS = {
    ["0xa1360bd78b054a34"] = "cocaine",   -- prop_am_coke_bag_01a -- vise-validate: model-hash
    ["0x700a7b9c80f38305"] = "cocaine",   -- prop_am_com_drugs_coke_bagged_01a -- vise-validate: model-hash
    ["0x016d1aeb8a3e48d9"] = "cocaine",   -- prop_am_com_drugs_coke_bagged_01b -- vise-validate: model-hash
    ["0x53f5c08b01e85891"] = "cocaine",   -- prop_am_com_drugs_coke_bagged_mymy_01a -- vise-validate: model-hash
    ["0x490cd0445d57c496"] = "cocaine",   -- prop_am_coke_mirror_01a -- vise-validate: model-hash
    ["0x954972cc61470de4"] = "joint",     -- prop_am_joint_01a -- vise-validate: model-hash
    ["0x53442208cade38bc"] = "cigarette", -- prop_am_cigarette_01a -- vise-validate: model-hash
    ["0x8d0d515e6493c977"] = "cigarette", -- prop_am_cigarette_01b -- vise-validate: model-hash
}

local NAT = {
    PLAYER_PED_ID = { "PLAYER::PLAYER_PED_ID", "->h" },
    GET_PLAYER_INDEX = { "PLAYER::GET_PLAYER_INDEX", "->i32" },
    IS_PLAYER_DEAD = { "PLAYER::IS_PLAYER_DEAD", "i32->b" },
    IS_PLAYER_FREE_AIMING = { "PLAYER::IS_PLAYER_FREE_AIMING", "i32->b" },
    GET_GAME_TIMER = { "MISC::GET_GAME_TIMER", "->i32" },
    GET_LANGUAGE = { "LOCALIZATION::GET_CURRENT_LANGUAGE", "->i32" },
    GET_ENTITY_HEALTH = { "ENTITY::GET_ENTITY_HEALTH", "h->i32" },
    SET_ENTITY_HEALTH = { "ENTITY::SET_ENTITY_HEALTH", "h,i32,u64,u64,b,b->" },
    FOCUS_ENABLED = { "0xA062B76B21937A68", "h,i32->b" },
    FOCUS_GET = { "0xCB46515410D66217", "h,i32->f32" },           -- points (20 full, 25 boosted)
    FOCUS_SET = { "0x74C5D2DAF356C98E", "h,i32,f32->" },          -- FRACTION 0..1 of the bar
    FOCUS_ACTIVE = { "PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b" },
    STAMINA_GET = { "PED::_GET_PED_STAMINA", "h->f32" },
    STAMINA_MAX = { "PED::_GET_PED_MAX_STAMINA", "h->f32" },
    -- The prop in your hand while using an item (slot 0) -> its model tells a bag from a joint.
    ITEM_PROP = { "TASK::_GET_ITEM_INTERACTION_PROP_ENTITY", "h,u32->h" },
    STAMINA_DEPLETION = { "PED::_SET_STAMINA_DEPLETION_MULTIPLIER", "h,f32->" },
    PLAY_PAIN = { "AUDIO::PLAY_PAIN", "h,i32,f32,b->" },
    -- What the player is using (to tell a cigarette from a joint). Undocumented.
    ITEM_HASH = { "ENTITY::_GET_INVENTORY_HASH_FROM_ENTITY", "h->i32" },
    IN_ITEM_INTERACTION = { "ENTITY::_IS_ENTITY_IN_ITEM_INTERACTION", "h->b" },
    ITEM_ID = { "TASK::GET_ITEM_INTERACTION_ITEM_ID", "h,b->u32" },  -- the item in use, 0 = none
    ITEM_PROP = { "TASK::_GET_ITEM_INTERACTION_PROP_ENTITY", "h,i32->h" }, -- the prop in hand (test log only)
    STAMINA_MAX = { "PED::_GET_PED_MAX_STAMINA", "h->f32" },
    STAMINA_RECHARGE = { "0xC5754B5BCBA36066", "h,f32->" },
    HEALTH_RECHARGE = { "0x57C5EAAF21E4E6F8", "h,f32->" },
    SHAKE = { "CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->" },
    SHAKE_AMP = { "CAMERA::SET_GAMEPLAY_CAM_SHAKE_AMPLITUDE", "f32->" },
    SHAKE_STOP = { "CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->" },
    DRUNK_SET = { "PED::_SET_PED_DRUNKNESS", "h,b,f32->" },
    DRUNK_RESET = { "PED::_RESET_PED_DRUNKNESS", "h->" },
    DRUNK_LEVEL = { "PED::_GET_PED_DRUNK_LEVEL", "h->f32" },
    DRUNK_IS = { "PED::_IS_PED_EFFECTIVELY_DRUNK", "h->b" },
    DRUNK_AUDIO = { "AUDIO::SET_PED_IS_DRUNK", "h,b->" },
    -- When to stay out of the way
    CUTSCENE = { "ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b" },
    FADED_OUT = { "CAMERA::IS_SCREEN_FADED_OUT", "->b" },
    SWITCHING = { "STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b" },
    -- Who and where
    ENTITY_MODEL = { "ENTITY::GET_ENTITY_MODEL", "h->u64" },
    ENTITY_COORDS = { "ENTITY::GET_ENTITY_COORDS", "h,b->v3" },
    IN_VEHICLE = { "PED::IS_PED_IN_ANY_VEHICLE", "h,b->b" },
    -- Time and money
    CLOCK_HOURS = { "CLOCK::GET_CLOCK_HOURS", "->i32" },
    CLOCK_MINUTES = { "CLOCK::GET_CLOCK_MINUTES", "->i32" },
    SET_CLOCK = { "CLOCK::SET_CLOCK_TIME", "i32,i32,i32,b->" },
    ADD_CASH = { "VISE::_ADD_CASH", "u32,i64->i64" },
    -- The game's world prompt
    PROMPT_REGISTER = { "PLAYER::_REGISTER_STANDALONE_INTERACTION", "i32,v3,h,v3,b,b,i32,b->i32" },
    PROMPT_TEXT = { "VISE::_SET_INTERACTION_PROMPT_TEXT", "i32,buf->" },
    PROMPT_GRANT = { "PLAYER::_GRANT_INTERACTION", "i32->" },
    PROMPT_DONE = { "PLAYER::_GET_HAS_INTERACTION_BEEN_COMPLETED", "i32->b" },
    PROMPT_VALID = { "PLAYER::IS_PLAYER_CONTROL_ON", "i32->b" },
    PROMPT_REMOVE = { "PLAYER::_UNREGISTER_STANDALONE_INTERACTION", "i32->" },
}

-- ------------------------------------------------------- SAFE NATIVE CALL ----
-- A native that keeps failing is switched off (logged once) so the mod never
-- spams errors or breaks the rest.
local natFails = {}
local natOff = {}

local function N(key, ...)
    if natOff[key] then return nil end
    local spec = NAT[key]
    local ok, a, b, c = pcall(vise.native.call, spec[1], spec[2], ...)
    if ok then
        natFails[key] = 0
        return a, b, c
    end
    natFails[key] = (natFails[key] or 0) + 1
    if natFails[key] >= 5 then
        natOff[key] = true
        vise.log(TAG .. "native disabled after 5 errors: " .. key .. " (" .. tostring(a) .. ")")
    end
    return nil
end

local NULL_U64 = "0x0000000000000000"

local function log(text)
    vise.log(TAG .. text)
end

local onceFlags = {}
local function logOnce(key, text)
    if not onceFlags[key] then
        onceFlags[key] = true
        log(text)
    end
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- ------------------------------------------------------------------ RNG ----
local rngState = 12345
local function rand()
    rngState = (rngState * 1103515245 + 12345) % 2147483648
    return rngState / 2147483648
end

-- ---------------------------------------------------------------- STATE ----
-- Loaded per character on the first tick (see loadCharacter).
local sim = Core.new(Data)

local tr = Lang.make("en")
local langResolved = false
local LANG_CHOICES = { "auto", "en", "es", "pt", "fr", "de", "it", "pl", "ru" }
local langChoice = vise.storage.get("language") or CONFIG.language -- the player's pick is saved
local langCurrent = "en"
local gameLangId = nil

local G = {
    ped = nil,
    pid = 0,
    lastTimer = nil,
    lastHealth = nil,
    lastFocus = nil,
    focusOk = false,
    focusActive = false,
    nowMs = 0,
    tLastSmoke = -1e9,
    session = nil,          -- cigarette being smoked (see trackPuffs)
    refundDebt = 0,         -- health still to give back (fractions)
    cigarettes = 0,         -- whole cigarettes finished this session of play
    tFocusRise = -1e9,
    -- what works in this game build (learned while playing)
    healthSetWorks = nil,   -- nil = unknown, true/false after the first try
    pendingHealthCheck = nil,
    focusMax = nil,         -- points in a full bar (measured)
    focusWritesOk = nil,    -- nil = not measured yet
    needCalibration = true,
    focusUse = { raw = 0, real = 0 },   -- Focus spent while active: game vs after our change
    drunkOurs = 0,
    drunkCheckAt = nil,
    drunkWorks = nil,
    shakeKind = nil,        -- "tremor" | "dizzy" | "cough" | nil
    shakeAmp = 0,
    applied = {},           -- last values sent to the game
    stage = "normal",
    saveTimer = 0,
    statusTimer = 0,
    msgCooldown = 0,
    debug = CONFIG.showDebugAtStart,
    frozen = false,
    preset = nil,           -- name of the last debug preset
    autotest = nil,         -- running automatic test
    hud = nil,              -- snapshot for the render thread
    bars = {},              -- HUD bar state per substance (see BAR_SPECS)
    meterSeen = {},         -- when each game bar last changed
    meterLast = {},
    peekUntil = -1e9,
    realMs = 0,             -- real time (the HUD runs on it, not on game time)
    realDt = 0,
    wheel = false,
    thcStage = "normal",
    lastSmoke = nil,        -- the last smoke session, so PAGEDOWN can relabel it
    simSec = 0,             -- seconds the body clock has run (for relabelling)
    jointPreset = 0,
    joints = 0,             -- whole joints finished this session of play
    soundProbe = nil,       -- running sound probe
    subtitle = nil,
    dead = false,
    interWorks = vise.storage.get("itemInteractionWorks") == "1",
    interFalseSeen = vise.storage.get("itemInteractionFalse") == "1",
    lastItemUseMs = -1e9,
    use = nil,              -- item being used right now (see trackItems)
    item = nil,             -- { id, kind } of that item, for the other detectors
    itemSignalSeen = false, -- the game has reported item use at least once
    learnedItems = vise.storage.get("learnedItems") or {},  -- [tostring(id)] = "cocaine" | ...
    lastStamMax = nil,
    boostWatchFrom = 0,     -- ignore boost changes right after loading / switching
    cokeStage = "normal",
    cokeMsgCooldown = 0,
    cokePreset = 0,
    sayLater = nil,         -- { text, at }
    sayQueue = {},          -- lines said one after the other (the doctor)
    heartMsgCooldown = 0,
    introAt = nil,          -- when to show the first-run line
    drainDebt = 0,          -- cocaine overdose health drain (fractions)
    char = nil,             -- "jason" | "lucia" | "player" (whose body sim is)
    paused = false,         -- cutscene / black screen / switch
    lastClock = nil,        -- game clock in minutes of the day
    checkupHold = 0,        -- seconds the hold key has been down
    checkupLock = false,    -- wait for the key to be let go
    checkupNear = nil,      -- index of the hospital in range
    checkupNearAt = -1e9,
    checkupRun = nil,       -- the visit (black screen, doctor)
    checkupOffer = nil,     -- what the HUD shows
    prompt = nil,           -- the game's own prompt { id, hospital, text }
    promptBroken = false,   -- the game prompt is not available: use our own
    fade = 0,               -- our black screen 0..1 (read by the HUD)
    saveMode = nil,         -- "save" (inside the story save) | "storage" (one for all) | nil = not known yet
    saveGen = nil,          -- the story save load we are on (VISE generation)
    bodies = {},            -- "save" mode: every character's body in this save
}

-- ------------------------------------------------------------ ITEM KINDS ----
-- Which items are joints: CONFIG.jointItems plus the ones the player taught
-- the mod with PAGEDOWN (saved). Ids are compared as unsigned 32-bit.
local function itemKey(item)
    if type(item) ~= "number" then return nil end
    if item < 0 then item = item + 4294967296 end
    if item == 0 then return nil end
    return string.format("%08X", item % 4294967296)
end

local learnedJoints = {}
do
    local saved = vise.storage.get("jointItems")
    if type(saved) == "table" then
        for k, v in pairs(saved) do
            if type(v) == "string" then learnedJoints[v] = true
            elseif type(k) == "string" and v then learnedJoints[k] = true end
        end
    end
end

local function jointIdsText()
    local list = {}
    for k in pairs(learnedJoints) do table.insert(list, k) end
    table.sort(list)
    return #list > 0 and table.concat(list, ", ") or "none learned yet"
end

local function saveLearnedJoints()
    local list = {}
    for k in pairs(learnedJoints) do table.insert(list, k) end
    table.sort(list)
    vise.storage.set("jointItems", list)
end

local function isJointItem(item)
    local key = itemKey(item)
    if not key then return false end
    if learnedJoints[key] then return true end
    for _, id in ipairs(CONFIG.jointItems) do
        if itemKey(id) == key then return true end
    end
    return false
end

-- What the player is smoking: "joint" or "cigarette". A shared item tracker
-- (G.item, if another part of the mod fills it) wins over our own list.
local function smokeProduct(item)
    if type(G.item) == "table" then
        if G.item.kind == "joint" then return "joint" end
        if G.item.kind == "cigarette" then return "cigarette" end
    end
    if isJointItem(item) then return "joint" end
    return "cigarette"
end

local PRODUCT_SUB = { cigarette = "nicotine", joint = "thc" }

-- ----------------------------------------------------------- CHARACTERS ----
-- Jason and Lucia each have their own body: tolerance, habit, lungs.
local function modelKey(model)
    if type(model) == "string" then
        local hex = string.lower(model)
        if string.sub(hex, 1, 2) == "0x" then
            hex = "0x" .. string.rep("0", 18 - #hex) .. string.sub(hex, 3)
        end
        return MODEL_KEYS[hex] or "player"
    elseif type(model) == "number" then
        -- An old host might give a (rounded) number.
        local v = model < 0 and model + 2 ^ 64 or model
        for hex, key in pairs(MODEL_KEYS) do
            local h = tonumber(hex)
            if h and math.abs(h - v) <= h * 1e-12 then return key end
        end
    end
    return "player"
end

-- Where bodies are kept: inside the story save the player loaded, or (no
-- VISE support) in scripts/.data, one for every save.
local function fetchBody(key)
    if G.saveMode == "save" then return G.bodies[key] end
    return vise.storage.get("state_" .. key)
end

local function writeSave()
    local text = SaveFmt.encode(G.bodies)
    local ok, done, why = pcall(vise.gameui.save_set, SAVE_NAME, G.saveGen, text)
    if not ok or done ~= true then
        logOnce("saveset:" .. tostring(G.saveGen) .. tostring(why or done),
            "could not write the progress into the story save (" .. tostring(why or done) .. "), keeping it for later")
    end
end

local function saveCharacter()
    if not G.char or G.autotest then return end
    if G.saveMode == "save" then
        G.bodies[G.char] = Core.serialize(sim)
        writeSave()
    else
        vise.storage.set("state_" .. G.char, Core.serialize(sim))
    end
end

local function freshCharacter(key)
    sim = Core.new(Data)
    local start = CONFIG.characterStart[key]
    if start and next(start) then
        Core.debugSet(sim, "nicotine", start)
    end
end

local function loadCharacter(key)
    local saved = fetchBody(key)
    if saved then
        sim = Core.new(Data)
        Core.load(sim, saved)
        log("character " .. key .. ": progress loaded")
    else
        local legacy = G.saveMode ~= "save" and vise.storage.get("state")
        if legacy and not vise.storage.get("state_migrated") then
            -- Before v1.6 there was one body for everybody: it goes to whoever plays first.
            sim = Core.new(Data)
            Core.load(sim, legacy)
            vise.storage.set("state_migrated", "1")
            log("character " .. key .. ": took over the progress from before v1.6")
        else
            freshCharacter(key)
            log("character " .. key .. ": new body (tolerance "
                .. string.format("%.0f", sim.subs.nicotine.tolerance) .. ")")
        end
    end
    G.char = key
    G.stage = Core.status(sim, "nicotine").stage
    G.thcStage = Core.status(sim, "thc").stage
    G.bars = {}
    G.lastSmoke = nil
    saveCharacter()
end

-- Which story save are we in? Called every tick before anything else. When
-- the player loads another save, every body comes from that save (or starts
-- clean if the save has none of ours).
local function pollStorySave()
    if G.saveMode == "storage" then return end
    local api = vise.gameui
    if not CONFIG.perSaveProgress or not (api and api.save_get and api.save_set) then
        G.saveMode = "storage"
        log("progress: one for every save (" .. (CONFIG.perSaveProgress and "this VISE cannot write into story saves"
            or "perSaveProgress = false") .. ")")
        return
    end
    local ok, gen, payload, why = pcall(api.save_get, SAVE_NAME)
    if not ok or type(gen) ~= "number" then
        G.saveMode = "storage"
        log("progress: one for every save (story saves not available: " .. tostring(ok and payload or gen) .. ")")
        return
    end
    if gen == G.saveGen then return end
    local first = G.saveGen == nil
    G.saveGen = gen
    if why == "not_read" then
        -- VISE could not read this save: keep the bodies we have, the save keeps its own.
        log("story save " .. gen .. ": could not read our data, keeping the current progress")
        if first then G.saveMode = "save" end
        return
    end
    G.saveMode = "save"
    local bodies = payload and SaveFmt.decode(payload) or nil
    G.bodies = bodies or {}
    local n = 0
    for _ in pairs(G.bodies) do n = n + 1 end
    if bodies then
        log("story save " .. gen .. ": progress loaded from the save (" .. n .. " character(s))")
    else
        log("story save " .. gen .. ": no Substances Overhaul data in this save, clean bodies"
            .. (payload and " (unknown data ignored)" or ""))
    end
    if G.autotest then
        G.autotest = nil   -- the loaded save wins over whatever the test had saved
        log("AUTOTEST stopped: a story save was loaded")
    end
    -- A load is not a night's sleep, and nothing from the old save carries over.
    G.lastClock = nil
    G.session, G.lastSmoke = nil, nil
    G.use, G.item = nil, nil
    G.refundDebt, G.drainDebt = 0, 0
    G.sayQueue, G.sayLater = {}, nil
    if G.char then
        local key = G.char
        G.char = nil
        loadCharacter(key)
        G.cokeStage = Core.status(sim, "cocaine").stage
    end
end

-- ------------------------------------------------------------- MESSAGES ----
local function say(text, secs)
    log(text)
    if not CONFIG.messages then return end
    secs = secs or CONFIG.subtitleSec
    if CONFIG.messageStyle == "subtitle" then
        G.subtitle = { text = text, untilMs = G.nowMs + secs * 1000 }
    elseif vise.gameui and vise.gameui.available and vise.gameui.available() then
        pcall(vise.gameui.notice, "tip", nil, text, nil, secs)
    end
end

-- Lines that follow each other (each one stays CONFIG.subtitleSec + 0.5 s).
local function sayInOrder(lines)
    local at = G.nowMs
    for _, text in ipairs(lines) do
        table.insert(G.sayQueue, { text = text, at = at })
        at = at + (CONFIG.subtitleSec + 0.5) * 1000
    end
end

local function pick(list)
    if type(list) ~= "table" then return tostring(list) end
    return list[1 + math.floor(rand() * #list)]
end

local function resolveLanguage()
    if langResolved then return end
    langResolved = true
    gameLangId = N("GET_LANGUAGE")
    local lang = langChoice
    if lang == "auto" then
        lang = Lang.fromGameId(gameLangId) or "en"
        log("game language id " .. tostring(gameLangId) .. " -> " .. lang
            .. (Lang.fromGameId(gameLangId) and "" or " (unknown id, using English; pick yours in the debug panel)"))
    else
        log("language " .. lang .. " (chosen by the player; game id " .. tostring(gameLangId) .. ")")
    end
    langCurrent = lang
    tr = Lang.make(lang)
end

local function nextLanguage()
    local idx = 1
    for i, l in ipairs(LANG_CHOICES) do
        if l == langChoice then idx = i end
    end
    langChoice = LANG_CHOICES[idx % #LANG_CHOICES + 1]
    vise.storage.set("language", langChoice)
    langResolved = false
    resolveLanguage()
end

-- --------------------------------------------------------------- HEALTH ----
local function giveHealth(ped, amount)
    if amount <= 0 or G.healthSetWorks == false then return end
    local hp = N("GET_ENTITY_HEALTH", ped)
    if not hp then return end
    N("SET_ENTITY_HEALTH", ped, hp + amount, NULL_U64, NULL_U64, false, false)
    if G.healthSetWorks == nil then
        G.pendingHealthCheck = { expect = hp + amount, at = G.nowMs }
    end
    G.lastHealth = hp + amount
end

-- ---------------------------------------------------------------- FOCUS ----
-- The game's "set meter" call takes a FRACTION of the bar (1.0 = full), while
-- the "get meter" call returns points (20 full, 25 with boost). So we measure
-- how many points a full bar has, then write fractions.
local function readFocus(ped)
    return N("FOCUS_GET", ped, FOCUS_SLOT)
end

local function calibrateFocus(ped, cur)
    G.needCalibration = false
    N("FOCUS_SET", ped, FOCUS_SLOT, 1.0)
    local full = readFocus(ped)
    if full and cur >= 15 and math.abs(full - cur) < 0.01 then
        -- The bar was already full: we can't tell yet. Try again when it isn't.
        G.needCalibration = true
        return
    end
    if not full or full <= cur + 0.01 then
        G.focusWritesOk = false
        log(string.format("Focus calibration: writing does NOT work (before %.2f, after set 1.0: %s)",
            cur, tostring(full)))
        return
    end
    G.focusMax = full
    N("FOCUS_SET", ped, FOCUS_SLOT, clamp(cur / full, 0, 1))
    local back = readFocus(ped) or -1
    G.focusWritesOk = math.abs(back - cur) <= 0.3
    log(string.format("Focus calibration: full bar = %.2f, restore %.2f -> read %.2f, writes %s",
        full, cur, back, G.focusWritesOk and "OK" or "NOT OK"))
end

-- Writes Focus in points. If the read-back is off (the bar changed size, for
-- example when the game's boost turns on or off), it re-measures and retries.
local function setFocus(ped, points)
    if not G.focusWritesOk or not G.focusMax then return nil end
    local frac = clamp(points / G.focusMax, 0, 1)
    N("FOCUS_SET", ped, FOCUS_SLOT, frac)
    local back = readFocus(ped)
    if back and frac > 0.05 and math.abs(back - points) > 0.15 then
        local newMax = back / frac
        if newMax > 5 and newMax < 100 then
            log(string.format("Focus bar size changed: %.2f -> %.2f", G.focusMax, newMax))
            G.focusMax = newMax
            N("FOCUS_SET", ped, FOCUS_SLOT, clamp(points / newMax, 0, 1))
            back = readFocus(ped)
        end
    end
    return back
end

-- ---------------------------------------------------------------- SMOKE ----
-- Message keys: the cigarette uses the plain ones ("buzz", "craving"...),
-- the joint the same names with "joint_" in front.
local function msgKey(sub, key)
    if sub == "thc" then return "joint_" .. key end
    return key
end

local function smokeMessage(product, beforeStage, effectiveness)
    local sub = PRODUCT_SUB[product] or "nicotine"
    local st = Core.status(sim, sub)
    if st.stage == "overdose" then
        say(pick(tr(msgKey(sub, "overdose"))))
    elseif beforeStage == "withdrawal" or beforeStage == "craving" then
        say(pick(tr(msgKey(sub, "relief"))))
    elseif effectiveness < 0.55 then
        say(pick(tr(msgKey(sub, "buzzWeak"))))
    else
        say(pick(tr(msgKey(sub, "buzz"))))
    end
    G.msgCooldown = 20
end

-- A short camera kick that wins over the other shakes for a moment.
local function jolt(amp, ms)
    if G.shakeKind then
        N("SHAKE_STOP", false)
    end
    N("SHAKE", HAND_SHAKE, amp)
    G.shakeKind = "cough"
    G.shakeAmp = amp
    vise.timer.after(ms, function()
        if G.shakeKind == "cough" then
            N("SHAKE_STOP", false)
            G.shakeKind = nil
            G.shakeAmp = 0
        end
    end)
end

-- A short cough with the camera kick (lungs, or a joint you are not used to).
local function cough(ped)
    log("cough")
    if #CONFIG.coughSounds > 0 then N("PLAY_PAIN", ped, pick(CONFIG.coughSounds), 1.0, false) end
    jolt(CONFIG.coughShakeAmplitude, 700)
end

-- A damaged heart: a stab in the chest. Takes a few health points (never
-- below cocaineOverdoseMinHealth) and returns the new health.
local function chestPain(ped, health)
    local loss = Data.heart.painHealth
    local after = math.max(math.min(health, CONFIG.cocaineOverdoseMinHealth), health - loss)
    log(string.format("chest pain (heart %.0f): health %s -> %s", sim.heart, tostring(health), tostring(after)))
    if after < health then
        N("SET_ENTITY_HEALTH", ped, after, NULL_U64, NULL_U64, false, false)
    end
    if #CONFIG.chestPainSounds > 0 then N("PLAY_PAIN", ped, pick(CONFIG.chestPainSounds), 1.0, false) end
    jolt(CONFIG.chestPainShakeAmplitude, 1200)
    if G.heartMsgCooldown <= 0 then
        say(pick(tr("heart_pain")))
        G.heartMsgCooldown = 90
    end
    return after
end

-- Is the player using an inventory item right now? true / false, or nil
-- when the game gives no usable answer.
local function usingItem(ped)
    local id = N("ITEM_ID", ped, false)
    local inter = N("IN_ITEM_INTERACTION", ped)
    if (type(id) == "number" and id ~= 0) or inter == true then return true, id, inter end
    if id == 0 or inter == false then return false, id, inter end
    return nil, id, inter
end

-- HOME / PAGEUP: a whole "test" cigarette or joint at once.
local function onSmoke(source, product)
    product = product or "cigarette"
    local sub = PRODUCT_SUB[product]
    local before = Core.status(sim, sub)
    local r = Core.use(sim, product)
    G.tLastSmoke = G.nowMs
    if product == "joint" then G.joints = G.joints + 1 else G.cigarettes = G.cigarettes + 1 end
    log(string.format("%s (%s): effect %.0f%%, %s %.0f -> %.0f", product,
        source, r.effectiveness * 100, sub, before.level, Core.status(sim, sub).level))
    smokeMessage(product, before.stage, r.effectiveness)
    vise.events.emit("substances:used", { product = product, effectiveness = r.effectiveness })
end

local function puffsPer(product)
    return product == "joint" and CONFIG.puffsPerJoint or CONFIG.puffsPerCigarette
end

-- The game's cigarette or joint: every puff costs 3 health. Each puff is 1/9
-- of it: its dose, kick, tolerance, dependence and lung damage count right
-- away, and most of its health comes back. The game raises Focus when you
-- finish it: that is when we say something.
local function applyPuffs(ped, S, n, drops)
    Core.use(sim, S.product, n / puffsPer(S.product))
    S.applied = S.applied + n
    G.tLastSmoke = G.nowMs
    -- give back most of the health, carrying the fractions over
    G.refundDebt = G.refundDebt + drops * CONFIG.vanillaHealthRefund
    local give = math.floor(G.refundDebt)
    if give > 0 then
        G.refundDebt = G.refundDebt - give
        giveHealth(ped, give)
    end
    -- Not used to weed: a puff can make you cough.
    if S.product == "joint" and sim.subs.thc.tolerance < CONFIG.jointCoughBelowTolerance
        and G.shakeKind ~= "cough" and rand() < CONFIG.jointCoughChance then
        cough(ped)
    end
end

local function onPuff(ped, drop)
    local item = N("ITEM_HASH", ped)
    local using, itemId, inter = usingItem(ped)
    -- the drop can land just after the game ends the puff: a recent "on" counts
    if using ~= nil and G.realMs - G.lastItemUseMs <= CONFIG.itemUseGraceMs then using = true end
    local known = G.item and G.item.kind
    if known and known ~= "cigarette" then
        log(string.format("health -%d ignored: using %s, not a cigarette (item id %s)", drop, known, tostring(G.item.id)))
        return
    end
    -- What is being smoked: the item in use, else the inventory hash.
    if type(itemId) == "number" and itemId ~= 0 then item = itemId end
    if (item == nil or item == 0) and type(G.item) == "table" then item = G.item.id end
    for _, id in ipairs(CONFIG.ignoreItems) do
        if id == item then
            log(string.format("puff ignored: item %s is not a cigarette", tostring(item)))
            G.refundDebt = 0
            return
        end
    end
    -- The game says whether you are using an item. Once we have seen that
    -- signal go off while idle (so it is not stuck on), it decides: with it
    -- the puff counts at once, without it it is not a puff.
    local reliable = G.interFalseSeen and using ~= nil
    if reliable and not using then
        log(string.format("health -%d ignored: not using an item", drop))
        return
    end
    if not reliable and N("IN_VEHICLE", ped, false) == true then
        log(string.format("health -%d ignored: in a vehicle", drop))
        return
    end
    local S = G.session
    if S and G.nowMs - S.lastPuff < CONFIG.puffMinGapMs then
        log(string.format("health -%d ignored: too soon after the last one", drop))
        return
    end
    if not S then
        local product = smokeProduct(item)
        local before = Core.status(sim, PRODUCT_SUB[product])
        S = { start = G.nowMs, puffs = 0, lastPuff = G.nowMs, startStage = before.stage,
            effectiveness = before.effectiveness, confirmed = reliable == true, pendingDrops = 0,
            allInter = true, product = product, item = item, applied = 0,
            snap = Core.serialize(sim), snapSim = G.simSec }
        G.session = S
    end
    if S.item == nil and item ~= nil then S.item = item end
    S.puffs = S.puffs + 1
    S.lastPuff = G.nowMs
    if not using then S.allInter = false end
    if reliable and using then S.confirmed = true end
    if not S.confirmed then
        S.pendingDrops = S.pendingDrops + drop
        if S.puffs < CONFIG.puffsToConfirm then
            log(string.format("possible puff %d (-%d health), waiting for more, item %s, using item %s",
                S.puffs, drop, tostring(item), tostring(inter)))
            return
        end
        -- Decide what it is now that it is real (the item tracker may know by now).
        local product = smokeProduct(S.item)
        if product ~= S.product then
            local before = Core.status(sim, PRODUCT_SUB[product])
            S.product, S.startStage, S.effectiveness = product, before.stage, before.effectiveness
        end
        S.confirmed = true
        applyPuffs(ped, S, S.puffs, S.pendingDrops)
        log(string.format("smoking confirmed after %d puffs: %s (item %s)", S.puffs, S.product, tostring(S.item)))
    else
        applyPuffs(ped, S, 1, drop)
    end
    G.lastSmoke = S
    local st = Core.status(sim, PRODUCT_SUB[S.product])
    log(string.format("puff %d (-%d health): %s, level %.0f, kick %.0f (needs %.0f), stage %s, item %s (%s), item id %s, using item %s",
        S.puffs, drop, S.product, st.level, st.rush, st.kickNeeded, st.stage, tostring(item),
        tostring(itemKey(item)), tostring(itemId), tostring(inter)))
end

local function finishCigarette(S, how)
    G.session = nil
    if S.allInter and not G.interWorks then
        G.interWorks = true
        vise.storage.set("itemInteractionWorks", "1")
        log("the game reports item use during puffs (confirmed on a whole cigarette)")
    end
    S.finishedAt = G.nowMs
    if S.product == "joint" then G.joints = G.joints + 1 else G.cigarettes = G.cigarettes + 1 end
    log(string.format("%s finished (%s): %d puffs, item %s (%s)", S.product, how, S.puffs,
        tostring(S.item), tostring(itemKey(S.item))))
    smokeMessage(S.product, S.startStage, S.effectiveness)
    vise.events.emit("substances:used", { product = S.product, effectiveness = S.effectiveness })
end

-- PAGEDOWN: the last smoke was the other thing. Puts the body back to how
-- it was before that smoke, counts it as the right product, replays the time
-- since, and remembers the item for next time.
local function relabelLastSmoke()
    local S = G.session or G.lastSmoke
    if not S or not S.confirmed then
        log("relabel: nothing smoked recently")
        say(tr("joint_nothingToFix"))
        return
    end
    if G.simSec - S.snapSim > CONFIG.relabelWithinMin * 60 then
        log("relabel: the last smoke was too long ago")
        say(tr("joint_nothingToFix"))
        return
    end
    local to = S.product == "joint" and "cigarette" or "joint"
    local elapsed = G.simSec - S.snapSim
    local lungs, minSince = sim.lungs, sim.minSinceSmoke
    sim = Core.new(Data)
    Core.load(sim, S.snap)
    S.product = to
    Core.use(sim, to, S.applied / puffsPer(to))
    Core.update(sim, elapsed)
    -- lung healing since then is not worth replaying exactly; keep the
    -- current value minus the old product's share plus the new one's
    local dl = (Data.products[to].lungDamage or 0) - (Data.products[to == "joint" and "cigarette" or "joint"].lungDamage or 0)
    sim.lungs = clamp(lungs + dl * S.applied / puffsPer(to), 0, 100)
    sim.minSinceSmoke = minSince
    if S.finishedAt then
        if to == "joint" then
            G.cigarettes, G.joints = math.max(0, G.cigarettes - 1), G.joints + 1
        else
            G.joints, G.cigarettes = math.max(0, G.joints - 1), G.cigarettes + 1
        end
    end
    local key = itemKey(S.item)
    if key then
        if to == "joint" then learnedJoints[key] = true else learnedJoints[key] = nil end
        saveLearnedJoints()
    end
    log(string.format("relabel: last smoke (%d puffs, item %s) is now a %s; %s",
        S.applied, tostring(S.item), to,
        key and ("item " .. key .. (to == "joint" and " learned as a joint" or " is a cigarette again"))
            or "the game gave no item id, so it can't be told apart automatically"))
    say(tr(to == "joint" and "joint_marked" or "joint_unmarked"))
    G.stage = Core.status(sim, "nicotine").stage
    G.thcStage = Core.status(sim, "thc").stage
    saveCharacter()
end

-- Called every tick with the current health.
local function trackPuffs(ped, health)
    -- Item-use signal, every tick: when it was last on, and whether it ever
    -- goes off (if it is stuck on, it tells us nothing).
    local using = usingItem(ped)
    if using then
        G.lastItemUseMs = G.realMs
    elseif using == false and not G.interFalseSeen and not G.session then
        G.interFalseSeen = true
        vise.storage.set("itemInteractionFalse", "1")
        log("item-use signal works (off while idle): every puff will count on its own")
    end
    if not health or not G.lastHealth then return end
    local drop = G.lastHealth - health
    if drop >= CONFIG.puffDropMin and drop <= CONFIG.puffDropMax then
        onPuff(ped, drop)
    end
    local S = G.session
    if not S then return end
    if not S.confirmed then
        if G.nowMs - S.lastPuff >= CONFIG.puffConfirmGapMs then
            log(string.format("not a cigarette: %d health drop(s) on their own, nothing counted", S.puffs))
            G.session = nil
        end
        return
    end
    if G.tFocusRise > S.lastPuff and S.puffs >= 2 then
        finishCigarette(S, "game")
    elseif S.puffs >= CONFIG.puffsPerCigarette and G.nowMs - S.lastPuff >= 8000 then
        finishCigarette(S, "all puffs")
    elseif G.nowMs - S.lastPuff >= CONFIG.cigaretteIdleMs then
        -- No Focus rise (for example the bar was already full): most of a
        -- cigarette still counts as one.
        if S.puffs >= CONFIG.puffsPerCigarette - 3 then
            finishCigarette(S, "idle")
        else
            log(string.format("cigarette left unfinished after %d puffs", S.puffs))
            G.session = nil
        end
    end
end

-- -------------------------------------------------------------- COCAINE ----
local function cocaineUse(source, why)
    local before = Core.status(sim, "cocaine")
    local r = Core.use(sim, "cocaine_bag")
    local st = Core.status(sim, "cocaine")
    log(string.format("cocaine bag (%s%s): effect %.0f%%, cocaine %.0f -> %.0f, dependence +%.1f -> %.0f, tolerance %.0f, stage %s",
        source, why and (", " .. why) or "", r.effectiveness * 100, before.level, st.level,
        r.dependenceGain, st.dependence, st.tolerance, st.stage))
    if st.stage == "overdose" then
        say(pick(tr("coke_overdose")))
    elseif before.stage == "withdrawal" or before.stage == "craving" or before.stage == "crash" then
        say(pick(tr("coke_relief")))
    elseif r.effectiveness < 0.55 then
        say(pick(tr("coke_buzzWeak")))
    else
        say(pick(tr("coke_buzz")))
    end
    G.cokeMsgCooldown = 20
    G.cokeStage = st.stage
    -- A big jump in dependence is something you feel a little later.
    if r.dependenceGain >= (Data.substances.cocaine.dependenceBigRoll or 1e9) then
        G.sayLater = { text = pick(tr("coke_hooked")), at = G.nowMs + 8000 }
    end
    vise.events.emit("substances:used", { product = "cocaine_bag", effectiveness = r.effectiveness })
end

-- ---------------------------------------------------------------- ITEMS ----
-- Every inventory item the player uses is followed from start to end and
-- logged with what it did, so a single vise.log tells which id is which.
local function modelKind(model)
    if type(model) == "string" then
        local hex = string.lower(model)
        if string.sub(hex, 1, 2) == "0x" then
            hex = "0x" .. string.rep("0", 18 - #hex) .. string.sub(hex, 3)
        end
        return ITEM_MODELS[hex]
    elseif type(model) == "number" then
        local v = model < 0 and model + 2 ^ 64 or model
        for hex, kind in pairs(ITEM_MODELS) do
            local h = tonumber(hex)
            if h and math.abs(h - v) <= h * 1e-12 then return kind end
        end
    end
    return nil
end

local function inList(list, id)
    for _, v in ipairs(list) do
        if v == id then return true end
    end
    return false
end

local function itemKind(id)
    if type(id) ~= "number" or id == 0 then return nil end
    if inList(CONFIG.cocaineItems, id) then return "cocaine" end
    return G.learnedItems[tostring(id)]
end

local function learnItem(id, kind, why)
    if type(id) ~= "number" or id == 0 or not CONFIG.cocaineLearn then return end
    if G.learnedItems[tostring(id)] == kind then return end
    G.learnedItems[tostring(id)] = kind
    vise.storage.set("learnedItems", G.learnedItems)
    log(string.format("learned: item id %s is %s (%s)", tostring(id), kind, why))
end

local function fmt1(v) return type(v) == "number" and string.format("%.1f", v) or "-" end

local function finishUse(U)
    G.use, G.item = nil, nil
    local dur = (U.lastOn - U.start) / 1000
    local smoked = G.tLastSmoke >= U.start
    local focusRise = G.tFocusRise >= U.start
    local kind, why = U.modelKind, U.modelKind and "prop model" or nil
    if not kind and itemKind(U.id) then kind, why = itemKind(U.id), "known item id" end
    if not kind and U.boost and not smoked and not focusRise then kind, why = "cocaine", "stamina boost, no puffs" end
    if kind == "cocaine" and inList(CONFIG.notCocaineItems, U.id) then kind, why = nil, "listed in notCocaineItems" end
    log(string.format("ITEM used: id %s, prop %s, %.1f s, health %s -> %s, stamina %s -> %s, max stamina %s -> %s, Focus %s -> %s, puffs %s, Focus rise %s, boost %s => %s (%s)",
        tostring(U.id), tostring(U.model), dur, tostring(U.health0), tostring(U.health1),
        fmt1(U.stam0), fmt1(U.stamPeak), fmt1(U.max0), fmt1(U.maxPeak), fmt1(U.focus0), fmt1(U.focus1),
        smoked and "yes" or "no", focusRise and "yes" or "no", U.boost and "yes" or "no",
        tostring(kind or "unknown"), tostring(why or "-")))
    if U.modelKind then learnItem(U.id, U.modelKind, "prop model") end
    if kind ~= "cocaine" then return end
    if dur * 1000 < CONFIG.itemMinUseMs and not U.boost then
        log("cocaine use too short, cancelled: not counted")
        return
    end
    if why ~= "known item id" then learnItem(U.id, "cocaine", why) end
    -- a stray health drop during the bag is not the start of a cigarette
    local S = G.session
    if S and not S.confirmed and S.start >= U.start - 500 then
        log("dropped a possible cigarette that started during the bag")
        G.session = nil
    end
    cocaineUse("game", why)
end

-- Called every tick with the current readings.
local function trackItems(ped, health, focus)
    local using, id = usingItem(ped)
    local stam, stamMax = N("STAMINA_GET", ped), N("STAMINA_MAX", ped)
    local U = G.use
    if using then
        G.itemSignalSeen = true
        if not U then
            U = { start = G.nowMs, lastOn = G.nowMs, health0 = health, stam0 = stam,
                max0 = stamMax or G.lastStamMax, focus0 = focus, stamPeak = stam, maxPeak = stamMax }
            G.use = U
            log(string.format("item use started: id %s, stamina %s / %s", tostring(id), fmt1(stam), fmt1(stamMax)))
        end
        U.lastOn = G.nowMs
        U.ending = nil
        if type(id) == "number" and id ~= 0 then U.id = id end
        if not U.model and G.nowMs >= (U.propAt or 0) then
            U.propAt = G.nowMs + 250
            local prop = N("ITEM_PROP", ped, 0)
            if prop and prop ~= NO_ENTITY and vise.native.handle_valid(prop) then
                U.model = N("ENTITY_MODEL", prop)
                U.modelKind = modelKind(U.model)
            end
        end
        G.item = { id = U.id, kind = U.modelKind or itemKind(U.id) }
    elseif U and not U.ending and G.nowMs - U.lastOn >= 300 then
        U.ending = G.nowMs   -- wait a moment for the effect to land
    end
    if U then
        U.health1, U.focus1 = health, focus
        if stam and (not U.stamPeak or stam > U.stamPeak) then U.stamPeak = stam end
        if stamMax and (not U.maxPeak or stamMax > U.maxPeak) then U.maxPeak = stamMax end
        if U.max0 and ((stamMax and stamMax >= U.max0 + CONFIG.boostJump)
            or (stam and stam > U.max0 + CONFIG.boostJump)) then
            U.boost = true
        end
        if U.ending and G.nowMs - U.ending >= CONFIG.itemSettleMs then finishUse(U) end
    end
    -- The game's stamina boost turning on outside an item use.
    local last = G.lastStamMax
    if stamMax then G.lastStamMax = stamMax end
    if stamMax and last and stamMax - last >= CONFIG.boostJump and not G.use then
        if CONFIG.cocaineDetectByBoost and not G.itemSignalSeen and not G.interWorks
            and G.realMs >= G.boostWatchFrom and not G.session and G.nowMs - G.tLastSmoke > 20000 then
            cocaineUse("game", string.format("stamina boost %.1f -> %.1f, no item signal in this build", last, stamMax))
        else
            log(string.format("stamina boost on (max %.1f -> %.1f) outside an item use: not counted", last, stamMax))
        end
    end
end

-- ------------------------------------------------------------- APPLY FX ----
local function setIfChanged(key, value, eps, fn)
    local last = G.applied[key]
    if last == nil or math.abs(last - value) > eps then
        fn(value)
        G.applied[key] = value
    end
end

local function stopShake()
    if G.shakeKind then
        N("SHAKE_STOP", false)
        G.shakeKind = nil
        G.shakeAmp = 0
    end
end

local function applyShake(kind, hash, amp)
    if amp <= 0.02 then
        if G.shakeKind == kind then stopShake() end
        return
    end
    if G.shakeKind ~= kind then
        stopShake()
        N("SHAKE", hash, amp)
        G.shakeKind = kind
        G.shakeAmp = amp
        G.applied.shakeAmp = amp
    else
        setIfChanged("shakeAmp", amp, 0.05, function(v)
            N("SHAKE_AMP", v)
            G.shakeAmp = v
        end)
    end
end

-- Drunk walk (overdose). Strength 0..1.
local function applyDrunk(ped, level)
    if level < 0.05 then level = 0 end
    if math.abs(level - G.drunkOurs) < 0.1 and not (level == 0 and G.drunkOurs > 0) then return end
    if level > 0 then
        N("DRUNK_SET", ped, true, level)
        if G.drunkOurs == 0 then
            N("DRUNK_AUDIO", ped, true)
            log(string.format("drunk walk ON (%.2f)", level))
            G.drunkCheckAt = G.nowMs + 500
        end
    else
        N("DRUNK_SET", ped, false, 0.0)
        N("DRUNK_RESET", ped)
        N("DRUNK_AUDIO", ped, false)
        log("drunk walk OFF")
    end
    G.drunkOurs = level
end

local function checkDrunk(ped)
    if not G.drunkCheckAt or G.nowMs < G.drunkCheckAt then return end
    G.drunkCheckAt = nil
    local lvl = N("DRUNK_LEVEL", ped)
    local is = N("DRUNK_IS", ped)
    G.drunkWorks = (is == true) or (type(lvl) == "number" and lvl > 0.01)
    log(string.format("drunk walk check: game drunk level %s, effectively drunk %s -> %s",
        tostring(lvl), tostring(is), G.drunkWorks and "works" or "no sign it works"))
end

local function restoreAll()
    stopShake()
    if G.ped then
        if G.drunkOurs > 0 then
            N("DRUNK_SET", G.ped, false, 0.0)
            N("DRUNK_RESET", G.ped)
            N("DRUNK_AUDIO", G.ped, false)
        end
        N("STAMINA_RECHARGE", G.ped, 1.0)
        N("STAMINA_DEPLETION", G.ped, 1.0)
        N("HEALTH_RECHARGE", G.ped, 1.0)
    end
    G.drunkOurs = 0
    G.applied = {}
end

local function verifyHealthWrite(health)
    local hc = G.pendingHealthCheck
    if hc and G.nowMs - hc.at >= 100 then
        G.healthSetWorks = health ~= nil and health >= hc.expect - 1
        log("health refund " .. (G.healthSetWorks and "works" or "does NOT work in this build"))
        G.pendingHealthCheck = nil
    end
end

-- ------------------------------------------------------------- HUD SYNC ----
-- The game's dynamic HUD shows a bar for a few seconds when its value changes,
-- and all of them when you press down. We mimic that to know how many rows are
-- on screen, so the nicotine bar always sits under the last one.
local function peekPressed()
    local inp = vise.input
    if inp.just_pressed(CONFIG.hudPeekKey) then return true end
    if inp.pad_just_pressed then
        local ok, v = pcall(inp.pad_just_pressed, CONFIG.hudPeekPad)
        if ok and v then return true end
    end
    return false
end

local function wheelOpen()
    local inp = vise.input
    if inp.is_down(CONFIG.hudWheelKey) then return true end
    if inp.pad_is_down then
        local ok, v = pcall(inp.pad_is_down, CONFIG.hudWheelPad)
        if ok and v then return true end
    end
    return false
end

local function trackMeter(name, value, eps)
    if value == nil then return end
    local last = G.meterLast[name]
    if last ~= nil and math.abs(value - last) > eps then
        G.meterSeen[name] = G.realMs
    end
    G.meterLast[name] = value
end

local function meterVisible(name)
    if CONFIG.hudMode == "always" then return true end
    if G.wheel or G.realMs < G.peekUntil then return true end
    if CONFIG.hudMode == "never" then return false end
    return G.realMs - (G.meterSeen[name] or -1e9) < CONFIG.hudMeterShowSec * 1000
end

local function hudRows()
    local n = 0
    for _, name in ipairs(CONFIG.hudOrder) do
        if meterVisible(name) then n = n + 1 end
    end
    return n
end

-- ---------------------------------------------------------------- DEBUG ----
local PRESETS = {
    { name = "Clean (no nicotine)", level = 0, tolerance = 0, dependence = 0, lungs = 0 },
    { name = "Buzz", level = 40, tolerance = 10, dependence = 20, lungs = 5, rush = 40 },
    { name = "Craving", level = 20, tolerance = 30, dependence = 60, lungs = 10 },
    { name = "Withdrawal (moderate)", level = 10, tolerance = 40, dependence = 60, lungs = 15 },
    { name = "Withdrawal (severe)", level = 0, tolerance = 60, dependence = 100, lungs = 20 },
    { name = "Overdose (chain smoking)", level = 150, tolerance = 20, dependence = 30, lungs = 10 },
    { name = "Heavy smoker, buzzed", level = 60, tolerance = 90, dependence = 80, lungs = 40, rush = 40 },
    { name = "Wrecked lungs", level = 40, tolerance = 40, dependence = 40, lungs = 95 },
}

-- Cocaine stages (DELETE + INSERT with the panel open cycles them; the autotest runs them too).
local COKE_PRESETS = {
    { name = "Cocaine: clean", level = 0, tolerance = 0, dependence = 0 },
    { name = "Cocaine: high", level = 40, tolerance = 10, dependence = 15, rush = 40 },
    { name = "Cocaine: comedown", level = 15, tolerance = 15, dependence = 15, crash = 80 },
    { name = "Cocaine: craving", level = 12, tolerance = 20, dependence = 60 },
    { name = "Cocaine: withdrawal", level = 0, tolerance = 30, dependence = 90 },
    { name = "Cocaine: overdose", level = 150, tolerance = 10, dependence = 40, rush = 60 },
    { name = "Cocaine: weak heart, high", level = 40, tolerance = 30, dependence = 50, rush = 40, heart = 85 },
}

local function applyPreset(i)
    local p = PRESETS[i]
    Core.debugSet(sim, "nicotine", p)
    if i == 1 then  -- clean = nothing at all
        Core.debugSet(sim, "cocaine", COKE_PRESETS[1])
        sim.heart = 0
    end
    G.preset = i .. " " .. p.name
    log("DEBUG preset " .. G.preset)
end

local function applyCokePreset(i)
    local p = COKE_PRESETS[i]
    Core.debugSet(sim, "cocaine", p)
    sim.heart = p.heart or 0
    G.cokePreset = i
    G.preset = "+" .. i .. " " .. p.name
    log("DEBUG preset " .. G.preset)
end

-- The autotest runs the nicotine presets, then the cocaine ones.
local function autotestSteps()
    return #PRESETS + #COKE_PRESETS
end

local function applyAutotestStep(i)
    if i <= #PRESETS then
        applyPreset(i)
    else
        applyPreset(1)
        applyCokePreset(i - #PRESETS)
    end
end

local function cokeLine()
    local c = Core.status(sim, "cocaine")
    return string.format("cocaine %s lvl %.0f/%.0f high %.2f crash %.2f tol %.0f dep %.0f (last roll +%.1f) heart %.0f",
        c.stage, c.level, c.threshold, c.buzz, c.crash, c.tolerance, c.dependence, c.lastRoll or 0, sim.heart)
end

-- DELETE + PAGEDOWN cycles these (THC only; nicotine and lungs stay as they are).
local JOINT_PRESETS = {
    { name = "Joint: high", level = 40, tolerance = 10, dependence = 5, rush = 40 },
    { name = "Joint: greening out", level = 140, tolerance = 5, dependence = 5, rush = 60 },
    { name = "Joint: craving (heavy user)", level = 8, tolerance = 70, dependence = 60 },
    { name = "Joint: withdrawal (heavy user)", level = 0, tolerance = 80, dependence = 90 },
    { name = "Joint: clean", level = 0, tolerance = 0, dependence = 0 },
}

local function nextJointPreset()
    G.jointPreset = G.jointPreset % #JOINT_PRESETS + 1
    local p = JOINT_PRESETS[G.jointPreset]
    Core.debugSet(sim, "thc", p)
    G.preset = "/ " .. p.name
    log("DEBUG preset " .. G.preset)
end

local function stageName(stage)
    local names = { normal = "Normal", buzz = "Buzz", craving = "Craving",
        withdrawal = "Withdrawal", overdose = "Overdose", crash = "Comedown" }
    return names[stage] or stage
end

local function snapshotLine(m, st)
    local t = Core.status(sim, "thc")
    return string.format(
        "%s nic %.0f/%.0f high %.2f tol %.0f dep %.0f lungs %.0f | thc %s %.0f high %.2f tol %.0f dep %.0f | focus %s/%s wr %s drain x%.2f regen %s | shake %s %.2f drunk %.2f sway %.2f | stam x%.2f use x%.2f hp x%.2f cough %.1f",
        st.stage, st.level, st.threshold, st.buzz, st.tolerance, st.dependence, sim.lungs,
        t.stage, t.level, t.buzz, t.tolerance, t.dependence,
        G.lastFocus and string.format("%.1f", G.lastFocus) or "-",
        G.focusMax and string.format("%.0f", G.focusMax) or "?",
        G.focusWritesOk == nil and "?" or (G.focusWritesOk and "ok" or "NO"),
        m.focusDrainMult, m.focusRegen and "y" or "n",
        G.shakeKind or "none", G.shakeAmp, G.drunkOurs, m.sway,
        m.staminaRechargeMult, m.staminaDepletionMult, m.healthRechargeMult, m.coughPerMin)
end

local function focusUseText()
    local u = G.focusUse
    if u.raw < 0.05 then return "Focus not used" end
    return string.format("Focus used: game drained %.2f, after mod %.2f (x%.2f)", u.raw, u.real, u.real / u.raw)
end

local function startAutotest(ped)
    local saved = Core.serialize(sim)
    G.autotest = { step = 0, nextAt = 0, saved = saved, wasFrozen = G.frozen }
    G.frozen = true
    log("AUTOTEST start (" .. autotestSteps() .. " steps x " .. CONFIG.autoTestStepSec .. " s). Use Focus during the steps to measure drain.")
    -- Focus write test: half bar, read, put it back.
    local cur = readFocus(ped)
    if cur and G.focusWritesOk then
        local half = setFocus(ped, G.focusMax / 2)
        local back = setFocus(ped, cur)
        log(string.format("AUTOTEST Focus write: %.2f -> set half -> %.2f -> restore -> %.2f (full %.1f)",
            cur, half or -1, back or -1, G.focusMax))
    else
        log("AUTOTEST Focus write: skipped (writes " .. tostring(G.focusWritesOk) .. ")")
    end
end

local function finishAutotest()
    local A = G.autotest
    G.autotest = nil
    sim = Core.new(Data)
    Core.load(sim, A.saved)
    G.frozen = A.wasFrozen
    G.preset = nil
    log(string.format("AUTOTEST done. Health refund works: %s. Focus writes: %s. Drunk walk: %s. Real state restored.",
        tostring(G.healthSetWorks), tostring(G.focusWritesOk), tostring(G.drunkWorks)))
    say("Substances Overhaul: autotest done, see vise.log")
end

local function runAutotest(m)
    local A = G.autotest
    if not A or G.nowMs < A.nextAt then return end
    if A.step > 0 then
        local st = Core.status(sim, "nicotine")
        log("AUTOTEST result " .. A.step .. ": " .. snapshotLine(m, st))
        log("AUTOTEST result " .. A.step .. ": " .. cokeLine())
        log("AUTOTEST result " .. A.step .. ": " .. focusUseText())
    end
    A.step = A.step + 1
    if A.step > autotestSteps() then
        finishAutotest()
        return
    end
    applyAutotestStep(A.step)
    G.focusUse = { raw = 0, real = 0 }
    A.nextAt = G.nowMs + CONFIG.autoTestStepSec * 1000
end

local function handleKeys(ped)
    local testOk = G.debug or not CONFIG.testKeysNeedPanel
    if vise.input.just_pressed(CONFIG.testSmokeKey) and testOk then
        if vise.input.is_down(CONFIG.resetModifierKey) then
            freshCharacter(G.char or "player")
            saveCharacter()
            say(tr("reset"))
        else
            onSmoke("key")
        end
    end
    if vise.input.just_pressed(CONFIG.testCocaineKey) then
        if vise.input.is_down(CONFIG.resetModifierKey) and G.debug then
            if not G.autotest then applyCokePreset(G.cokePreset % #COKE_PRESETS + 1) end
        elseif vise.input.is_down(CONFIG.resetModifierKey) then
            G.learnedItems = {}
            vise.storage.set("learnedItems", G.learnedItems)
            log("learned items forgotten")
            say(tr("coke_forgot"))
        elseif testOk then
            cocaineUse("key")
        end
    end
    if vise.input.just_pressed(CONFIG.testJointKey) and testOk then
        onSmoke("key", "joint")
    end
    if vise.input.just_pressed(CONFIG.debugKey) then
        G.debug = not G.debug
        log("debug panel " .. (G.debug and "open" or "closed"))
    end
    if not G.debug then return end
    for i = 1, #PRESETS do
        if vise.input.just_pressed("NUMPAD" .. i) and not G.autotest then
            applyPreset(i)
            G.focusUse = { raw = 0, real = 0 }
        end
    end
    if vise.input.just_pressed("NUMPAD9") then
        if G.autotest then
            log("AUTOTEST stopped by the player")
            finishAutotest()
        else
            startAutotest(ped)
        end
    end
    if vise.input.just_pressed("DECIMAL") then
        nextLanguage()
        say(pick(tr("buzz")))
    end
    if vise.input.just_pressed("MULTIPLY") then
        if G.soundProbe then
            G.soundProbe = nil
            log("SOUND PROBE stopped")
        else
            G.soundProbe = { n = -1, nextAt = 0 }
            log("SOUND PROBE start: pain sounds 0..40, 2.5 s each. Note the number that sounds like a cough.")
        end
    end
    if vise.input.just_pressed(CONFIG.relabelKey) then
        if vise.input.is_down(CONFIG.resetModifierKey) then
            if not G.autotest then nextJointPreset() end
        else
            relabelLastSmoke()
        end
    end
    if vise.input.just_pressed("NUMPAD0") and not G.autotest then
        G.frozen = not G.frozen
        log("addiction clock " .. (G.frozen and "frozen" or "running"))
    end
end

local function subtitleSnapshot()
    local sub = G.subtitle
    if not sub then return nil end
    local left = sub.untilMs - G.nowMs
    if left <= 0 then
        G.subtitle = nil
        return nil
    end
    return { text = sub.text, alpha = math.min(1, left / 400) }
end

-- ------------------------------------------------------- HOSPITAL ----
local function damagePrice(damage)
    local last = 0
    for _, p in ipairs(CONFIG.checkupPrices) do
        last = p[2]
        if damage <= p[1] then return p[2] end
    end
    return last
end

-- What the doctor would treat right now: { lungs, heart, detox = { subId... }, price }
-- or nil when there is nothing to treat.
local function checkupNeeds()
    local need = { lungs = false, heart = false, detox = {}, price = 0 }
    local from = CONFIG.checkupFrom + 0.5
    if sim.lungs > from then
        need.lungs = true
        need.price = need.price + damagePrice(sim.lungs)
    end
    if sim.heart > from then
        need.heart = true
        need.price = need.price + damagePrice(sim.heart)
    end
    if CONFIG.detox then
        local ids = {}
        for id in pairs(sim.subs) do table.insert(ids, id) end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local def = Data.substances[id]
            local dep = sim.subs[id].dependence
            if dep >= def.cravingMinDependence then
                table.insert(need.detox, id)
                need.price = need.price + dep * CONFIG.detoxPricePerPoint
            end
        end
    end
    if not need.lungs and not need.heart and #need.detox == 0 then return nil end
    need.price = math.floor(need.price / 50 + 0.5) * 50
    return need
end

local function cashAvailable()
    if not (vise.native.resolve) then return false end
    local ok, r = pcall(vise.native.resolve, "VISE::_ADD_CASH")
    return ok and r ~= nil and r ~= false
end

-- Takes the money. Returns true when the visit can go ahead.
local function payCheckup(price)
    if not cashAvailable() then
        log("check-up: no money native in this build, the visit is free")
        return true
    end
    local balance = tonumber(N("ADD_CASH", WALLET, 0))
    if not balance or balance < 0 then
        log("check-up: could not read the wallet, the visit is free")
        return true
    end
    if balance < price then
        log("check-up: $" .. price .. " needed, wallet has $" .. balance)
        say(tr("checkup_noMoney"))
        return false
    end
    local after = tonumber(N("ADD_CASH", WALLET, -price))
    log("check-up paid: $" .. price .. " (wallet $" .. balance .. " -> $" .. tostring(after) .. ")")
    return true
end

local function promptCall(key, ...)
    if natOff[key] then return false end
    return pcall(vise.native.call, NAT[key][1], NAT[key][2], ...)
end

local function removePrompt()
    local P = G.prompt
    G.prompt = nil
    if not P then return end
    local ok, valid = promptCall("PROMPT_VALID", P.id)
    if ok and valid == true then promptCall("PROMPT_REMOVE", P.id) end
end

local function setPromptText(id, text)
    local b = buffer.create(#text + 1)
    buffer.writestring(b, 0, text)
    return promptCall("PROMPT_TEXT", id, b)
end

-- The game's own "press Y" prompt at the hospital. Returns false if this
-- build can't do it (then we draw our own and use the hold key).
local function updateGamePrompt(hIdx, text)
    if not CONFIG.checkupGamePrompt or G.promptBroken or not buffer then return false end
    local P = G.prompt
    if P and P.hospital ~= hIdx then
        removePrompt()
        P = nil
    end
    if P then
        local ok, valid = promptCall("PROMPT_VALID", P.id)
        if not ok or valid ~= true then
            G.prompt = nil   -- the game dropped it (save load...): make it again
            P = nil
        end
    end
    if not P then
        local h = CONFIG.hospitals[hIdx]
        local def = PROMPT_DEFINITION >= 0x80000000 and PROMPT_DEFINITION - 0x100000000 or PROMPT_DEFINITION
        local ok, id = promptCall("PROMPT_REGISTER", def, h[1], h[2], h[3], NO_ENTITY, 0, 0, 0,
            false, false, 0, false)
        if not ok or type(id) ~= "number" or id == 0 then
            G.promptBroken = true
            log("check-up: the game prompt is not available (" .. tostring(id) .. "), using hold "
                .. CONFIG.checkupHoldKey)
            return false
        end
        local textOk = setPromptText(id, text)
        local granted = promptCall("PROMPT_GRANT", id)
        if not granted or not textOk then
            promptCall("PROMPT_REMOVE", id)
            G.promptBroken = true
            log("check-up: the game prompt could not show our text, using hold " .. CONFIG.checkupHoldKey)
            return false
        end
        P = { id = id, hospital = hIdx, text = text, was = false }
        G.prompt = P
        log("check-up: game prompt at hospital " .. hIdx)
    elseif P.text ~= text then
        setPromptText(P.id, text)
        P.text = text
    end
    return true
end

local function gamePromptPressed()
    local P = G.prompt
    if not P then return false end
    local ok, done = promptCall("PROMPT_DONE", P.id)
    local now = ok and done == true
    local pressed = now and not P.was
    P.was = now
    return pressed
end

local function nearestHospital(ped)
    local x, y, z = N("ENTITY_COORDS", ped, true)
    if type(x) == "table" then x, y, z = x.x or x[1], x.y or x[2], x.z or x[3] end
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    z = type(z) == "number" and z or 0
    local best, bestD = nil, CONFIG.checkupRadius
    for i, h in ipairs(CONFIG.hospitals) do
        local dx, dy, dz = x - h[1], y - h[2], (z - h[3]) * 0.5
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d <= bestD then best, bestD = i, d end
    end
    return best, bestD
end

local function holdDown()
    local down = vise.input.is_down(CONFIG.checkupHoldKey)
    if not down and vise.input.pad_is_down then
        local ok, d = pcall(vise.input.pad_is_down, CONFIG.checkupHoldPad)
        down = ok and d == true
    end
    return down
end

local function startCheckup(need)
    G.checkupRun = { t = 0, before = sim.lungs, heartBefore = sim.heart, need = need, applied = false }
    G.checkupHold = 0
    removePrompt()
    log(string.format("check-up started (lungs %.0f, heart %.0f, detox %s)", sim.lungs, sim.heart,
        #need.detox > 0 and table.concat(need.detox, "+") or "no"))
end

-- What the doctor does: lungs and heart down to checkupLeavesAt, and a detox
-- for each habit: clean blood, dependence just under where craving starts,
-- most of the tolerance gone.
local function applyCheckup(R)
    local need = R.need
    if need.lungs then sim.lungs = math.min(sim.lungs, CONFIG.checkupLeavesAt) end
    if need.heart then sim.heart = math.min(sim.heart, CONFIG.checkupLeavesAt) end
    for _, id in ipairs(need.detox) do
        local s = sim.subs[id]
        local def = Data.substances[id]
        local before = s.dependence
        s.dependence = math.max(0, math.min(s.dependence, def.cravingMinDependence - CONFIG.detoxLeavesBelow))
        s.tolerance = s.tolerance * CONFIG.detoxToleranceKeep
        s.level, s.rush, s.crash = 0, 0, 0
        log(string.format("detox %s: dependence %.0f -> %.0f, tolerance -> %.0f", id, before, s.dependence, s.tolerance))
    end
    local hours = CONFIG.checkupHours + (#need.detox > 0 and CONFIG.detoxHours or 0)
    local hh, mm = N("CLOCK_HOURS"), N("CLOCK_MINUTES")
    if hh and mm then
        N("SET_CLOCK", (hh + hours) % 24, mm, 0, false)   -- counted like sleep (trackClock)
    end
    saveCharacter()
    log(string.format("check-up: lungs %.0f -> %.0f, heart %.0f -> %.0f", R.before, sim.lungs, R.heartBefore, sim.heart))
end

local function doctorLines(R)
    local lines = {}
    local need = R.need
    if need.lungs then
        local tier = R.before >= 70 and "doctor_heavy" or R.before >= 40 and "doctor_medium" or "doctor_light"
        table.insert(lines, pick(tr(tier)))
    end
    if need.heart then
        table.insert(lines, pick(tr(R.heartBefore >= 50 and "doctor_heart_heavy" or "doctor_heart_light")))
    end
    if #need.detox > 0 then
        table.insert(lines, pick(tr("doctor_detox")))
    end
    return lines
end

-- The visit: fade to black, the doctor, back. Runs on real time.
local function runCheckup()
    local R = G.checkupRun
    R.t = R.t + G.realDt
    if not R.applied and R.t >= 1.2 then
        R.applied = true
        applyCheckup(R)
    end
    if R.t >= 3.4 then
        G.checkupRun = nil
        G.fade = 0
        sayInOrder(doctorLines(R))
        return
    end
    if R.t < 1.2 then
        G.fade = R.t / 1.2
    elseif R.t < 2.2 then
        G.fade = 1
    else
        G.fade = math.max(0, (3.4 - R.t) / 1.2)
    end
end

local function updateCheckup(ped)
    G.checkupOffer = nil
    if G.checkupRun then
        runCheckup()
        return
    end
    local down = holdDown()
    if G.checkupLock and not down then G.checkupLock = false end
    local need = CONFIG.checkup and checkupNeeds() or nil
    if not need then
        G.checkupHold = 0
        removePrompt()
        return
    end
    -- Where am I? (twice a second is plenty)
    if G.realMs - G.checkupNearAt >= 500 then
        G.checkupNearAt = G.realMs
        local idx = nearestHospital(ped)
        if idx and N("IN_VEHICLE", ped, false) == true then idx = nil end
        if idx ~= G.checkupNear then
            if idx then
                log("near hospital " .. idx .. string.format(" (lungs %.0f, heart %.0f, detox %s)",
                    sim.lungs, sim.heart, #need.detox > 0 and table.concat(need.detox, "+") or "no"))
            end
            G.checkupNear = idx
        end
    end
    local idx = G.checkupNear
    if not idx then
        G.checkupHold = 0
        removePrompt()
        return
    end
    local price = need.price
    local text = string.format(tr(#need.detox > 0 and "checkup_prompt_detox" or "checkup_prompt"), price)
    if updateGamePrompt(idx, text) then
        if gamePromptPressed() and payCheckup(price) then startCheckup(need) end
        return
    end
    -- Our own prompt: hold the key.
    if down and not G.checkupLock then
        G.checkupHold = G.checkupHold + G.realDt
    else
        G.checkupHold = 0
    end
    if G.checkupHold >= CONFIG.checkupHoldSec then
        G.checkupHold = 0
        G.checkupLock = true
        if payCheckup(price) then
            startCheckup(need)
            return
        end
    end
    G.checkupOffer = {
        text = text,
        hold = string.format(tr("checkup_hold"), "[" .. CONFIG.checkupHoldKey .. "]"),
        progress = G.checkupHold / CONFIG.checkupHoldSec,
    }
end

-- ------------------------------------------------------------ PAUSE / SLEEP ----
-- --------------------------------------------------------- TEST MODE ----
local Test = TestMode.new({
    log = log,
    spanish = function() return langCurrent == "es" end,
    keys = { toggle = CONFIG.testModeKey, mark = CONFIG.testMarkKey, redo = CONFIG.testRedoKey },
    labels = { toggle = "Num /", mark = "Num +", redo = "Num -" },
})

-- Raw readings for the test log, before the mod changes anything this tick.
local function testSample(ped, busy)
    local _, itemId, inter = usingItem(ped)
    local focus = nil
    if N("FOCUS_ENABLED", ped, FOCUS_SLOT) == true then focus = readFocus(ped) end
    local st = Core.status(sim, "nicotine")
    local propModel = nil
    local prop = N("ITEM_PROP", ped, 0)
    if prop and prop ~= 0 and vise.native.handle_valid(prop) then propModel = N("ENTITY_MODEL", prop) end
    return {
        health = N("GET_ENTITY_HEALTH", ped),
        item = N("ITEM_HASH", ped),
        itemId = itemId,
        using = inter,
        vehicle = N("IN_VEHICLE", ped, false),
        busy = busy,
        focus = focus,
        stamina = N("STAMINA_GET", ped),
        staminaMax = N("STAMINA_MAX", ped),
        prop = propModel,
        drunk = N("DRUNK_LEVEL", ped),
        doses = sim.subs.nicotine.doses,
        cigs = G.cigarettes,
        stage = st.stage,
    }
end

local function gameBusy()
    if not CONFIG.pauseInCutscenes then return false end
    return N("CUTSCENE") == true or N("FADED_OUT") == true or N("SWITCHING") == true
end

-- A big jump of the game clock (sleeping, waiting, a mission skip) moves the body on.
local function trackClock()
    local hh, mm = N("CLOCK_HOURS"), N("CLOCK_MINUTES")
    if type(hh) ~= "number" or type(mm) ~= "number" then return end
    local cm = hh * 60 + mm
    local last = G.lastClock
    G.lastClock = cm
    if not last or G.frozen then return end
    local d = (cm - last) % 1440
    if d >= 60 and d <= 16 * 60 then
        local simMin = d / 60 * CONFIG.sleepMinutesPerHour
        Core.update(sim, simMin * 60)
        log(string.format("time skip: %d game minutes -> body moved on %.0f min (lungs %.0f, blood %.1f)",
            d, simMin, sim.lungs, sim.subs.nicotine.level))
    end
end

-- ------------------------------------------------------------ HUD BARS ----
-- One bar per substance with a high, in this order, each under the previous
-- one that is on screen. To add a substance: one entry here (and its colours
-- in CONFIG). icon(cx, cy, d, a, r, g, b, fa) draws inside the round badge.
local function cigaretteIcon(cx, cy, d, a, r, g, b, fa)
    local iw, ih = d * 0.58, math.max(2, d * 0.17)
    local ix, iy = cx - iw / 2, cy - ih / 2
    vise.ui.draw_rect(ix, iy, iw * 0.72, ih, 0.97, 0.95, 0.92, a)
    vise.ui.draw_rect(ix + iw * 0.72, iy, iw * 0.28, ih, r, g, b, fa)
end

local function jointIcon(cx, cy, d, a, r, g, b, fa)
    -- a cone-shaped joint: thin end, wide burning end
    local iw, ih = d * 0.6, math.max(2, d * 0.2)
    local ix = cx - iw / 2
    vise.ui.draw_rect(ix, cy - ih * 0.3, iw * 0.25, ih * 0.6, 0.97, 0.95, 0.92, a)
    vise.ui.draw_rect(ix + iw * 0.25, cy - ih * 0.4, iw * 0.25, ih * 0.8, 0.97, 0.95, 0.92, a)
    vise.ui.draw_rect(ix + iw * 0.5, cy - ih * 0.5, iw * 0.3, ih, 0.97, 0.95, 0.92, a)
    vise.ui.draw_rect(ix + iw * 0.8, cy - ih * 0.5, iw * 0.2, ih, r, g, b, fa)
end

local function bagIcon(cx, cy, d, a, r, g, b, fa)
    -- a small baggie: white powder in a bag with a coloured seal on top
    local bw, bh = d * 0.42, d * 0.46
    local bx, by = cx - bw / 2, cy - bh / 2 + d * 0.06
    vise.ui.draw_rect(bx, by, bw, bh, 0.97, 0.97, 0.98, a, d * 0.06)
    vise.ui.draw_rect(bx, by - d * 0.1, bw, math.max(1, d * 0.08), r, g, b, fa)
end

local BAR_SPECS = {
    { sub = "nicotine", enabled = function() return CONFIG.bar end,
        color = function() return CONFIG.barColor end,
        overdoseColor = function() return CONFIG.barOverdoseColor end,
        icon = cigaretteIcon },
    { sub = "thc", enabled = function() return CONFIG.bar and CONFIG.jointBar end,
        color = function() return CONFIG.jointBarColor end,
        overdoseColor = function() return CONFIG.jointBarOverdoseColor end,
        icon = jointIcon },
    { sub = "cocaine", enabled = function() return CONFIG.bar and CONFIG.cocaineBar end,
        color = function() return CONFIG.cocaineBarColor end,
        overdoseColor = function() return CONFIG.cocaineBarOverdoseColor end,
        icon = bagIcon },
}

local function barState(sub)
    local B = G.bars[sub]
    if not B then
        B = { max = 0, shown = 0, alpha = 0, kind = "buzz", row = nil,
            warnUntil = -1e9, warnKind = nil, warnNextAt = 0 }
        G.bars[sub] = B
    end
    return B
end

-- Advances one bar: how much high is left, the craving / withdrawal flash,
-- fading and sliding to its row. Returns a snapshot for the render thread.
local function updateBar(spec, row, rdt)
    local B = barState(spec.sub)
    local st = Core.status(sim, spec.sub)
    local left = Core.buzzSecondsLeft(sim, spec.sub)
    if left <= 0 then
        B.max = 0
    elseif left > B.max then
        B.max = left               -- a new smoke fills it again
    end
    local target, visible = 0, false
    local buzzFrac = B.max > 0 and left / B.max or 0
    -- Craving / withdrawal: the empty bar flashes red now and then. Craving: a
    -- short soft flash every minute and a half. Withdrawal: longer and more
    -- often the worse it is.
    local warnKind = st.withdrawal > 0 and "withdrawal" or st.craving > 0 and "craving" or nil
    if warnKind and buzzFrac <= 0 then
        if G.realMs >= B.warnNextAt then
            local every
            if warnKind == "withdrawal" then
                B.warnUntil = G.realMs + CONFIG.withdrawalFlashSec * 1000
                every = CONFIG.withdrawalFlashEverySec[1]
                    + (CONFIG.withdrawalFlashEverySec[2] - CONFIG.withdrawalFlashEverySec[1]) * st.withdrawal
            else
                B.warnUntil = G.realMs + CONFIG.cravingFlashSec * 1000
                every = CONFIG.cravingFlashEverySec
            end
            B.warnKind = warnKind
            B.warnNextAt = G.realMs + every * 1000
        end
    else
        B.warnNextAt = G.realMs + 3000   -- first flash a few seconds after it starts
    end
    if buzzFrac > 0 then
        target, visible = buzzFrac, true
        B.kind = st.stage == "overdose" and "overdose" or "buzz"
    elseif G.realMs < B.warnUntil then
        target, visible = 0, true
        B.kind = B.warnKind or "withdrawal"
    end
    if B.row == nil or not visible and B.alpha <= 0 then
        B.row = row
    else
        B.row = B.row + (row - B.row) * math.min(1, rdt * 12)
    end
    if visible then
        B.shown = B.shown + (target - B.shown) * math.min(1, rdt * 8)
        B.alpha = math.min(1, B.alpha + rdt / 0.3)
    else
        B.alpha = math.max(0, B.alpha - rdt / 0.5)
        if B.alpha <= 0 then B.shown = 0 end
    end
    return { v = B.shown, alpha = B.alpha, kind = B.kind, t = G.realMs, left = left, row = B.row }
end

-- ----------------------------------------------------------------- TICK ----
local function tick(dtHost)
    if not vise.native.available() then return end

    pollStorySave()
    local ped = N("PLAYER_PED_ID")
    if not ped or not vise.native.handle_valid(ped) then return end
    resolveLanguage()
    if G.ped ~= ped then
        -- New ped (protagonist switch, respawn): reset our applied values.
        local key = modelKey(N("ENTITY_MODEL", ped))
        if key ~= G.char then
            if G.autotest then finishAutotest() end
            if G.char then
                saveCharacter()
                log("switched character: " .. G.char .. " -> " .. key)
            end
            loadCharacter(key)
        end
        G.ped = ped
        G.applied = {}
        G.lastHealth = nil
        G.lastFocus = nil
        G.drunkOurs = 0
        G.session = nil
        G.use, G.item = nil, nil
        G.lastStamMax = nil
        G.boostWatchFrom = G.realMs + 10000
        G.needCalibration = true
    end
    G.pid = N("GET_PLAYER_INDEX") or 0

    -- Time: game timer (stops when paused), host dt as fallback.
    local now = N("GET_GAME_TIMER")
    local dt = dtHost or 0
    if now then
        if G.lastTimer then dt = (now - G.lastTimer) / 1000 end
        G.lastTimer = now
        G.nowMs = now
    else
        G.nowMs = G.nowMs + dt * 1000
    end
    if dt < 0 or dt > 1 then dt = 0 end -- loads, time skips
    local realDt = dtHost or 0
    if realDt < 0 or realDt > 1 then realDt = 0 end
    G.realMs = G.realMs + realDt * 1000
    G.realDt = realDt
    trackClock()

    -- Death: keep the addiction, but do nothing to a dead player.
    local dead = N("IS_PLAYER_DEAD", G.pid) == true
    if dead then
        if not G.dead then
            restoreAll()
            -- Dying clears the nicotine you had on you (habit and lungs stay).
            Core.clearBlood(sim)
            G.hud = nil
            G.bars = {}
            log("player died: what was in the blood is gone (nicotine, THC, cocaine)")
        end
        G.dead = true
        G.lastHealth, G.lastFocus = nil, nil
        G.session = nil
        G.use, G.item = nil, nil
        G.lastStamMax = nil
        G.boostWatchFrom = G.realMs + 10000
        return
    end
    G.dead = false

    if not G.frozen then
        Core.update(sim, dt)
        G.simSec = G.simSec + dt
    end

    -- Guided test session: runs even in cutscenes and phone calls, so the
    -- log shows them inside the step.
    local busyNow = not G.checkupRun and gameBusy()
    Test:update(vise.input, G.debug, G.realMs, function() return testSample(ped, busyNow) end)
    G.testHud = Test:hud(G.realMs)

    -- Cutscenes, black screens, character switches: the body keeps going,
    -- but the mod touches nothing and shows nothing.
    if not G.checkupRun and gameBusy() then
        if not G.paused then
            G.paused = true
            restoreAll()
            removePrompt()
            G.hud = nil
            for _, B in pairs(G.bars) do B.alpha, B.shown = 0, 0 end
            G.checkupHold = 0
            log("paused (cutscene / black screen / switch)")
        end
        G.lastHealth, G.lastFocus = nil, nil
        return
    end
    if G.paused then
        G.paused = false
        log("resumed")
    end

    -- ---- read the player ----
    local health = N("GET_ENTITY_HEALTH", ped)
    G.focusOk = N("FOCUS_ENABLED", ped, FOCUS_SLOT) == true
    local focus = G.focusOk and readFocus(ped) or nil
    G.focusActive = G.focusOk and N("FOCUS_ACTIVE", ped, FOCUS_SLOT) == true
    verifyHealthWrite(health)
    checkDrunk(ped)

    -- ---- detect the game's own cigarette ----
    local smokedBefore = G.tLastSmoke
    if CONFIG.autoDetect then
        if focus and G.lastFocus and focus - G.lastFocus >= CONFIG.detectFocusRise then
            G.tFocusRise = G.nowMs
        end
        trackItems(ped, health, focus)
        trackPuffs(ped, health)
        health = N("GET_ENTITY_HEALTH", ped) or health
    end

    handleKeys(ped)
    updateCheckup(ped)
    local smokedNow = G.tLastSmoke ~= smokedBefore

    local m = Core.modifiers(sim)

    -- ---- Focus: measure the bar once, then control drain speed and regen ----
    if focus and G.needCalibration and not G.focusActive and not G.session then
        calibrateFocus(ped, focus)
        focus = readFocus(ped) or focus
        G.lastFocus = focus
    end
    if focus and G.lastFocus and not smokedNow then
        local delta = focus - G.lastFocus
        if G.focusActive and delta < 0 and delta > -10 then
            -- Using Focus: scale how fast it drains.
            local target = G.lastFocus + delta * m.focusDrainMult
            if math.abs(m.focusDrainMult - 1) > 0.01 then
                focus = setFocus(ped, target) or focus
            end
            G.focusUse.raw = G.focusUse.raw - delta
            G.focusUse.real = G.focusUse.real + (G.lastFocus - focus)
        elseif not G.focusActive and delta > 0 and delta < 2 and not m.focusRegen then
            -- Slow natural refill: blocked while craving / in withdrawal.
            focus = setFocus(ped, G.lastFocus) or focus
        end
    end
    G.lastFocus = focus

    -- ---- cocaine overdose: the heart races, health slowly goes (one point at a time) ----
    if m.healthDrainPerSec > 0 and health then
        G.drainDebt = G.drainDebt + m.healthDrainPerSec * dt
        if G.drainDebt >= 1 then
            G.drainDebt = G.drainDebt - math.floor(G.drainDebt)
            if health - 1 >= CONFIG.cocaineOverdoseMinHealth then
                N("SET_ENTITY_HEALTH", ped, health - 1, NULL_U64, NULL_U64, false, false)
                health = health - 1
            end
        end
    else
        G.drainDebt = 0
    end
    -- ---- damaged heart: chest pains now and then (more often while high) ----
    G.heartMsgCooldown = math.max(0, G.heartMsgCooldown - dt)
    if m.chestPainPerMin > 0 and health and G.shakeKind ~= "cough" and rand() < m.chestPainPerMin * dt / 60 then
        health = chestPain(ped, health)
    end
    G.lastHealth = health

    -- ---- stamina and health regen ----
    setIfChanged("stamRe", m.staminaRechargeMult, 0.02, function(v) N("STAMINA_RECHARGE", ped, v) end)
    setIfChanged("hpRe", m.healthRechargeMult, 0.02, function(v) N("HEALTH_RECHARGE", ped, v) end)
    setIfChanged("stamDep", m.staminaDepletionMult, 0.02, function(v) N("STAMINA_DEPLETION", ped, v) end)

    -- ---- drunk walk (overdose) ----
    applyDrunk(ped, m.dizziness * CONFIG.drunkMax)

    -- ---- camera: shaky hands always (stronger aiming), sway when dizzy or high ----
    local aiming = N("IS_PLAYER_FREE_AIMING", G.pid) == true
    if G.shakeKind ~= "cough" then
        local tremorAmp = m.aimTremor * (aiming and CONFIG.tremorAimAmplitude or CONFIG.tremorIdleAmplitude)
        local dizzyAmp = math.max(m.dizziness * CONFIG.dizzyCameraAmplitude, m.sway * CONFIG.highSwayAmplitude)
        if aiming and tremorAmp > 0.02 then
            applyShake("tremor", HAND_SHAKE, tremorAmp)
        elseif dizzyAmp > 0.02 then
            applyShake("dizzy", DRUNK_SHAKE, dizzyAmp)
        elseif tremorAmp > 0.02 then
            applyShake("tremor", HAND_SHAKE, tremorAmp)
        else
            stopShake()
        end
    end

    -- ---- cough ----
    if m.coughPerMin > 0 and G.shakeKind ~= "cough" and rand() < m.coughPerMin * dt / 60 then
        cough(ped)
    end

    -- ---- stage messages and log ----
    local st = Core.status(sim, "nicotine")
    local thc = Core.status(sim, "thc")
    G.msgCooldown = math.max(0, G.msgCooldown - dt)
    if st.stage ~= G.stage then
        if G.msgCooldown <= 0 and (st.stage == "craving" or st.stage == "withdrawal" or st.stage == "overdose") then
            say(pick(tr(st.stage)))
            G.msgCooldown = 30
        end
        log("stage: " .. G.stage .. " -> " .. st.stage)
        if CONFIG.verboseLog then log("now: " .. snapshotLine(m, st)) end
        G.stage = st.stage
    end
    local cst = Core.status(sim, "cocaine")
    G.cokeMsgCooldown = math.max(0, G.cokeMsgCooldown - dt)
    if cst.stage ~= G.cokeStage then
        if G.cokeMsgCooldown <= 0 and cst.stage ~= "normal" and cst.stage ~= "buzz" then
            say(pick(tr("coke_" .. cst.stage)))
            G.cokeMsgCooldown = 30
        end
        log("cocaine stage: " .. G.cokeStage .. " -> " .. cst.stage)
        if CONFIG.verboseLog then log("now: " .. cokeLine()) end
        G.cokeStage = cst.stage
    end
    if G.sayLater and G.nowMs >= G.sayLater.at then
        say(G.sayLater.text)
        G.sayLater = nil
    end
    local q = G.sayQueue[1]
    if q and G.nowMs >= q.at then
        table.remove(G.sayQueue, 1)
        say(q.text)
    end
    -- The very first time: one line so the player knows the mod is there.
    if CONFIG.introMessage and not vise.storage.get("introShown") then
        if not G.introAt then G.introAt = G.nowMs + 6000 end
        if G.nowMs >= G.introAt then
            vise.storage.set("introShown", "1")
            say(tr("intro"), 9)
        end
    end
    if thc.stage ~= G.thcStage then
        if G.msgCooldown <= 0 and (thc.stage == "craving" or thc.stage == "withdrawal" or thc.stage == "overdose") then
            say(pick(tr("joint_" .. thc.stage)))
            G.msgCooldown = 30
        elseif G.thcStage == "overdose" and thc.stage ~= "overdose" and G.msgCooldown <= 0 then
            say(pick(tr("joint_greenOver")))
            G.msgCooldown = 30
        end
        log("THC stage: " .. G.thcStage .. " -> " .. thc.stage)
        if CONFIG.verboseLog then log("now: " .. snapshotLine(m, st)) end
        G.thcStage = thc.stage
    end
    G.statusTimer = G.statusTimer + dt
    if CONFIG.verboseLog and G.statusTimer >= CONFIG.statusLogSec then
        G.statusTimer = 0
        if st.stage ~= "normal" or thc.stage ~= "normal" or G.debug or G.focusActive then
            log("status: " .. snapshotLine(m, st))
            if G.focusUse.raw >= 0.05 then log("status: " .. focusUseText()) end
        end
        if cst.stage ~= "normal" or G.debug then log("status: " .. cokeLine()) end
    end

    runAutotest(m)
    local SP = G.soundProbe
    if SP and G.nowMs >= SP.nextAt then
        SP.n = SP.n + 1
        if SP.n > 40 then
            G.soundProbe = nil
            log("SOUND PROBE done")
        else
            N("PLAY_PAIN", ped, SP.n, 1.0, false)
            SP.text = "SOUND PROBE: " .. SP.n .. " / 40  (numpad * stops)"
            log("SOUND PROBE " .. SP.n)
            SP.nextAt = G.nowMs + 2500
        end
    end

    -- ---- which game bars are on screen (for the nicotine bar's row) ----
    if peekPressed() then G.peekUntil = G.realMs + CONFIG.hudPeekSec * 1000 end
    G.wheel = wheelOpen()
    if aiming or G.focusActive then G.meterSeen.focus = G.realMs end
    trackMeter("health", health, 0.5)
    trackMeter("focus", focus, 0.02)
    trackMeter("stamina", N("STAMINA_GET", ped), 0.02)

    -- ---- save ----
    G.saveTimer = G.saveTimer + dt
    if G.saveTimer >= CONFIG.saveEverySec and not G.autotest then
        G.saveTimer = 0
        saveCharacter()
    end

    -- ---- HUD bars: one per substance with a high, stacked under the game's ----
    local rdt = G.realDt
    local rows = hudRows()
    local barSnaps, stacked = {}, 0
    for i, spec in ipairs(BAR_SPECS) do
        if spec.enabled() then
            local snap = updateBar(spec, rows + stacked, rdt)
            snap.spec = i
            stacked = stacked + snap.alpha
            table.insert(barSnaps, snap)
        end
    end
    local nicBar = G.bars.nicotine
    local left = Core.buzzSecondsLeft(sim, "nicotine")

    -- ---- snapshot for the HUD (render thread cannot call natives) ----
    G.hud = {
        stage = st.stage,
        st = st,
        m = m,
        lungs = sim.lungs,
        heart = sim.heart,
        focus = focus,
        aiming = aiming,
        doses = sim.subs.nicotine.doses,
        puffs = G.session and G.session.puffs or 0,
        bar = { v = nicBar and nicBar.shown or 0, alpha = nicBar and nicBar.alpha or 0,
            kind = nicBar and nicBar.kind or "buzz", t = G.realMs, left = left,
            row = nicBar and nicBar.row or rows, rows = rows },
        bars = barSnaps,
        thc = thc,
        thcDoses = sim.subs.thc.doses,
        thcLeft = Core.buzzSecondsLeft(sim, "thc"),
        smoking = G.session and G.session.product or nil,
        jointIds = jointIdsText(),
        lastItem = G.lastSmoke and (G.lastSmoke.product .. " " .. tostring(itemKey(G.lastSmoke.item) or "no id")) or nil,
        probe = G.soundProbe and G.soundProbe.text or nil,
        subtitle = subtitleSnapshot(),
        checkup = G.checkupOffer,
        coke = cst,
        cokeLeft = Core.buzzSecondsLeft(sim, "cocaine"),
        cokeDoses = sim.subs.cocaine.doses,
        item = G.item,
        learned = (function()
            local n = 0
            for _ in pairs(G.learnedItems) do n = n + 1 end
            return n
        end)(),
    }
end

-- ------------------------------------------------------------------ HUD ----
local STAGE_COLOR = {
    normal = { 0.85, 0.85, 0.85 },
    buzz = { 0.45, 0.9, 0.45 },
    craving = { 0.95, 0.8, 0.3 },
    withdrawal = { 0.95, 0.3, 0.25 },
    overdose = { 0.7, 0.45, 0.95 },
}

local function yesNo(v)
    if v == nil then return "not tested yet" end
    return v and "yes" or "NO"
end

local function pct(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end

local function stageDetail(h)
    local st = h.st
    if h.stage == "buzz" then return " (" .. pct(math.min(st.buzz, 1)) .. ")" end
    if h.stage == "craving" then return " (" .. pct(st.craving) .. ")" end
    if h.stage == "withdrawal" then return " (" .. pct(st.withdrawal) .. ")" end
    if h.stage == "overdose" then return " (" .. pct(st.overdose) .. ")" end
    return ""
end

local function panelLines(h)
    local st, m = h.st, h.m
    local L = {}
    local function add(text, kind) table.insert(L, { text, kind or "text" }) end
    add("SUBSTANCES OVERHAUL v" .. VERSION .. "  -  debug", "title")
    add("STAGE: " .. stageName(h.stage) .. stageDetail(h), "stage")
    if G.autotest then
        add(string.format("AUTOTEST step %d/%d: %s", G.autotest.step, autotestSteps(), G.preset or ""), "warn")
    elseif G.preset then
        add("Last preset: " .. G.preset, "dim")
    end
    if G.frozen then add("Addiction clock FROZEN (NUMPAD0)", "warn") end
    add("Character: " .. tostring(G.char) .. (G.checkupNear and ("   near hospital " .. G.checkupNear) or ""), "dim")
    add("BODY", "head")
    add(string.format("Nicotine in blood   %.0f   (craving below %.0f)", st.level, st.threshold))
    add(string.format("Tolerance           %.0f/100 (a cig works %s)", st.tolerance, pct(st.effectiveness)))
    add(string.format("Dependence          %.0f/100", st.dependence))
    add(string.format("Lung damage         %.0f/100", h.lungs))
    add(string.format("Cigarettes smoked   %.1f%s", h.doses, h.puffs > 0 and h.smoking == "cigarette"
        and ("  (puffs now: " .. h.puffs .. ")") or ""))
    local t = h.thc
    add(string.format("THC: %s   level %.0f   tolerance %.0f   dependence %.0f",
        t.stage == "overdose" and "Greening out" or t.stage == "buzz" and "High" or stageName(t.stage),
        t.level, t.tolerance, t.dependence), t.stage ~= "normal" and "warn" or "text")
    add(string.format("Joints smoked       %.1f%s   high %s (%d s left)", h.thcDoses,
        h.puffs > 0 and h.smoking == "joint" and ("  (puffs now: " .. h.puffs .. ")") or "",
        pct(math.min(t.buzz, 1.5)), math.floor(h.thcLeft + 0.5)))
    add("Joint item ids: " .. h.jointIds .. (h.lastItem and ("   last smoke: " .. h.lastItem) or ""), "dim")
    add("EFFECTS NOW", "head")
    add(string.format("Focus drain speed   x%.2f   refills by itself: %s", m.focusDrainMult, m.focusRegen and "yes" or "NO"))
    add(string.format("High strength       %s   (kick %.0f, needs %.0f)", pct(st.buzz), st.rush, st.kickNeeded))
    add(string.format("High time left      %d s   (bar %s, row %d)", math.floor(h.bar.left + 0.5), pct(h.bar.v), h.bar.rows))
    add(string.format("Focus bar           %s / %s", h.focus and string.format("%.1f", h.focus) or "-",
        G.focusMax and string.format("%.0f", G.focusMax) or "?"))
    add(string.format("Shaking hands       %s%s", pct(m.aimTremor), h.aiming and "  (aiming)" or ""))
    add(string.format("Drunk walk          %s   camera sway %s", pct(m.dizziness), pct(m.sway)))
    add(string.format("Coughs per minute   %.1f", m.coughPerMin))
    add(string.format("Stamina regen       x%.2f   use x%.2f   health regen x%.2f", m.staminaRechargeMult, m.staminaDepletionMult, m.healthRechargeMult))
    local c = h.coke
    if c then
        add("COCAINE: " .. stageName(c.stage) .. (c.stage == "buzz" and (" (" .. pct(math.min(c.buzz, 1)) .. ")")
            or c.stage == "crash" and (" (" .. pct(c.crash) .. ")")
            or c.stage == "craving" and (" (" .. pct(c.craving) .. ")")
            or c.stage == "withdrawal" and (" (" .. pct(c.withdrawal) .. ")")
            or c.stage == "overdose" and (" (" .. pct(c.overdose) .. ")") or ""), "head")
        add(string.format("Cocaine in blood    %.0f   (craving below %.0f)", c.level, c.threshold))
        add(string.format("Tolerance           %.0f/100 (a bag works %s)", c.tolerance, pct(c.effectiveness)))
        add(string.format("Dependence          %.0f/100 (last bag +%.1f)", c.dependence, c.lastRoll or 0))
        add(string.format("High time left      %d s   bags %.0f", math.floor(h.cokeLeft + 0.5), h.cokeDoses))
        add(string.format("Health drain        %.2f/s", m.healthDrainPerSec))
        add(string.format("Heart damage        %.0f/100   chest pains %.2f/min", h.heart or 0, m.chestPainPerMin))
        add("Item in hand: " .. (h.item and (tostring(h.item.id) .. " " .. tostring(h.item.kind or "?")) or "-")
            .. "   learned items: " .. h.learned, "dim")
    end
    add("DOES IT WORK IN YOUR GAME?", "head")
    add("Health refund: " .. yesNo(G.healthSetWorks) .. "   Focus control: " .. yesNo(G.focusWritesOk))
    add("Drunk walk: " .. yesNo(G.drunkWorks))
    add("KEYS (panel open)", "head")
    add("NUMPAD1 clean  2 buzz  3 craving  4 withdrawal", "dim")
    add("NUMPAD5 severe withdrawal  6 overdose", "dim")
    add("NUMPAD7 heavy smoker  8 wrecked lungs", "dim")
    add("NUMPAD9 autotest   0 freeze   HOME smoke   END close", "dim")
    add("INSERT cocaine bag   DELETE+INSERT next cocaine stage   DELETE+HOME reset", "dim")
    add("NUMPAD * sound probe (find a cough sound)", "dim")
    add("PAGEUP test joint   PAGEDOWN last smoke was a joint / cigarette", "dim")
    add("DELETE + PAGEDOWN joint stages (high, greening out, craving, withdrawal, clean)", "dim")
    add("NUMPAD / guided test (then NUMPAD + start/end, - redo/skip)" .. (Test.active and "  [ON]" or ""), "dim")
    add(string.format("NUMPAD . language: %s%s   (game id %s)", langChoice,
        langChoice == "auto" and (" = " .. langCurrent) or "", tostring(gameLangId)), "dim")
    return L
end

local function drawBar(b, w, hgt)
    if not CONFIG.bar or not b or b.alpha <= 0.01 then return end
    local spec = BAR_SPECS[b.spec] or BAR_SPECS[1]
    local s = hgt / 1080
    local x = CONFIG.barX * s
    local y = (CONFIG.barY + b.row * CONFIG.barRowStep) * s
    local bw, bh = CONFIG.barWidth * s, CONFIG.barHeight * s
    local o = math.max(1, CONFIG.barOutline * s)
    local c = spec.color()
    if b.kind == "overdose" then c = spec.overdoseColor() end
    if b.kind == "withdrawal" or b.kind == "craving" then c = CONFIG.barWithdrawalColor end
    local r, g, bl = c[1] / 255, c[2] / 255, c[3] / 255
    local a = b.alpha
    local fa = a
    if b.kind ~= "withdrawal" and b.kind ~= "craving" and b.v < CONFIG.barBlinkBelow then
        fa = a * (0.65 + 0.35 * math.cos(b.t / 1000 * math.pi * 4))
    end
    if CONFIG.barIcon then
        -- dark round badge with a small icon, like the game's
        local d = CONFIG.barIconSize * s
        local cx, cy = CONFIG.barIconX * s, y + bh / 2
        vise.ui.draw_rect(cx - d / 2, cy - d / 2, d, d, 0.22, 0.22, 0.25, a * 0.85, d / 2)
        spec.icon(cx, cy, d, a, r, g, bl, fa)
    end
    -- outline, empty part (the colour, darker), then the filled part
    vise.ui.draw_rect(x, y, bw, bh, 0.12, 0.12, 0.17, a * 0.9)
    if b.kind == "withdrawal" then
        -- empty bar pulsing red, three beats per flash
        local pulse = 0.5 + 0.5 * math.cos(b.t / 1000 * math.pi * 3)
        local k = 0.35 + 0.65 * pulse
        vise.ui.draw_rect(x + o, y + o, bw - 2 * o, bh - 2 * o, r * k, g * k, bl * k, a * 0.9)
    elseif b.kind == "craving" then
        -- one soft red beat
        local k = 0.3 + 0.4 * math.sin(math.min(1, (b.t % 1000) / 1000) * math.pi)
        vise.ui.draw_rect(x + o, y + o, bw - 2 * o, bh - 2 * o, r * k, g * k, bl * k, a * 0.8)
    else
        vise.ui.draw_rect(x + o, y + o, bw - 2 * o, bh - 2 * o, r * 0.5, g * 0.45, bl * 0.5, a * 0.85)
    end
    if b.v > 0.002 then
        vise.ui.draw_rect(x + o, y + o, (bw - 2 * o) * math.min(b.v, 1), bh - 2 * o, r, g, bl, fa)
    end
end

local function drawSubtitle(sub, w, hgt)
    if not sub then return end
    local tw = 0
    if vise.ui.measure_text then
        local ok, mw = pcall(vise.ui.measure_text, sub.text)
        if ok and type(mw) == "number" then tw = mw end
    end
    if tw <= 0 then tw = #sub.text * 9 end
    local x = (w - tw) / 2
    local y = hgt * CONFIG.subtitleY
    local a = sub.alpha
    for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 1, 1 } }) do
        vise.ui.draw_text(x + d[1] * 1.5, y + d[2] * 1.5, sub.text, 0, 0, 0, a * 0.8)
    end
    vise.ui.draw_text(x, y, sub.text, 1, 1, 1, a)
end

-- Guided test session: what to do now, top centre.
local function drawTestBanner(t, w, hgt)
    if not t then return end
    local k = hgt / 1080
    local bw, bh = 760 * k, 56 * k
    local x, y = (w - bw) / 2, 18 * k
    vise.ui.draw_rect(x, y, bw, bh, 0, 0, 0, 0.72, 5 * k)
    if t.open then vise.ui.draw_rect(x, y + bh - 4 * k, bw, 4 * k, 0.4, 0.9, 0.4, 0.95) end
    vise.ui.draw_text(x + 14 * k, y + 7 * k, t.title, 1, 0.85, 0.4, 1)
    local r, g, b = 0.85, 0.85, 0.85
    if t.open then r, g, b = 0.5, 1, 0.5 end
    vise.ui.draw_text(x + 14 * k, y + 29 * k, t.hint, r, g, b, 1)
end

-- Our own check-up prompt (only when the game's prompt is not available).
local function drawCheckupOffer(c, w, hgt)
    if not c then return end
    local k = hgt / 1080
    local bw, bh = 300 * k, 58 * k
    local x, y = w - bw - 40 * k, hgt * 0.72
    vise.ui.draw_rect(x, y, bw, bh, 0, 0, 0, 0.6, 4 * k)
    vise.ui.draw_text(x + 14 * k, y + 8 * k, c.text, 1, 1, 1, 1)
    vise.ui.draw_text(x + 14 * k, y + 30 * k, c.hold, 0.85, 0.85, 0.85, 1)
    if c.progress > 0 then
        vise.ui.draw_rect(x, y + bh - 4 * k, bw * math.min(c.progress, 1), 4 * k, 1, 1, 1, 0.9)
    end
end

if vise.ui and vise.ui.on_hud then
    vise.ui.on_hud(function()
        local w, hgt = vise.ui.viewport_size()
        if not w or w <= 0 then return end
        local fade = G.fade
        local h = G.hud
        drawTestBanner(G.testHud, w, hgt)
        if not h then
            if fade > 0 then vise.ui.draw_rect(0, 0, w, hgt, 0, 0, 0, fade) end
            return
        end
        for _, b in ipairs(h.bars or {}) do drawBar(b, w, hgt) end
        drawCheckupOffer(h.checkup, w, hgt)
        if h.probe then
            vise.ui.draw_rect(w * 0.5 - 260, hgt * 0.12 - 6, 520, 30, 0, 0, 0, 0.7, 4)
            vise.ui.draw_text(w * 0.5 - 250, hgt * 0.12, h.probe, 1, 0.85, 0.4, 1)
        end

        if G.debug then
            local lines = panelLines(h)
            local pw = 430
            local x, y = w - pw - 16, hgt * 0.18
            vise.ui.draw_rect(x - 10, y - 8, pw + 10, #lines * 18 + 14, 0, 0, 0, 0.7, 6)
            for i, l in ipairs(lines) do
                local text, kind = l[1], l[2]
                local r, g, b = 1, 1, 1
                if kind == "title" then r, g, b = 0.6, 0.8, 1
                elseif kind == "stage" then
                    local c = STAGE_COLOR[h.stage] or STAGE_COLOR.normal
                    r, g, b = c[1], c[2], c[3]
                elseif kind == "head" then r, g, b = 1, 0.85, 0.4
                elseif kind == "warn" then r, g, b = 1, 0.5, 0.3
                elseif kind == "dim" then r, g, b = 0.7, 0.7, 0.7 end
                vise.ui.draw_text(x, y + (i - 1) * 18, text, r, g, b, 0.95)
            end
        end
        if fade > 0 then vise.ui.draw_rect(0, 0, w, hgt, 0, 0, 0, fade) end
        drawSubtitle(h.subtitle, w, hgt)
    end)
end

-- ------------------------------------------------------------ LIFECYCLE ----
vise.on_tick(function(dt)
    local ok, err = pcall(tick, dt)
    if not ok then
        logOnce("tick:" .. tostring(err), "tick error: " .. tostring(err))
    end
end)

vise.on_unload(function(reason)
    if G.autotest then
        local A = G.autotest
        G.autotest = nil
        sim = Core.new(Data)
        Core.load(sim, A.saved)
    end
    saveCharacter()
    if reason ~= "shutdown" then
        pcall(restoreAll)
        pcall(removePrompt)
    end
end)

-- Other mods (or a future menu) can poke us.
vise.events.on("substances:use", function(payload)
    local product = type(payload) == "table" and payload.product or "cigarette"
    if Data.products[product] then
        Core.use(sim, product)
    end
end)

log("v" .. VERSION .. " loaded. Progress is per character (loaded when you take control). END = debug panel.")
