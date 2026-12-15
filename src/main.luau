-- ============================================================================
-- Substances Overhaul (GTA VI, VISE Luau) - v0.3: cigarettes
--
-- Smoking stops being "a bit of Focus and a bit less health":
--   * Short buzz: Focus drains slower, boosted Focus, steadier hands.
--   * Tolerance: each cigarette works a little less.
--   * Dependence: if you don't smoke, craving and then withdrawal
--     (shaky aim, and Focus cuts out after a few seconds).
--   * Chain smoking: dizziness.
--   * Lungs: damage builds up -> coughing, slower stamina and health regen.
--
-- You smoke with the game's own inventory cigarette. Each puff costs a few
-- health points; the mod recognises that pattern, gives most of that health
-- back, and counts the cigarette.
--
-- Keys (change them below):
--   END           show/hide the debug panel
--   HOME          "test" smoke without a cigarette
--   DELETE + HOME reset all progress
-- ============================================================================

-- ---------------------------------------------------------------- CONFIG ----
local CONFIG = {
    debugKey = "END",
    testSmokeKey = "HOME",
    resetModifierKey = "DELETE",

    -- "auto" follows the game's language. Or force one: "en", "es", "pt",
    -- "fr", "de", "it", "pl", "ru".
    language = "auto",
    showHud = true,          -- small status label
    showDebugAtStart = false,
    messages = true,         -- character thoughts on screen

    -- How much of the game's own health loss from smoking we give back.
    -- 0.85 = the immediate loss stays at 15%; the real cost is the long-term damage.
    vanillaHealthRefund = 0.85,

    -- Detecting the game's cigarette: a "smoking session" of small health
    -- drops (puffs). The game takes 3 health per puff, with pauses of up to a
    -- few seconds (longer if you walk), and raises Focus at the end.
    autoDetect = true,
    puffMaxDrop = 6,         -- a puff costs at most this much health
    sessionGapMs = 9000,     -- no puff for this long = the session is over
    liveRefundFrom = 2,      -- start giving health back from this puff on
    puffsToConfirm = 5,      -- without a Focus rise, this many puffs = a cigarette
    detectFocusRise = 0.5,   -- a Focus rise during a session confirms it
    detectCooldownMs = 8000, -- never count two cigarettes closer than this

    -- In withdrawal you cannot hold Focus for long: it cuts out after
    -- focusHoldMaxSec at the start of withdrawal, down to focusHoldMinSec at full.
    focusHoldMaxSec = 8,
    focusHoldMinSec = 2,

    -- Tremor and dizziness (amplitude of the game's camera shake).
    tremorMaxAmplitude = 0.6,
    dizzinessMaxAmplitude = 0.5,
    coughShakeAmplitude = 0.4,

    saveEverySec = 15,
}

-- --------------------------------------------------------------- MODULES ----
local Data = require("substances_data")
local Core = require("substances_core")
local Lang = require("substances_lang")

local TAG = "[SubstancesOverhaul] "
local VERSION = "0.3"
local HAND_SHAKE = 0xEC6AA82D   -- JOAAT32("HAND_SHAKE"), verified in 1.0.2.1
local DRUNK_SHAKE = 0x38208C89  -- JOAAT32("DRUNK_SHAKE"), verified in 1.0.2.1
local FOCUS_SLOT = 0            -- Focus = special ability slot 0 (as vise-menu uses it)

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
    FOCUS_GET = { "0xCB46515410D66217", "h,i32->f32" },
    FOCUS_CHANGE = { "0x8C63A2329E25363C", "h,i32,f32,b,b->" },
    FOCUS_SET = { "0x74C5D2DAF356C98E", "h,i32,f32->" },
    FOCUS_BOOST = { "0x21568C7116B0B85B", "h,b,b->" },
    FOCUS_ACTIVE = { "PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b" },
    FOCUS_DEACTIVATE = { "PLAYER::_SPECIAL_ABILITY_DEACTIVATE", "h,i32,b->" },
    STAMINA_RECHARGE = { "0xC5754B5BCBA36066", "h,f32->" },
    HEALTH_RECHARGE = { "0x57C5EAAF21E4E6F8", "h,f32->" },
    SHAKE = { "CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->" },
    SHAKE_AMP = { "CAMERA::SET_GAMEPLAY_CAM_SHAKE_AMPLITUDE", "f32->" },
    SHAKE_STOP = { "CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->" },
}

-- ------------------------------------------------------- SAFE NATIVE CALL ----
-- A native that keeps failing is switched off (logged once) so the mod never
-- spams errors or breaks the rest.
local natFails = {}
local natOff = {}

local function N(key, ...)
    if natOff[key] then return nil end
    local spec = NAT[key]
    local ok, a, b = pcall(vise.native.call, spec[1], spec[2], ...)
    if ok then
        natFails[key] = 0
        return a, b
    end
    natFails[key] = (natFails[key] or 0) + 1
    if natFails[key] >= 5 then
        natOff[key] = true
        vise.log(TAG .. "native disabled after 5 errors: " .. key .. " (" .. tostring(a) .. ")")
    end
    return nil
end

local NULL_U64 = "0x0000000000000000"

local function logOnce(flags, key, text)
    if not flags[key] then
        flags[key] = true
        vise.log(TAG .. text)
    end
end
local onceFlags = {}

-- ------------------------------------------------------------------ RNG ----
local rngState = 12345
local function rand()
    rngState = (rngState * 1103515245 + 12345) % 2147483648
    return rngState / 2147483648
end

-- ---------------------------------------------------------------- STATE ----
local sim = Core.new(Data)
Core.load(sim, vise.storage.get("state"))

local tr = Lang.make("en")
local langResolved = false

local G = {
    ped = nil,
    pid = 0,
    lastTimer = nil,
    lastHealth = nil,
    lastFocus = nil,
    focusOk = false,
    nowMs = 0,
    tLastSmoke = -1e9,
    session = nil,         -- current smoking session (see trackPuffs)
    focusActiveSince = nil,
    focusLostMsgAt = -1e9,
    tFocusRise = -1e9,
    -- what works in this game build (learned while playing)
    healthSetWorks = nil,  -- nil = unknown, true/false after the first try
    pendingHealthCheck = nil,
    focusDownWorks = nil,
    pendingFocusCheck = nil,
    boostOurs = false,
    shakeKind = nil,       -- "tremor" | "dizzy" | "cough" | nil
    applied = {},          -- last values sent to the game
    stage = "normal",
    saveTimer = 0,
    msgCooldown = 0,
    debug = CONFIG.showDebugAtStart,
    hud = nil,             -- snapshot for the render thread
    dead = false,
}

-- ------------------------------------------------------------- MESSAGES ----
local function say(text)
    vise.log(TAG .. text)
    if not CONFIG.messages then return end
    if vise.gameui and vise.gameui.available and vise.gameui.available() then
        pcall(vise.gameui.notice, "tip", nil, text, nil, 4)
    end
end

local function pick(list)
    if type(list) ~= "table" then return tostring(list) end
    return list[1 + math.floor(rand() * #list)]
end

local function resolveLanguage()
    if langResolved then return end
    langResolved = true
    local lang = CONFIG.language
    if lang == "auto" then
        local id = N("GET_LANGUAGE")
        lang = Lang.fromGameId(id) or "en"
        vise.log(TAG .. "game language id " .. tostring(id) .. " -> " .. lang
            .. (Lang.fromGameId(id) and "" or " (unknown id, using English; please report it)"))
    end
    tr = Lang.make(lang)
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
-- Raising Focus works with the game's "change meter" call. Lowering it needs
-- the "set meter" call; if that does not work in this build, the effects that
-- lower Focus switch themselves off.
local function changeFocus(ped, cur, delta)
    if delta > 0 then
        N("FOCUS_CHANGE", ped, FOCUS_SLOT, delta, true, false)
    elseif delta < 0 then
        if G.focusDownWorks == false then return end
        local target = math.max(0, cur + delta)
        N("FOCUS_SET", ped, FOCUS_SLOT, target)
        if G.focusDownWorks == nil then
            G.pendingFocusCheck = { expect = target, from = cur }
        end
    end
end

-- ---------------------------------------------------------------- SMOKE ----
local function onSmoke(source)
    local before = Core.status(sim, "nicotine")
    local r = Core.use(sim, "cigarette")
    G.tLastSmoke = G.nowMs
    vise.log(TAG .. string.format("cigarette (%s): effect %.0f%%, nicotine %.0f",
        source, r.effectiveness * 100, Core.status(sim, "nicotine").level))
    if r.overdose then
        say(pick(tr("overdose")))
    elseif before.stage == "withdrawal" or before.stage == "craving" then
        say(pick(tr("relief")))
    elseif r.effectiveness < 0.55 then
        say(pick(tr("buzzWeak")))
    else
        say(pick(tr("buzz")))
    end
    G.msgCooldown = 20
    vise.events.emit("substances:used", { product = "cigarette", effectiveness = r.effectiveness })
end

-- A smoking session: { start, lastPuff, puffs, lost, refunded }.
local function refundSession(ped, S)
    local due = math.floor(S.lost * CONFIG.vanillaHealthRefund + 0.5)
    local owed = due - S.refunded
    if owed > 0 then
        giveHealth(ped, owed)
        S.refunded = due
    end
end

local function closeSession(ped, confirmed)
    local S = G.session
    G.session = nil
    if not S then return end
    if confirmed then
        refundSession(ped, S)
        if G.nowMs - G.tLastSmoke >= CONFIG.detectCooldownMs then
            onSmoke("game")
        end
    elseif S.refunded > 0 then
        -- Not a cigarette after all: take back what we gave.
        local hp = N("GET_ENTITY_HEALTH", ped)
        if hp then
            local v = math.max(1, hp - S.refunded)
            N("SET_ENTITY_HEALTH", ped, v, NULL_U64, NULL_U64, false, false)
            G.lastHealth = v
        end
        vise.log(TAG .. "small damage was not a cigarette (" .. S.puffs .. " drops)")
    end
end

-- Called every tick with the current health.
local function trackPuffs(ped, health)
    if not health or not G.lastHealth then return end
    local drop = G.lastHealth - health

    if drop > 0 and drop <= CONFIG.puffMaxDrop then
        local S = G.session
        if not S then
            S = { start = G.nowMs, lastPuff = G.nowMs, puffs = 0, lost = 0, refunded = 0 }
            G.session = S
        end
        S.puffs = S.puffs + 1
        S.lost = S.lost + drop
        S.lastPuff = G.nowMs
        if S.puffs >= CONFIG.liveRefundFrom then
            refundSession(ped, S)
        end
    elseif drop > CONFIG.puffMaxDrop and G.session then
        -- Real damage (shot, fall...) interrupts: close what we have.
        closeSession(ped, G.session.puffs >= CONFIG.puffsToConfirm)
        return
    end

    local S = G.session
    if not S then return end
    if G.tFocusRise >= S.start and S.puffs >= 2 then
        closeSession(ped, true)
    elseif G.nowMs - S.lastPuff >= CONFIG.sessionGapMs then
        closeSession(ped, S.puffs >= CONFIG.puffsToConfirm)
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
        G.applied.shakeAmp = amp
    else
        setIfChanged("shakeAmp", amp, 0.05, function(v) N("SHAKE_AMP", v) end)
    end
end

local function restoreAll()
    stopShake()
    if G.ped then
        if G.boostOurs then N("FOCUS_BOOST", G.ped, false, false) end
        N("STAMINA_RECHARGE", G.ped, 1.0)
        N("HEALTH_RECHARGE", G.ped, 1.0)
    end
    G.boostOurs = false
    G.applied = {}
end

-- Checks whether our health / Focus writes actually took effect.
local function verifyWrites(health, focus)
    local hc = G.pendingHealthCheck
    if hc and G.nowMs - hc.at >= 100 then
        G.healthSetWorks = health ~= nil and health >= hc.expect - 1
        vise.log(TAG .. "health refund " .. (G.healthSetWorks and "works" or "does NOT work in this build"))
        G.pendingHealthCheck = nil
    end
    local fc = G.pendingFocusCheck
    if fc and focus then
        G.focusDownWorks = focus <= fc.from - 0.01
        vise.log(TAG .. "lowering Focus " .. (G.focusDownWorks and "works" or "does NOT work in this build"))
        G.pendingFocusCheck = nil
    end
end

-- One game tick.
local function tick(dtHost)
    if not vise.native.available() then return end

    local ped = N("PLAYER_PED_ID")
    if not ped or not vise.native.handle_valid(ped) then return end
    resolveLanguage()
    if G.ped ~= ped then
        -- New ped (protagonist switch, respawn): reset our applied values.
        G.ped = ped
        G.applied = {}
        G.lastHealth = nil
        G.lastFocus = nil
        G.boostOurs = false
        G.session = nil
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

    -- Death: keep the addiction, but do nothing to a dead player.
    local dead = N("IS_PLAYER_DEAD", G.pid) == true
    if dead then
        if not G.dead then restoreAll() end
        G.dead = true
        G.lastHealth, G.lastFocus = nil, nil
        G.session = nil
        return
    end
    G.dead = false

    Core.update(sim, dt)

    -- ---- read the player ----
    local health = N("GET_ENTITY_HEALTH", ped)
    G.focusOk = N("FOCUS_ENABLED", ped, FOCUS_SLOT) == true
    local focus = G.focusOk and N("FOCUS_GET", ped, FOCUS_SLOT) or nil
    verifyWrites(health, focus)

    -- ---- detect the game's own cigarette ----
    local smokedBefore = G.tLastSmoke
    if CONFIG.autoDetect then
        if focus and G.lastFocus and focus - G.lastFocus >= CONFIG.detectFocusRise then
            G.tFocusRise = G.nowMs
        end
        trackPuffs(ped, health)
        health = N("GET_ENTITY_HEALTH", ped) or health
    end

    -- ---- keys ----
    if vise.input.just_pressed(CONFIG.testSmokeKey) then
        if vise.input.is_down(CONFIG.resetModifierKey) then
            sim = Core.new(Data)
            vise.storage.set("state", Core.serialize(sim))
            say(tr("reset"))
        else
            onSmoke("key")
        end
    end
    if vise.input.just_pressed(CONFIG.debugKey) then
        G.debug = not G.debug
    end
    local smokedNow = G.tLastSmoke ~= smokedBefore

    local m = Core.modifiers(sim)

    -- ---- Focus: drain speed and natural regen ----
    if focus and G.lastFocus and not smokedNow then
        local delta = focus - G.lastFocus
        local correction = 0
        if delta < 0 and delta > -30 then
            -- Draining: scale how fast.
            correction = delta * (m.focusDrainMult - 1)
        elseif delta > 0 and delta < 2 and not m.focusRegen then
            -- Slow natural refill: blocked while craving.
            correction = -delta
        end
        if math.abs(correction) > 0.0005 then
            changeFocus(ped, focus, correction)
            focus = N("FOCUS_GET", ped, FOCUS_SLOT) or focus
        end
    end
    G.lastFocus = focus
    G.lastHealth = health

    -- ---- Focus boost during the buzz ----
    if m.focusBoost and not G.boostOurs then
        N("FOCUS_BOOST", ped, true, false)
        G.boostOurs = true
    elseif not m.focusBoost and G.boostOurs then
        N("FOCUS_BOOST", ped, false, false)
        G.boostOurs = false
    end

    -- ---- withdrawal: Focus cuts out early ----
    local stNow = Core.status(sim, "nicotine")
    local active = G.focusOk and N("FOCUS_ACTIVE", ped, FOCUS_SLOT) == true
    if active then
        G.focusActiveSince = G.focusActiveSince or G.nowMs
        if stNow.withdrawal > 0.15 then
            local hold = CONFIG.focusHoldMaxSec
                - (CONFIG.focusHoldMaxSec - CONFIG.focusHoldMinSec) * stNow.withdrawal
            if G.nowMs - G.focusActiveSince >= hold * 1000 then
                N("FOCUS_DEACTIVATE", ped, FOCUS_SLOT, false)
                G.focusActiveSince = nil
                if G.nowMs - G.focusLostMsgAt > 30000 then
                    say(pick(tr("focusLost")))
                    G.focusLostMsgAt = G.nowMs
                end
            end
        end
    else
        G.focusActiveSince = nil
    end

    -- ---- stamina and health regen ----
    setIfChanged("stamRe", m.staminaRechargeMult, 0.02, function(v) N("STAMINA_RECHARGE", ped, v) end)
    setIfChanged("hpRe", m.healthRechargeMult, 0.02, function(v) N("HEALTH_RECHARGE", ped, v) end)

    -- ---- tremor while aiming, dizziness otherwise ----
    local aiming = N("IS_PLAYER_FREE_AIMING", G.pid) == true
    if G.shakeKind ~= "cough" then
        if aiming and m.aimTremor > 0.02 then
            applyShake("tremor", HAND_SHAKE, m.aimTremor * CONFIG.tremorMaxAmplitude)
        elseif m.dizziness > 0.02 then
            applyShake("dizzy", DRUNK_SHAKE, m.dizziness * CONFIG.dizzinessMaxAmplitude)
        else
            stopShake()
        end
    end

    -- ---- cough ----
    if m.coughPerMin > 0 and G.shakeKind == nil and rand() < m.coughPerMin * dt / 60 then
        say(tr("cough"))
        N("SHAKE", HAND_SHAKE, CONFIG.coughShakeAmplitude)
        G.shakeKind = "cough"
        vise.timer.after(700, function()
            if G.shakeKind == "cough" then stopShake() end
        end)
    end

    -- ---- stage messages ----
    local st = Core.status(sim, "nicotine")
    G.msgCooldown = math.max(0, G.msgCooldown - dt)
    if st.stage ~= G.stage then
        if G.msgCooldown <= 0 and (st.stage == "craving" or st.stage == "withdrawal" or st.stage == "overdose") then
            say(pick(tr(st.stage)))
            G.msgCooldown = 30
        end
        vise.log(TAG .. "stage: " .. G.stage .. " -> " .. st.stage)
        G.stage = st.stage
    end

    -- ---- save ----
    G.saveTimer = G.saveTimer + dt
    if G.saveTimer >= CONFIG.saveEverySec then
        G.saveTimer = 0
        vise.storage.set("state", Core.serialize(sim))
    end

    -- ---- snapshot for the HUD (render thread cannot call natives) ----
    G.hud = {
        stage = st.stage,
        label = tr("hud_" .. st.stage),
        level = st.level,
        threshold = st.threshold,
        tolerance = st.tolerance,
        dependence = st.dependence,
        effectiveness = st.effectiveness,
        lungs = sim.lungs,
        buzz = st.buzz,
        withdrawal = st.withdrawal,
        focus = focus,
        focusOk = G.focusOk,
        drain = m.focusDrainMult,
        tremor = m.aimTremor,
        aiming = aiming,
        doses = sim.subs.nicotine.doses,
        puffs = G.session and G.session.puffs or 0,
        healthSet = G.healthSetWorks,
        focusDown = G.focusDownWorks,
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
    if v == nil then return "?" end
    return v and "yes" or "no"
end

if vise.ui and vise.ui.on_hud then
    vise.ui.on_hud(function()
        local h = G.hud
        if not h then return end
        local w, hgt = vise.ui.viewport_size()
        if w <= 0 then return end
        local x, y = w - 260, hgt * 0.30

        if CONFIG.showHud and (h.stage ~= "normal" or h.dependence >= 10) then
            local c = STAGE_COLOR[h.stage] or STAGE_COLOR.normal
            vise.ui.draw_rect(x - 8, y - 4, 250, 26, 0, 0, 0, 0.45, 6)
            vise.ui.draw_text(x, y, h.label, c[1], c[2], c[3], 1)
            y = y + 30
        end

        if G.debug then
            local lines = {
                string.format("Substances Overhaul v%s", VERSION),
                string.format("stage       %s", h.stage),
                string.format("nicotine    %.1f  (needs %.1f)", h.level, h.threshold),
                string.format("tolerance   %.1f  effect %.0f%%", h.tolerance, h.effectiveness * 100),
                string.format("dependence  %.1f", h.dependence),
                string.format("lungs       %.1f", h.lungs),
                string.format("buzz %.2f  withdrawal %.2f", h.buzz, h.withdrawal),
                string.format("Focus %s  drain x%.2f", h.focusOk and string.format("%.1f", h.focus or 0) or "n/a", h.drain),
                string.format("tremor %.2f%s", h.tremor, h.aiming and " (aiming)" or ""),
                string.format("cigarettes %d  puffs now %d", h.doses, h.puffs),
                string.format("health refund works: %s", yesNo(h.healthSet)),
                string.format("Focus lowering works: %s", yesNo(h.focusDown)),
            }
            vise.ui.draw_rect(x - 8, y - 4, 250, #lines * 18 + 8, 0, 0, 0, 0.6, 6)
            for i, line in ipairs(lines) do
                vise.ui.draw_text(x, y + (i - 1) * 18, line, 1, 1, 1, 0.95)
            end
        end
    end)
end

-- ------------------------------------------------------------ LIFECYCLE ----
vise.on_tick(function(dt)
    local ok, err = pcall(tick, dt)
    if not ok then
        logOnce(onceFlags, "tick:" .. tostring(err), "tick error: " .. tostring(err))
    end
end)

vise.on_unload(function(reason)
    vise.storage.set("state", Core.serialize(sim))
    if reason ~= "shutdown" then
        pcall(restoreAll)
    end
end)

-- Other mods (or a future menu) can poke us.
vise.events.on("substances:use", function(payload)
    local product = type(payload) == "table" and payload.product or "cigarette"
    if Data.products[product] then
        Core.use(sim, product)
    end
end)

vise.log(TAG .. "v" .. VERSION .. " loaded. Saved nicotine: " .. string.format("%.1f", sim.subs.nicotine.level)
    .. ", dependence " .. string.format("%.1f", sim.subs.nicotine.dependence))
