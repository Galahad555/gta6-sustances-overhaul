-- ============================================================================
-- Substances Overhaul - DIAGNOSTICS v3 (for testing only, delete it afterwards)
--
-- Writes to vise.log (next to the runner's exe) every change to your health
-- and Focus, and tests the game calls the mod needs.
--
-- How to use it (v3):
--   1. Smoke one cigarette from the inventory, all the way, walking around
--      a bit while you smoke.
--   2. Activate Focus in game, and while it is on press NUMPAD1 (cut Focus).
--   3. Use some Focus so the bar is NOT full, then press NUMPAD5.
--   4. Press NUMPAD2 (shows the core ranks), then NUMPAD3 (Focus rank -1),
--      look at the Focus bar, then NUMPAD4 to put the rank back.
--   5. Check the [SubstancesDiag] lines in vise.log.
-- ============================================================================

local TAG = "[SubstancesDiag] "
local NULL_U64 = "0x0000000000000000"

local function call(name, sig, ...)
    local ok, a = pcall(vise.native.call, name, sig, ...)
    if ok then return a end
    return "ERR:" .. tostring(a)
end

local function fmt(v)
    if type(v) == "number" then return string.format("%.2f", v) end
    return tostring(v)
end

local FOCUS_GET = "0xCB46515410D66217"
local FOCUS_CHANGE = "0x8C63A2329E25363C"
local FOCUS_SET = "0x74C5D2DAF356C98E"
local ATTR_GET = "0xD6FBF21F5B371DC1"
local ATTR_SET = "0xA2B82B1AA25ED1FD"
local savedFocusRank = nil

local last = {}
local elapsed = 0
local boost = false
local announced = false

local function focusOf(ped) return call(FOCUS_GET, "h,i32->f32", ped, 0) end
local function hpOf(ped) return call("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped) end

vise.log(TAG .. "diagnostics v3 loaded")

vise.on_tick(function(dt)
    if not vise.native.available() then return end
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(ped) ~= "string" or not vise.native.handle_valid(ped) then return end

    if not announced then
        announced = true
        vise.log(TAG .. "game language id = " .. fmt(call("LOCALIZATION::GET_CURRENT_LANGUAGE", "->i32"))
            .. ", max health = " .. fmt(call("0x17CDB10CB8FF5BE9", "h->i32", ped))
            .. ", Focus = " .. fmt(focusOf(ped)))
    end

    if vise.input.just_pressed("NUMPAD1") then
        local before = call("PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b", ped, 0)
        call("PLAYER::_SPECIAL_ABILITY_DEACTIVATE", "h,i32,b->", ped, 0, false)
        vise.log(TAG .. "TEST cut Focus: active " .. fmt(before) .. " -> "
            .. fmt(call("PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b", ped, 0)))
    end
    if vise.input.just_pressed("NUMPAD2") then
        local parts = {}
        for i = 0, 3 do
            table.insert(parts, i .. "=" .. fmt(call(ATTR_GET, "h,i32->i32", ped, i)))
        end
        vise.log(TAG .. "TEST core ranks (0 health, 1 stamina, 2 Focus, 3 melee): " .. table.concat(parts, " "))
    end
    if vise.input.just_pressed("NUMPAD3") then
        local r = call(ATTR_GET, "h,i32->i32", ped, 2)
        if type(r) == "number" then
            savedFocusRank = savedFocusRank or r
            call(ATTR_SET, "h,i32,i32->", ped, 2, math.max(0, r - 1))
        end
        vise.log(TAG .. "TEST Focus rank -1: " .. fmt(r) .. " -> " .. fmt(call(ATTR_GET, "h,i32->i32", ped, 2))
            .. ", Focus = " .. fmt(focusOf(ped)))
    end
    if vise.input.just_pressed("NUMPAD4") then
        if savedFocusRank then
            call(ATTR_SET, "h,i32,i32->", ped, 2, savedFocusRank)
        end
        vise.log(TAG .. "TEST Focus rank restored: " .. fmt(call(ATTR_GET, "h,i32->i32", ped, 2))
            .. ", Focus = " .. fmt(focusOf(ped)))
    end
    if vise.input.just_pressed("NUMPAD5") then
        local f0 = focusOf(ped)
        call(FOCUS_SET, "h,i32,f32->", ped, 0, (tonumber(f0) or 0) - 2)
        local f1 = focusOf(ped)
        call(FOCUS_CHANGE, "h,i32,f32,b,b->", ped, 0, 2.0, true, false)
        local f2 = focusOf(ped)
        call(FOCUS_CHANGE, "h,i32,f32,b,b->", ped, 0, -2.0, true, false)
        local f3 = focusOf(ped)
        vise.log(TAG .. "TEST partial Focus: start " .. fmt(f0) .. ", set -2 -> " .. fmt(f1)
            .. ", change +2 -> " .. fmt(f2) .. ", change -2 -> " .. fmt(f3))
    end

    -- Sample every 100 ms and log what changed.
    elapsed = elapsed + (dt or 0)
    if elapsed < 0.1 then return end
    elapsed = 0

    local now = {
        timer = call("MISC::GET_GAME_TIMER", "->i32"),
        hp = hpOf(ped),
        hpMax = call("0x17CDB10CB8FF5BE9", "h->i32", ped),
        focusOn = call("0xA062B76B21937A68", "h,i32->b", ped, 0),
        focus = focusOf(ped),
        aiming = call("PLAYER::IS_PLAYER_FREE_AIMING", "i32->b", call("PLAYER::GET_PLAYER_INDEX", "->i32")),
    }
    now.focusActive = call("PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b", ped, 0)
    local changes = {}
    for _, k in ipairs({ "hp", "hpMax", "focusOn", "focusActive", "focus", "aiming" }) do
        local a, b = last[k], now[k]
        local differs
        if type(a) == "number" and type(b) == "number" then
            differs = math.abs(a - b) > 0.05
        else
            differs = a ~= b
        end
        if differs then
            table.insert(changes, k .. "=" .. fmt(a) .. "->" .. fmt(b))
        end
    end
    if #changes > 0 then
        vise.log(TAG .. "t=" .. fmt(now.timer) .. " " .. table.concat(changes, " "))
    end
    last = now
end)

vise.on_unload(function()
    pcall(vise.native.call, "CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->", false)
end)
