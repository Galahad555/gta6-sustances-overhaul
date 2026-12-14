-- ============================================================================
-- Substances Overhaul (GTA VI, VISE Luau) - v0.1: cigarettes
--
-- Smoking stops being "a bit of Focus and a bit less health":
--   * Short buzz: Focus drains slower, boosted Focus, steadier aim.
--   * Tolerance: each cigarette works a little less.
--   * Dependence: if you don't smoke, craving and then withdrawal
--     (shaky aim, Focus drains twice as fast and does not refill by itself).
--   * Chain smoking: dizziness.
--   * Lungs: damage builds up -> coughing, slower stamina and health regen.
--
-- You smoke with the game's own inventory cigarette: the mod detects it
-- because the game raises your Focus and lowers your health at the same time.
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

    language = "en",         -- "en" or "es"
    showHud = true,          -- small status label
    showDebugAtStart = false,
    messages = true,         -- character thoughts on screen

    -- How much of the game's own health loss from smoking we give back.
    -- 0.85 = the immediate loss stays at 15%; the real cost is the long-term damage.
    vanillaHealthRefund = 0.85,

    -- Detecting the game's cigarette.
    autoDetect = true,
    detectFocusRise = 0.5,   -- minimum Focus rise (0..100 scale)
    detectHealthDrop = 1,    -- minimum health loss
    detectWindowMs = 4000,   -- both must happen within this window
    detectCooldownMs = 8000, -- never count two cigarettes closer than this

    -- Tremor and dizziness (amplitude of the game's camera shake).
    tremorMaxAmplitude = 1.6,
    dizzinessMaxAmplitude = 1.2,

    saveEverySec = 15,
}

-- --------------------------------------------------------------- MODULES ----
local Data = require("substances_data")
local Core = require("substances_core")

local TAG = "[SubstancesOverhaul] "
local HAND_SHAKE = 0xEC6AA82D   -- JOAAT32("HAND_SHAKE"), verified in 1.0.2.1
local DRUNK_SHAKE = 0x38208C89  -- JOAAT32("DRUNK_SHAKE"), verified in 1.0.2.1
local FOCUS_SLOT = 0            -- Focus = special ability slot 0 (as vise-menu uses it)

-- Natives by hash where the trainer (vise-menu) already uses them.
local NAT = {
    PLAYER_PED_ID = { "PLAYER::PLAYER_PED_ID", "->h" },
    GET_PLAYER_INDEX = { "PLAYER::GET_PLAYER_INDEX", "->i32" },
    IS_PLAYER_DEAD = { "PLAYER::IS_PLAYER_DEAD", "i32->b" },
    IS_PLAYER_FREE_AIMING = { "PLAYER::IS_PLAYER_FREE_AIMING", "i32->b" },
    GET_GAME_TIMER = { "MISC::GET_GAME_TIMER", "->i32" },
    GET_ENTITY_HEALTH = { "ENTITY::GET_ENTITY_HEALTH", "h->i32" },
    GET_PED_MAX_HEALTH = { "0x17CDB10CB8FF5BE9", "h->i32" },
    SET_ENTITY_HEALTH = { "ENTITY::SET_ENTITY_HEALTH", "h,i32,u64,u64,b,b->" },
    FOCUS_ENABLED = { "0xA062B76B21937A68", "h,i32->b" },
    FOCUS_GET = { "0xCB46515410D66217", "h,i32->f32" },
    FOCUS_CHANGE = { "0x8C63A2329E25363C", "h,i32,f32,b,b->" },
    FOCUS_BOOST = { "0x21568C7116B0B85B", "h,b,b->" },
    STAMINA_RECHARGE = { "0xC5754B5BCBA36066", "h,f32->" },
    HEALTH_RECHARGE = { "0x57C5EAAF21E4E6F8", "h,f32->" },
    INACCURACY = { "PLAYER::_SET_PLAYER_SHOT_INACCURACY_MODIFIER", "i32,f32->" },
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

-- ------------------------------------------------------------------ RNG ----
local rngState = 12345
local function rand()
    rngState = (rngState * 1103515245 + 12345) % 2147483648
    return rngState / 2147483648
end

-- ---------------------------------------------------------------- STATE ----
local sim = Core.new(Data)
Core.load(sim, vise.storage.get("state"))

local G = {
    ped = nil,
    pid = 0,
    lastTimer = nil,
    lastHealth = nil,
    lastFocus = nil,
    focusOk = false,
    tFocusRise = -1e9,
    tHealthDrop = -1e9,
    healthDropAmount = 0,
    tLastSmoke = -1e9,
    nowMs = 0,
    boostOurs = false,
    shakeKind = nil,       -- "tremor" | "dizzy" | nil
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

-- Player-facing text. Add a language by copying one block.
local TEXT = {
    en = {
        lines = {
            buzz = { "Ahh... much better.", "That's what I needed." },
            buzzWeak = { "I can barely feel it anymore...", "It used to hit harder." },
            craving = { "I need a smoke...", "I'm dying for a cigarette." },
            withdrawal = { "My hands are shaking. I need a smoke NOW.", "Can't focus without a cigarette." },
            overdose = { "Ugh... I'm dizzy. That was too many.", "Everything's spinning." },
            relief = { "Finally...", "There we go." },
        },
        cough = "*cough cough*",
        reset = "Substances Overhaul: progress reset.",
        hud = {
            normal = "Nicotine: fine",
            buzz = "Nicotine: buzzed",
            craving = "Nicotine: craving",
            withdrawal = "Nicotine: WITHDRAWAL",
            overdose = "Nicotine: dizzy",
        },
    },
    es = {
        lines = {
            buzz = { "Ahh... mucho mejor.", "Eso es lo que necesitaba." },
            buzzWeak = { "Ya casi ni lo siento...", "Antes me pegaba más." },
            craving = { "Necesito un pucho...", "Me muero por un cigarrillo." },
            withdrawal = { "Me tiemblan las manos. Necesito fumar YA.", "No puedo concentrarme sin fumar." },
            overdose = { "Uf... me mareé. Fueron demasiados.", "Todo me da vueltas." },
            relief = { "Por fin...", "Ahora sí." },
        },
        cough = "*cof cof*",
        reset = "Substances Overhaul: progreso borrado.",
        hud = {
            normal = "Nicotina: bien",
            buzz = "Nicotina: subidón",
            craving = "Nicotina: ansiedad",
            withdrawal = "Nicotina: ABSTINENCIA",
            overdose = "Nicotina: mareado",
        },
    },
}
local T = TEXT[CONFIG.language] or TEXT.en
local STAGE_LINES = T.lines

local function pick(list)
    return list[1 + math.floor(rand() * #list)]
end

-- ---------------------------------------------------------------- SMOKE ----
local function onSmoke(source)
    local before = Core.status(sim, "nicotine")
    local r = Core.use(sim, "cigarette")
    G.tLastSmoke = G.nowMs
    vise.log(TAG .. string.format("cigarette (%s): effect %.0f%%, nicotine %.0f",
        source, r.effectiveness * 100, Core.status(sim, "nicotine").level))
    if r.overdose then
        say(pick(STAGE_LINES.overdose))
    elseif before.stage == "withdrawal" or before.stage == "craving" then
        say(pick(STAGE_LINES.relief))
    elseif r.effectiveness < 0.55 then
        say(pick(STAGE_LINES.buzzWeak))
    else
        say(pick(STAGE_LINES.buzz))
    end
    G.msgCooldown = 20
    vise.events.emit("substances:used", { product = "cigarette", effectiveness = r.effectiveness })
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
    N("INACCURACY", G.pid, 1.0)
    G.boostOurs = false
    G.applied = {}
end

-- One game tick.
local function tick(dtHost)
    if not vise.native.available() then return end

    local ped = N("PLAYER_PED_ID")
    if not ped or not vise.native.handle_valid(ped) then return end
    if G.ped ~= ped then
        -- New ped (protagonist switch, respawn): reset our applied values.
        G.ped = ped
        G.applied = {}
        G.lastHealth = nil
        G.lastFocus = nil
        G.boostOurs = false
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
        return
    end
    G.dead = false

    Core.update(sim, dt)

    -- ---- read the player ----
    local health = N("GET_ENTITY_HEALTH", ped)
    G.focusOk = N("FOCUS_ENABLED", ped, FOCUS_SLOT) == true
    local focus = G.focusOk and N("FOCUS_GET", ped, FOCUS_SLOT) or nil

    -- ---- detect the game's own cigarette ----
    local smokedNow = false
    if CONFIG.autoDetect then
        if focus and G.lastFocus and focus - G.lastFocus >= CONFIG.detectFocusRise then
            G.tFocusRise = G.nowMs
        end
        if health and G.lastHealth and G.lastHealth - health >= CONFIG.detectHealthDrop then
            G.tHealthDrop = G.nowMs
            G.healthDropAmount = G.lastHealth - health
        end
        local win = CONFIG.detectWindowMs
        if math.abs(G.tFocusRise - G.tHealthDrop) <= win
            and G.nowMs - G.tFocusRise <= win and G.nowMs - G.tHealthDrop <= win
            and G.nowMs - G.tLastSmoke >= CONFIG.detectCooldownMs then
            smokedNow = true
            onSmoke("game")
            -- Give back most of the game's immediate health loss.
            local refund = math.floor(G.healthDropAmount * CONFIG.vanillaHealthRefund + 0.5)
            if refund > 0 and health then
                health = health + refund
                N("SET_ENTITY_HEALTH", ped, health, NULL_U64, NULL_U64, false, false)
            end
            G.tFocusRise, G.tHealthDrop = -1e9, -1e9
        end
    end

    -- ---- keys ----
    if vise.input.just_pressed(CONFIG.testSmokeKey) then
        if vise.input.is_down(CONFIG.resetModifierKey) then
            sim = Core.new(Data)
            vise.storage.set("state", Core.serialize(sim))
            say(T.reset)
        else
            onSmoke("key")
            smokedNow = true
        end
    end
    if vise.input.just_pressed(CONFIG.debugKey) then
        G.debug = not G.debug
    end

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
            N("FOCUS_CHANGE", ped, FOCUS_SLOT, correction, true, false)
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

    -- ---- aim, stamina, health regen ----
    setIfChanged("inacc", m.inaccuracyMult, 0.02, function(v) N("INACCURACY", G.pid, v) end)
    setIfChanged("stamRe", m.staminaRechargeMult, 0.02, function(v) N("STAMINA_RECHARGE", ped, v) end)
    setIfChanged("hpRe", m.healthRechargeMult, 0.02, function(v) N("HEALTH_RECHARGE", ped, v) end)

    -- ---- tremor while aiming, dizziness otherwise ----
    local aiming = N("IS_PLAYER_FREE_AIMING", G.pid) == true
    if aiming and m.aimTremor > 0.02 then
        applyShake("tremor", HAND_SHAKE, m.aimTremor * CONFIG.tremorMaxAmplitude)
    elseif m.dizziness > 0.02 then
        applyShake("dizzy", DRUNK_SHAKE, m.dizziness * CONFIG.dizzinessMaxAmplitude)
    else
        stopShake()
    end

    -- ---- cough ----
    if m.coughPerMin > 0 and rand() < m.coughPerMin * dt / 60 then
        say(T.cough)
        N("SHAKE", HAND_SHAKE, 0.8)
        G.shakeKind = G.shakeKind or "cough"
        vise.timer.after(700, function()
            if G.shakeKind == "cough" then stopShake() end
        end)
    end

    -- ---- stage messages ----
    local st = Core.status(sim, "nicotine")
    G.msgCooldown = math.max(0, G.msgCooldown - dt)
    if st.stage ~= G.stage then
        if G.msgCooldown <= 0 and (st.stage == "craving" or st.stage == "withdrawal" or st.stage == "overdose") then
            say(pick(STAGE_LINES[st.stage]))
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
        inacc = m.inaccuracyMult,
        tremor = m.aimTremor,
        aiming = aiming,
        doses = sim.subs.nicotine.doses,
    }
end

-- ------------------------------------------------------------------ HUD ----
local STAGE_STYLE = {
    normal = { T.hud.normal, 0.85, 0.85, 0.85 },
    buzz = { T.hud.buzz, 0.45, 0.9, 0.45 },
    craving = { T.hud.craving, 0.95, 0.8, 0.3 },
    withdrawal = { T.hud.withdrawal, 0.95, 0.3, 0.25 },
    overdose = { T.hud.overdose, 0.7, 0.45, 0.95 },
}

if vise.ui and vise.ui.on_hud then
    vise.ui.on_hud(function()
        local h = G.hud
        if not h then return end
        local w, hgt = vise.ui.viewport_size()
        if w <= 0 then return end
        local x, y = w - 250, hgt * 0.30

        if CONFIG.showHud and (h.stage ~= "normal" or h.dependence >= 10) then
            local s = STAGE_STYLE[h.stage] or STAGE_STYLE.normal
            vise.ui.draw_rect(x - 8, y - 4, 240, 26, 0, 0, 0, 0.45, 6)
            vise.ui.draw_text(x, y, s[1], s[2], s[3], s[4], 1)
            y = y + 30
        end

        if G.debug then
            local lines = {
                string.format("stage       %s", h.stage),
                string.format("nicotine    %.1f  (needs %.1f)", h.level, h.threshold),
                string.format("tolerance   %.1f  effect %.0f%%", h.tolerance, h.effectiveness * 100),
                string.format("dependence  %.1f", h.dependence),
                string.format("lungs       %.1f", h.lungs),
                string.format("buzz %.2f  withdrawal %.2f", h.buzz, h.withdrawal),
                string.format("Focus %s  drain x%.2f", h.focusOk and string.format("%.1f", h.focus or 0) or "n/a", h.drain),
                string.format("aim spread x%.2f  tremor %.2f%s", h.inacc, h.tremor, h.aiming and " (aiming)" or ""),
                string.format("cigarettes smoked %d", h.doses),
            }
            vise.ui.draw_rect(x - 8, y - 4, 240, #lines * 18 + 8, 0, 0, 0, 0.6, 6)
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
        vise.log(TAG .. "tick error: " .. tostring(err))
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

vise.log(TAG .. "v0.1 loaded. Saved nicotine: " .. string.format("%.1f", sim.subs.nicotine.level)
    .. ", dependence " .. string.format("%.1f", sim.subs.nicotine.dependence))
