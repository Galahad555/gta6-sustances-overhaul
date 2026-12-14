-- ============================================================================
-- Substances Overhaul - DIAGNOSTICS (for testing only, delete it afterwards)
--
-- Writes to vise.log (next to the runner's exe) every change to your health,
-- Focus and stamina, to see what the game does when you smoke.
--
-- How to use it:
--   1. Play normally for 10 seconds without doing anything.
--   2. Smoke a cigarette from the inventory. Wait for the animation to end.
--   3. If you can, smoke another one with a full Focus bar.
--   4. Try the numpad keys (one at a time, 5 seconds apart):
--        NUMPAD1  camera tremor (HAND_SHAKE) for 3 seconds
--        NUMPAD2  dizzy shake (DRUNK_SHAKE) for 3 seconds
--        NUMPAD3  lowers Focus by 20 points
--        NUMPAD4  toggles boosted Focus on/off
--        NUMPAD5  bad aim (x2.5) / normal
--   5. Check the [SubstancesDiag] lines in vise.log.
-- ============================================================================

local TAG = "[SubstancesDiag] "

local function call(name, sig, ...)
    local ok, a = pcall(vise.native.call, name, sig, ...)
    if ok then return a end
    return "ERR:" .. tostring(a)
end

local function fmt(v)
    if type(v) == "number" then return string.format("%.2f", v) end
    return tostring(v)
end

local last = {}
local elapsed = 0
local boost = false
local badAim = false

vise.log(TAG .. "diagnostics loaded")

vise.on_tick(function(dt)
    if not vise.native.available() then return end
    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(ped) ~= "string" or not vise.native.handle_valid(ped) then return end
    local pid = call("PLAYER::GET_PLAYER_INDEX", "->i32")

    -- Key tests.
    if vise.input.just_pressed("NUMPAD1") then
        vise.log(TAG .. "TEST tremor: " .. fmt(call("CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->", 0xEC6AA82D, 1.5)))
        vise.timer.after(3000, function()
            call("CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->", false)
            vise.log(TAG .. "TEST tremor end")
        end)
    end
    if vise.input.just_pressed("NUMPAD2") then
        vise.log(TAG .. "TEST dizzy: " .. fmt(call("CAMERA::SHAKE_GAMEPLAY_CAM", "u32,f32->", 0x38208C89, 1.2)))
        vise.timer.after(3000, function()
            call("CAMERA::STOP_GAMEPLAY_CAM_SHAKING", "b->", false)
            vise.log(TAG .. "TEST dizzy end")
        end)
    end
    if vise.input.just_pressed("NUMPAD3") then
        local before = call("0xCB46515410D66217", "h,i32->f32", ped, 0)
        call("0x8C63A2329E25363C", "h,i32,f32,b,b->", ped, 0, -20.0, true, false)
        local after = call("0xCB46515410D66217", "h,i32->f32", ped, 0)
        vise.log(TAG .. "TEST Focus -20: " .. fmt(before) .. " -> " .. fmt(after))
    end
    if vise.input.just_pressed("NUMPAD4") then
        boost = not boost
        call("0x21568C7116B0B85B", "h,b,b->", ped, boost, false)
        vise.log(TAG .. "TEST boosted Focus = " .. tostring(boost))
    end
    if vise.input.just_pressed("NUMPAD5") then
        badAim = not badAim
        vise.log(TAG .. "TEST aim spread x" .. (badAim and "2.5" or "1.0") .. ": "
            .. fmt(call("PLAYER::_SET_PLAYER_SHOT_INACCURACY_MODIFIER", "i32,f32->", pid, badAim and 2.5 or 1.0)))
    end

    -- Sample every 250 ms and log what changed.
    elapsed = elapsed + (dt or 0)
    if elapsed < 0.25 then return end
    elapsed = 0

    local now = {
        timer = call("MISC::GET_GAME_TIMER", "->i32"),
        hp = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped),
        hpMax = call("0x17CDB10CB8FF5BE9", "h->i32", ped),
        focusOn = call("0xA062B76B21937A68", "h,i32->b", ped, 0),
        focusActive = call("PLAYER::IS_SPECIAL_ABILITY_ACTIVE", "h,i32->b", ped, 0),
        focus0 = call("0xCB46515410D66217", "h,i32->f32", ped, 0),
        focus1 = call("0xCB46515410D66217", "h,i32->f32", ped, 1),
        stamina = call("PED::_GET_PED_STAMINA", "h->f32", ped),
        scenario = call("PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", ped, false),
        aiming = call("PLAYER::IS_PLAYER_FREE_AIMING", "i32->b", pid),
        dead = call("PLAYER::IS_PLAYER_DEAD", "i32->b", pid),
    }

    local changes = {}
    for _, k in ipairs({ "hp", "hpMax", "focusOn", "focusActive", "focus0", "focus1", "stamina", "scenario", "aiming", "dead" }) do
        local a, b = last[k], now[k]
        local differs
        if type(a) == "number" and type(b) == "number" then
            differs = math.abs(a - b) > ((k == "stamina") and 2 or 0.05)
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
