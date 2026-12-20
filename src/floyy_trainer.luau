-- Floyy Trainer | GTA VI 1.0.2.1 | VISE | Single-player only
local UI = require("ui_kit")
local H = require("vise_helpers")
local Nav = require("world_nav")
local hud = vise.ui

local night = {0.043, 0.051, 0.114, 0.93}
local deep = {0.063, 0.055, 0.15, 0.97}
local focus = {0.13, 0.135, 0.27, 1}
local paper = {0.96, 0.97, 1, 1}
local soft = {0.83, 0.86, 0.95, 1}
local muted = {0.62, 0.66, 0.82, 1}
local faint = {0.40, 0.43, 0.58, 1}
local mint = {0.32, 1, 0.83, 1}
local coral = {1, 0.45, 0.48, 1}
local amber = {1, 0.74, 0.38, 1}
local ink = {0.045, 0.055, 0.12, 1}

local CLEAR_CRIME_CALLS = {
    "LAW::_CLEAR_CRIME_RECORD_FOR_PED",
    "LAW::_ABSOLVE_PED_CRIMES",
    "LAW::_ABSOLVE_PED_RECOGNITION",
    "LAW::_ABSOLVE_PED_FROM_WITNESSES",
}

-- Never Wanted owns the saved wanted cap, so it is always restored.
-- The game's cap can differ from the five stars shown in the menu.
local police = { on = false }
local saved_cap
function police.set(ped, on)
    police.on = on
    local call = vise.native.call
    if on and saved_cap == nil then
        local ok, cap = pcall(call, "PLAYER::GET_MAX_WANTED_LEVEL", "->i32")
        if ok and type(cap) == "number" then saved_cap = cap end
    end
    if saved_cap ~= nil then
        local ok = pcall(call, "PLAYER::SET_MAX_WANTED_LEVEL", "i32->", on and 0 or saved_cap)
        if ok and not on then saved_cap = nil end
    end
    pcall(call, "PLAYER::SET_POLICE_IGNORE_PLAYER", "h,b->", ped, on)
    pcall(call, "LAW::_SET_ALL_LAW_IGNORE_PED", "h,b->", ped, on)
    pcall(call, "LAW::_SET_LAW_IGNORE_PED", "h,b->", ped, on)
    if on then
        for _, name in ipairs(CLEAR_CRIME_CALLS) do
            pcall(call, name, "h->", ped)
        end
    end
end

-- Keeps Never Wanted applied. Returns the wanted level, or nil if it can't be read.
function police.tick(ped)
    if police.on then police.set(ped, true) end
    local ok, level = H.get_wanted_level(ped)
    if not ok then return nil end
    if police.on and level > 0 then
        H.clear_wanted_level(ped)
        level = 0
    end
    return level
end

-- The wanted cap persists after the script unloads.
function police.restore()
    if saved_cap == nil and not police.on then return end
    local ped = vise.native.available() and H.player_ped()
    if ped then police.set(ped, false) end
end

local never_wanted = { label = "Never Wanted", kind = "toggle", value = false,
    desc = "Keep your wanted level at zero.",
    apply = function(row, ped) police.set(ped, row.value) end }
local wanted = { label = "Wanted Level", kind = "slider", value = 0, max = 5,
    desc = "Press Left or Right to set 0 to 5 stars.",
    apply = function(row, ped) H.set_wanted_level(ped, row.value) end }
local heal = { label = "Heal", kind = "action", desc = "Restore full health.",
    apply = function(_, ped)
        local ok, max = pcall(vise.native.call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", ped, false)
        if ok and type(max) == "number" then H.set_entity_health(ped, max) end
    end }

-- Every teleport goes through travel, so a trip always unfreezes, clears focus and releases its vehicle.
-- Stream distant terrain before moving. An estimated height can cause a lethal fall.
local travel = {}
local trip -- the trip in progress, or nil

-- Parked vehicles can disappear when streaming focus leaves their spawn area.
local function keep_vehicle(vehicle)
    if not vehicle then return false end
    local ok, owned = pcall(vise.native.call, "ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", vehicle)
    if not ok or owned ~= false then return false end
    return pcall(vise.native.call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", vehicle, true, false)
end

local function release_vehicle(vehicle)
    -- The native takes a pointer to the handle, so pass the handle's raw bytes rather than its text.
    local ok = pcall(function()
        local ref = buffer.create(8)
        buffer.writeu32(ref, 0, vehicle)
        vise.native.call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", ref)
    end)
    if not ok then vise.log("teleport: couldn't release vehicle") end
end

-- ground is the landing height, or nil to cancel the trip.
local function finish(ground)
    local t = trip
    -- Clear the trip first so an error can't leave it running.
    trip = nil
    if ground and not pcall(H.teleport_entity, t.entity, t.x, t.y, ground + 1) then ground = nil end
    if not ground then vise.log("teleport: trip cancelled") end
    pcall(vise.native.call, "STREAMING::CLEAR_FOCUS", "->")
    pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", t.entity, false)
    if t.release then release_vehicle(t.entity) end
end

function travel.busy() return trip ~= nil end

-- Teleport the player, or their vehicle, to an exact spot. Ignored during a trip.
function travel.to(ped, x, y, z)
    if not trip then H.teleport_entity(H.current_vehicle(ped) or ped, x, y, z) end
end

-- Land on the ground at x, y. hint guides the ground search.
-- If the ground isn't loaded, freeze the player and stream it in for up to 3 s.
-- fallback is the height to use if it never loads. nil cancels the trip instead.
function travel.to_ground(ped, x, y, hint, fallback)
    if trip then return end
    local gz, exact = Nav.resolve_ground_z(x, y, hint, hint)
    if exact then return travel.to(ped, x, y, gz + 1) end
    local vehicle = H.current_vehicle(ped)
    local entity = vehicle or ped
    if H.is_player_switch_in_progress() or H.is_load_scene_active() then return end
    if not pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true) then return end
    trip = { entity = entity, x = x, y = y, hint = hint, fallback = fallback,
        started = os.clock(), ticks = 0, release = keep_vehicle(vehicle) }
    if not pcall(vise.native.call, "STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", x, y, hint + 15, 0, 0, 0) then
        finish(fallback)
    end
end

-- Call every tick.
function travel.tick()
    if not trip then return end
    trip.ticks += 1
    if trip.ticks % 5 ~= 0 then return end
    local ped = H.player_ped()
    if not ped or (H.current_vehicle(ped) or ped) ~= trip.entity then
        return finish(nil)
    end
    local z, exact = Nav.resolve_ground_z(trip.x, trip.y, trip.hint, trip.hint)
    if exact then finish(z)
    -- Time the wait in seconds so it doesn't depend on frame rate.
    elseif os.clock() - trip.started >= 3 then finish(trip.fallback) end
end

function travel.cancel()
    if trip then finish(nil) end
end

local saved
local to_waypoint = { label = "To Waypoint", kind = "action",
    desc = "Jump to your map waypoint.",
    apply = function(_, ped)
        if travel.busy() then return end
        local ok, x, y = H.get_waypoint_coords()
        if not ok then vise.log("teleport: no waypoint set") return end
        travel.to_ground(ped, x, y, 0, nil)
    end }
local save_pos = { label = "Save Position", kind = "action", desc = "Save this spot until the trainer reloads.",
    apply = function(_, ped)
        if travel.busy() then return end
        local ok, x, y, z = H.entity_coords(H.current_vehicle(ped) or ped)
        if ok then saved = { x, y, z } end
    end }
local to_saved = { label = "Go to Saved", kind = "action", desc = "Return to your saved spot.",
    apply = function(_, ped)
        if saved then travel.to(ped, saved[1], saved[2], saved[3]) end
    end }

-- Generated destinations { name, x, y, z }. Keep the surveyed heights for unloaded terrain.
local DISTRICTS = {
    { "Abismo Key", -4804.9, -7302.8, 4.0 },
    { "Ambrosia", -2892.5, 3722.2, 18.0 },
    { "Balsero", -2359.0, 1041.8, 6.0 },
    { "Bayside", -367.3, 1510.5, 5.4 },
    { "Belpoint", -8004.2, -529.4, 3.7 },
    { "Belville", -107.5, 3136.7, 3.0 },
    { "Bobcat Key", -6002.8, -2447.2, 2.2 },
    { "Bonanza", -3875.4, 8589.9, 6.2 },
    { "Buckskin Swamp", -3627.4, 740.5, 4.3 },
    { "Capri", -6850.2, 543.0, 3.0 },
    { "Catalan Key", -351.4, -2648.2, 3.8 },
    { "Corsair Key", 79.0, -3049.0, 2.4 },
    { "Crosstown", -777.0, 993.5, 3.0 },
    { "Crude Islands", -8378.7, 2287.3, 2.7 },
    { "Dalton Island", 1854.0, -1376.0, 12.4 },
    { "Decor District", -165.2, 2184.4, 3.3 },
    { "Downtown", -548.4, -45.0, 5.8 },
    { "Draper Island", -7664.0, 4673.2, 6.2 },
    { "Emerald Springs", -3993.4, 2124.1, 6.1 },
    { "Featherstone Islands", -5419.0, 8248.0, 2.7 },
    { "Frampton Islands", -1544.0, 8311.0, 18.6 },
    { "Frogswater", -3598.6, 3632.0, 31.7 },
    { "Gellhorn", -7542.4, 2010.9, 2.9 },
    { "Gloriana Key", 743.9, -1771.0, 3.0 },
    { "Grassrivers", -3956.6, -4101.0, 3.5 },
    { "Grayson", -5518.4, 6948.1, 9.4 },
    { "Hamlet", -2799.8, -3328.7, 4.6 },
    { "Hyde Island", -2442.0, 9061.0, 5.3 },
    { "Key Lento", -2798.0, -6294.3, 5.0 },
    { "La Perle", -938.3, 1647.0, 5.3 },
    { "Leaf Links", 570.0, 2505.0, 3.4 },
    { "Little Cuba", -1216.2, 84.0, 1.2 },
    { "Little Hardin Island", 132.4, 5294.0, 3.5 },
    { "Manifest Canyon", -6134.1, 5277.6, 28.9 },
    { "Maroon Key", -4473.0, -6927.6, 3.9 },
    { "Mile Zero Air Station", -6976.9, -6599.2, 3.9 },
    { "Millport", -961.4, 6549.3, 7.4 },
    { "Mount Kalaga National Park", -4042.2, 7178.8, 65.9 },
    { "Ocean Beach", 1807.2, 313.5, 4.0 },
    { "Peacock Bay", -971.5, -2165.6, 3.7 },
    { "Permit Keys", -6069.0, -6434.0, 2.2 },
    { "Port Gellhorn", -6746.5, 4040.6, 3.8 },
    { "Port Vice City", 551.4, -578.1, 5.9 },
    { "Rialto Islands", 303.5, 1132.7, 4.5 },
    { "Richard Barebone State Park", -233.0, 5739.0, 10.8 },
    { "Riquezas Keys", -8051.9, -6785.8, 3.9 },
    { "Rockridge", -1410.5, 841.2, 5.7 },
    { "Saint Attaway Islands", -3160.0, 8526.0, 1.5 },
    { "Salton", -1572.0, -87.0, 4.0 },
    { "Salton Memorial Island", 824.0, 930.0, 3.1 },
    { "Sandbars", -9165.0, 3129.0, 2.5 },
    { "Shoeless Keys", -2682.0, -4732.4, 3.1 },
    { "Southside", -1761.6, -2210.5, 5.5 },
    { "Southwind", -6383.6, -6400.4, 4.6 },
    { "Starfish Island", 966.5, 519.6, 4.8 },
    { "Stockyard", -385.3, 1841.6, 5.2 },
    { "Tequesta", -804.3, -1138.5, 4.0 },
    { "Tequesta Retreat", -28.0, -940.5, 9.7 },
    { "VCIA", -2520.5, -516.4, 5.5 },
    { "Vice Beach", 1262.0, 594.4, 3.8 },
    { "Vice City", -734.6, -461.9, 3.7 },
    { "Waning Sands", -305.4, 4236.7, 5.4 },
    { "Washington Beach", 1481.9, 2164.3, 5.6 },
    { "Watson Bay", -4582.9, -3290.2, 2.7 },
    { "Waxman Island", 379.3, 425.0, 4.7 },
    { "Wild Hog Point", -7613.8, 3026.6, 2.9 },
    { "Zephyr Islands", -6935.0, 6061.0, 1.7 },
}
-- Use the surveyed height if distant terrain doesn't load in time.
local function to_district(row, ped)
    local _, x, y, z = table.unpack(row.spot)
    travel.to_ground(ped, x, y, z, z)
end
local district_rows = {}
for _, d in ipairs(DISTRICTS) do
    table.insert(district_rows, { label = d[1], kind = "action", desc = "Teleport to " .. d[1] .. ".",
        spot = d, apply = to_district })
end

local categories = {
    { label = "Player", desc = "Change your wanted level or heal.", rows = { never_wanted, wanted, heal } },
    { label = "Teleport", desc = "Jump to a waypoint or save this spot.", rows = { to_waypoint, save_pos, to_saved } },
    { label = "Locations", desc = "Choose a district, town or island.", rows = district_rows },
}

local selected, row_selected = 1, 1
local inside = false
local cursor, slide = 1, 0
local first = 1 -- first visible row of the current list
local pending = false -- a row is queued for the next tick
local menu = {}

-- u scales the layout. alpha controls the fade when the menu opens.
local u, alpha = 1, 1

-- VISE only loads fonts from scripts, so install.ps1 copies Bahnschrift there.
local FONT_FILE = "floyy_bahnschrift.ttf"
local SIZES = { body = 17, small = 15, tiny = 13 }
local fonts, font_scale = {}, 0
local function load_fonts(scale)
    font_scale = scale
    for name, size in pairs(SIZES) do
        local ok, id = pcall(hud.load_font, FONT_FILE, math.round(size * scale))
        fonts[name] = ok and type(id) == "number" and id or 0 -- 0 = VISE's built-in font
    end
end

local function box(x, y, w, h, c, radius)
    hud.draw_rect(x, y, w, h, c[1], c[2], c[3], c[4] * alpha, radius or 0)
end

local function outline(x, y, w, h, c, radius)
    hud.draw_rect_outline(x, y, w, h, c[1], c[2], c[3], c[4] * alpha, radius or 0, math.max(1, u))
end

local function measure(text, font)
    local id = fonts[font or "body"] or 0
    local w, h = hud.measure_text(text, id)
    -- A missing font can return zero width even if VISE assigned it an ID.
    if w == 0 and text ~= "" and id ~= 0 then return 0, hud.measure_text(text, 0) end
    return id, w, h
end

local function label(x, cy, text, c, font, right)
    local id, w, h = measure(text, font)
    hud.draw_text(right and x - w or x, cy - h / 2, text, c[1], c[2], c[3], c[4] * alpha, id)
    return w
end

-- Draw arrows directly so they work with either font.
local function chevron(x, cy, dir, c)
    local k = 4 * u
    hud.draw_line(x - k * dir, cy - k, x, cy, c[1], c[2], c[3], alpha, 1.75 * u)
    hud.draw_line(x, cy, x - k * dir, cy + k, c[1], c[2], c[3], alpha, 1.75 * u)
end

local function sunset_line(x, y, w, h)
    local n = 16
    for i = 0, n - 1 do
        local t = i / (n - 1)
        hud.draw_rect(x + w * i / n, y, w / n + 0.5, h, 1, 0.45 + 0.29 * t, 0.48 - 0.1 * t, alpha, 0)
    end
end

-- Cache line breaks to avoid measuring every word each frame.
local wrapped = {}
local function wrap(text, width, font)
    local key = text .. "|" .. width .. "|" .. tostring(fonts[font])
    if wrapped[key] then return wrapped[key] end
    local lines, line = {}, ""
    for word in string.gmatch(text, "%S+") do
        local try = line == "" and word or line .. " " .. word
        if line ~= "" and select(2, measure(try, font)) > width then
            table.insert(lines, line)
            line = word
        else
            line = try
        end
    end
    table.insert(lines, line)
    wrapped[key] = lines
    return lines
end

-- Draw the FLOYY logo without a font.
local strokes = {
    {0,22, 0,0, 16,0}, {0,10, 12,10},
    {23,0, 23,22, 38,22},
    {46,0, 61,0, 61,22, 46,22, 46,0},
    {69,0, 77,11, 85,0}, {77,11, 77,22},
    {93,0, 101,11, 109,0}, {101,11, 101,22},
}

local BANNER = 74
local function banner(x, y, width)
    local h = BANNER * u
    -- Round only the top corners of the sky.
    box(x, y, width, h, {0.07, 0.05, 0.17, 1}, 8 * u)
    for i = 0, 5 do
        local t = i / 5
        box(x, y + h * (0.3 + 0.7 * i / 6), width, h * 0.7 / 6 + 1,
            {0.07 + 0.15 * t, 0.05 + 0.04 * t, 0.17 + 0.12 * t, 1})
    end
    local cx, sy = x + width - 54 * u, y + h - 2 * u
    -- Skip alternate bands near the horizon.
    local band = 2 * u
    for i = -15, -1 do
        if not (i >= -7 and i % 2 == 1) then
            local mid = (i + 0.5) * band
            local half = math.sqrt(math.max(0, (31 * u)^2 - mid^2))
            local t = (i + 15) / 14
            hud.draw_rect(cx - half, sy + i * band, half * 2, band + 0.5, 1, 0.8 - 0.4 * t, 0.3 + 0.2 * t, alpha, 0)
        end
    end
    for _, path in ipairs(strokes) do
        for i = 1, #path - 2, 2 do
            local a, b = path[i+1], path[i+3]
            hud.draw_line(x + (22 + path[i] - a/4) * u, y + (15 + a) * u,
                x + (22 + path[i+2] - b/4) * u, y + (15 + b) * u, 0.97, 0.98, 1, alpha, 5 * u)
        end
    end
    label(x + 17 * u, y + 54 * u, "Trainer", amber, "small")
    sunset_line(x, y + h - 2 * u, width, 2 * u)
end

local function current_rows()
    return categories[selected].rows
end

local function control(row, right, cy)
    if row.kind == "toggle" then
        local w, h = 34 * u, 18 * u
        local x, y = right - w, cy - h / 2
        local t = row.anim or (row.value and 1 or 0)
        if t > 0.5 then box(x, y, w, h, mint, h / 2) else outline(x, y, w, h, faint, h / 2) end
        local k = 12 * u
        box(x + 3 * u + t * (w - k - 6 * u), cy - k / 2, k, k, t > 0.5 and ink or faint, k / 2)
    elseif row.kind == "slider" then
        local k, step = 10 * u, 15 * u
        label(right - row.max * step - 6 * u, cy, row.value .. "/" .. row.max, paper, "small", true)
        for i = 1, row.max do
            local x = right - (row.max - i + 1) * step + (step - k)
            if i <= row.value then box(x, cy - k / 2, k, k, amber, 2 * u)
            else outline(x, cy - k / 2, k, k, soft, 2 * u) end
        end
    end
end

local function adjustable(row)
    return row.kind == "slider"
end

function menu:_opened()
    cursor, slide = selected, 22
    inside = false
end

function menu:update(dt)
    local decay = math.exp(-24 * dt)
    slide *= decay
    local target = inside and row_selected or selected
    -- Snap across long jumps when the list wraps.
    if math.abs(cursor - target) > 3 then cursor = target end
    cursor = target + (cursor - target) * decay
    for _, row in ipairs(current_rows()) do
        if row.kind == "toggle" then
            local goal = row.value and 1 or 0
            row.anim = goal + ((row.anim or goal) - goal) * math.exp(-18 * dt)
        end
    end
    local pressed = UI.input.pressed
    if not inside then
        if pressed("left") or pressed("back") then return false end
        if pressed("accept") or pressed("right") then
            inside, row_selected, cursor = true, 1, 1
        elseif pressed("down") then
            selected = selected % #categories + 1
        elseif pressed("up") then
            selected = (selected - 2) % #categories + 1
        end
        return true
    end
    local rows = current_rows()
    local row = rows[row_selected]
    if pressed("back") or (pressed("left") and not adjustable(row)) then
        inside, cursor = false, selected
    elseif adjustable(row) and (pressed("left") or pressed("right")) then
        row.value = math.clamp(row.value + (pressed("right") and 1 or -1), 0, row.max)
        row.queued, pending = true, true
    elseif pressed("accept") then
        if row.kind == "toggle" then row.value = not row.value end
        if row.apply then row.queued, pending = true, true end
    elseif pressed("down") then
        row_selected = row_selected % #rows + 1
    elseif pressed("up") then
        row_selected = (row_selected - 2) % #rows + 1
    end
    return true
end

-- The kit handles focus and input. VISE draws in its HUD pass.
function menu:draw() end

local function key_hint(x, cy, key, text)
    local kw = select(2, measure(key, "tiny"))
    local pad = 6 * u
    outline(x, cy - 9 * u, kw + pad * 2, 18 * u, faint, 4 * u)
    label(x + pad, cy, key, paper, "tiny")
    local tx = x + kw + pad * 2 + 6 * u
    return tx + label(tx, cy, text, muted, "tiny") + 14 * u
end

local ROW, HEAD, FOOT = 36, 32, 32
hud.on_hud(function()
    if not UI.is_open(menu) then return end
    local _, vh = hud.viewport_size()
    -- Scale in quarter steps above 600 px.
    u = math.clamp(math.round((vh or 600) / 600 * 4) / 4, 1, 2)
    if u ~= font_scale then load_fonts(u) end
    alpha = 1 - slide / 22

    local width = 300 * u
    local rows = inside and current_rows() or categories
    local active = inside and row_selected or selected
    local lines = wrap(rows[active].desc, width - 36 * u, "small")
    local lh = select(3, measure("Ag", "small"))
    -- Reserve two lines so the panel height and row count stay put while you scroll.
    local desc_h = math.max(#lines, 2) * (lh + 2 * u) + 20 * u
    local x, y = math.round((28 - slide) * u), math.round(vh * 0.14)
    local chrome = (BANNER + HEAD + FOOT + 12 + 8) * u + desc_h
    -- Raise the panel on short screens to fit at least three rows.
    y = math.max(0, math.min(y, math.round(vh - chrome - 3 * ROW * u)))
    local fit = math.floor((vh - y - chrome) / (ROW * u))
    local shown = math.min(#rows, math.max(3, fit))
    if inside and rows == district_rows then shown = math.min(shown, 4) end
    first = math.clamp(first, active - shown + 1, active)
    first = math.clamp(first, 1, #rows - shown + 1)
    local list_h = shown * ROW * u + 12 * u
    local total = (BANNER + HEAD + FOOT) * u + list_h + desc_h

    -- Keep the panel visible against bright skies.
    for i = 1, 3 do
        local g = i * 4 * u
        box(x - g, y - g + 3 * u, width + g * 2, total + g * 2, {0, 0, 0, 0.09}, (8 + i * 4) * u)
    end
    box(x, y + BANNER * u, width, total - BANNER * u, night, 8 * u)
    banner(x, y, width)
    y += BANNER * u

    local cy = y + HEAD * u / 2
    if inside then
        local w = label(x + 18 * u, cy, "Main menu", muted, "small")
        chevron(x + 18 * u + w + 11 * u, cy, 1, faint)
        label(x + 18 * u + w + 20 * u, cy, categories[selected].label, paper, "small")
    else
        label(x + 18 * u, cy, "Main menu", paper, "small")
    end
    label(x + width - 18 * u, cy, string.format("%d/%d", active, #rows), faint, "tiny", true)
    box(x + 12 * u, y + HEAD * u - 1, width - 24 * u, 1, {faint[1], faint[2], faint[3], 0.35})
    y += HEAD * u

    -- The highlight glides between rows but never leaves the visible window.
    local by = y + 6 * u + math.clamp(cursor - first, 0, shown - 1) * ROW * u
    box(x + 8 * u, by, width - 16 * u, ROW * u, focus, 6 * u)
    box(x + 8 * u, by + 9 * u, 3 * u, ROW * u - 18 * u, coral, 1.5 * u)
    for i = first, first + shown - 1 do
        local row = rows[i]
        local current = i == active
        local ry = y + 6 * u + (i - first + 0.5) * ROW * u
        label(x + 22 * u, ry, row.label, current and paper or soft)
        if inside then
            control(row, x + width - 20 * u, ry)
        else
            chevron(x + width - 22 * u, ry, 1, current and paper or faint)
        end
    end
    y += list_h

    box(x + 12 * u, y, width - 24 * u, 1, {faint[1], faint[2], faint[3], 0.35})
    for i, line in ipairs(lines) do
        label(x + 18 * u, y + 10 * u + (i - 0.5) * (lh + 2 * u), line, muted, "small")
    end
    y += desc_h

    -- Cover the top corners to match the panel above.
    box(x, y, width, FOOT * u, deep, 8 * u)
    box(x, y, width, FOOT * u / 2, deep)
    local fy = y + FOOT * u / 2
    local pad = UI.input.device() == "pad"
    local hx = key_hint(x + 16 * u, fy, pad and "A" or "Enter", rows[active].spot and "Teleport" or "Select")
    if inside and adjustable(rows[active]) then hx = key_hint(hx, fy, "< >", "Change") end
    key_hint(hx, fy, pad and "B" or "Bksp", "Back")
end)

-- UI callbacks queue actions because VISE runs game calls on the script tick.
local function game_tick()
    travel.tick()
    local open = UI.is_open(menu)
    if not (open or pending or police.on) then return end
    local ped = H.player_ped()
    if not ped then return end
    if pending then
        pending = false
        for _, cat in ipairs(categories) do
            for _, row in ipairs(cat.rows) do
                if row.queued then
                    row.queued = false
                    row.apply(row, ped)
                end
            end
        end
    end
    local level = police.tick(ped)
    if level and open then wanted.value = math.min(level, wanted.max) end
end

UI.open_with(menu, { key = "F5", pad = { "LB", "DPAD_RIGHT" } })
vise.on_tick(function(...)
    UI.tick(...)
    game_tick()
end)
vise.on_unload(function()
    travel.cancel()
    police.restore()
    vise.log("floyy_trainer unloaded")
end)
vise.log("floyy_trainer loaded")
