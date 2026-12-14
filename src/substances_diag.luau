-- ============================================================================
-- Substances Overhaul - DIAGNOSTICS v2 (for testing only, delete it afterwards)
--
-- Writes to vise.log (next to the runner's exe) every change to your health
-- and Focus, and tests the game calls the mod needs.
--
-- How to use it:
--   1. Smoke one cigarette from the inventory, all the way.
--   2. Press each numpad key once, waiting ~3 seconds between them:
--        NUMPAD1  soft tremor (HAND_SHAKE 0.6) for 3 s
--        NUMPAD2  soft dizziness (DRUNK_SHAKE 0.5) for 3 s
--        NUMPAD3  lower Focus by 3 with "set meter"
--        NUMPAD4  lower Focus by 3 with "change meter" (3 variants)
--        NUMPAD5  give +10 health
--        NUMPAD6  raise Focus by 3 with "change meter"
--        NUMPAD7  boosted Focus on/off
--   3. Check the [SubstancesDiag] lines in vise.log.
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

local last = {}
local elapsed = 0
local boost = false
local announced = false

local function focusOf(ped) return call(FOCUS_GET, "h,i32->f32", ped, 0) end
local function hpOf(ped) return call("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped) end

vise.log(TAG .. "diagnostics v2 loaded")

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
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->", 0xEC6AA82D, 0.6)
        vise.log(TAG .. "TEST tremor 0.6")
        vise.timer.after(3000, function() call("CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->", false) end)
    end
    if vise.input.just_pressed("NUMPAD2") then
        call("CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->", 0x38208C89, 0.5)
        vise.log(TAG .. "TEST dizzy 0.5")
        vise.timer.after(3000, function() call("CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->", false) end)
    end
    if vise.input.just_pressed("NUMPAD3") then
        local before = focusOf(ped)
        local r = call(FOCUS_SET, "h,i32,f32->", ped, 0, (tonumber(before) or 0) - 3)
        vise.log(TAG .. "TEST Focus set -3: " .. fmt(before) .. " -> " .. fmt(focusOf(ped)) .. " " .. fmt(r))
        vise.timer.after(500, function()
            local p = call("PLAYER::PLAYER_PED_ID", "->h")
            vise.log(TAG .. "TEST Focus set -3 (0.5 s later): " .. fmt(focusOf(p)))
        end)
    end
    if vise.input.just_pressed("NUMPAD4") then
        local variants = { { false, false }, { true, true }, { false, true } }
        for _, v in ipairs(variants) do
            local before = focusOf(ped)
            call(FOCUS_CHANGE, "h,i32,f32,b,b->", ped, 0, -3.0, v[1], v[2])
            vise.log(TAG .. "TEST Focus change -3 (" .. tostring(v[1]) .. "," .. tostring(v[2]) .. "): "
                .. fmt(before) .. " -> " .. fmt(focusOf(ped)))
        end
    end
    if vise.input.just_pressed("NUMPAD5") then
        local before = hpOf(ped)
        local r = call("ENTITY::SET_ENTITY_HEALTH", "h,i32,u64,u64,b,b->", ped, (tonumber(before) or 0) + 10,
            NULL_U64, NULL_U64, false, false)
        vise.log(TAG .. "TEST health +10: " .. fmt(before) .. " -> " .. fmt(hpOf(ped)) .. " " .. fmt(r))
        vise.timer.after(500, function()
            local p = call("PLAYER::PLAYER_PED_ID", "->h")
            vise.log(TAG .. "TEST health +10 (0.5 s later): " .. fmt(hpOf(p)))
        end)
    end
    if vise.input.just_pressed("NUMPAD6") then
        local before = focusOf(ped)
        call(FOCUS_CHANGE, "h,i32,f32,b,b->", ped, 0, 3.0, true, false)
        vise.log(TAG .. "TEST Focus change +3: " .. fmt(before) .. " -> " .. fmt(focusOf(ped)))
    end
    if vise.input.just_pressed("NUMPAD7") then
        boost = not boost
        call("0x21568C7116B0B85B", "h,b,b->", ped, boost, false)
        vise.log(TAG .. "TEST boosted Focus = " .. tostring(boost))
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
    local changes = {}
    for _, k in ipairs({ "hp", "hpMax", "focusOn", "focus", "aiming" }) do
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
