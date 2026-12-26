-- ABOUTME: Plans the Temperature Tower: range per filament type, block temperatures, the
-- ABOUTME: base, one M104 insert height per block, badge text, and validation. Pure.

local M = {}

M.CEILING = 300            -- hottest allowed start [C] (Erik's hotends)
M.FLOOR = 155              -- coolest allowed end [C] (Orca's)
M.DEFAULT_STEP = 5         -- drop per block [C]
M.BASE_MIN_LAYERS = 5
M.BLOCK_SVG = "temperature_tower_block.svg"
M.WEDGE_SVG = "temperature_tower_wedge.svg"

-- Block geometry in block-local mm: x from the left edge, y from the front
-- (-Y) face, z from the block's bottom (tests/temperature_tower_block.md).
M.BLOCK_H = 10.0
M.BLOCK_D = 10.0
M.BLOCK_W_TOP = 44.5
M.BLOCK_W_BOTTOM = 30.76
M.FOOT_X = 9.70           -- the bottom edge runs x 9.70..40.46
M.WEDGE_X, M.WEDGE_Y, M.WEDGE_Z, M.WEDGE_H = 7.25, 2.4, 4.6, 4.6
M.SPIKE_X, M.SPIKE_Y, M.SPIKE_Z, M.SPIKE_R, M.SPIKE_H = 38.53, 5.0, 0.99, 1.2, 7.5
M.LABEL_X, M.LABEL_Z = 22.375, 2.3   -- label centre on the front face's solid band
M.LABEL_LINE_HEIGHT = 5.5            -- digits ~4 mm tall: fit the 4.6 mm band
M.LABEL_DEPTH = 0.8

M.BADGE_LINE_HEIGHT = 7.0  -- the badge has full stops; 7 mm is where they print
M.BADGE_MAX_W = 150.0      -- base, badge and brim stay on a 180 mm bed
M.BADGE_PAD = 1.0

-- Orca's start/end per filament type; types it lacks center on the slot's
-- temperature.
local RANGES = {
    PLA = {230, 190}, ABS = {270, 230}, ASA = {270, 230},
    PETG = {250, 230}, PET = {250, 230}, PCTG = {280, 240},
    TPU = {240, 210}, FLEX = {240, 210}, TPE = {240, 210},
    ["PA-CF"] = {320, 280}, ["PET-CF"] = {320, 280},
}
local FALLBACK_SPAN = 20

local function round_z(z)
    return math.floor(z * 1e6 + 0.5) / 1e6
end

local function whole(x)
    return type(x) == "number" and x == math.floor(x)
end

--- Start and end [C] for a filament, or nil when neither the type nor the
--- temperature is known.
function M.auto_range(filament_type, temperature)
    local row = type(filament_type) == "string" and RANGES[filament_type:upper()]
    if row then return row[1], row[2] end
    if type(temperature) == "number" then
        local center = math.floor(temperature / 5 + 0.5) * 5
        return center + FALLBACK_SPAN, center - FALLBACK_SPAN
    end
    return nil
end

--- Conditions line, range line, and the note when given.
function M.badge_text(S, plan)
    local first = {}
    if type(S.filament_type) == "string" and S.filament_type ~= "" then
        table.insert(first, S.filament_type)
    end
    table.insert(first, string.format("%g", S.nozzle) .. (S.high_flow == true and "HF" or ""))
    table.insert(first, string.format("%.2fmm", plan.h))
    local second = {string.format("%d-%dC", plan.temps[1], plan.temps[plan.n]),
                    string.format("-%gC", plan.step)}
    if type(S.slowdown) == "number" then
        table.insert(second, S.slowdown > 0 and string.format("slow %gs", S.slowdown) or "slow off")
    end
    local text = table.concat(first, "  ") .. "\n" .. table.concat(second, "  ")
    if S.note and S.note ~= "" then text = text .. "\n" .. S.note end
    return text
end

--- The whole plan, or {error = "TEMPTOWER: ..."}. S is the settings table (see tests).
function M.build(S)
    local start, end_ = S.temp_start, S.temp_end
    if start == nil or end_ == nil then
        local auto_start, auto_end = M.auto_range(S.filament_type, S.temperature)
        if auto_start == nil then return {error = "TEMPTOWER: NO TYPE"} end
        start = start or math.min(auto_start, M.CEILING)
        end_ = end_ or auto_end
    end
    local step = S.temp_step or M.DEFAULT_STEP
    if not (whole(start) and whole(end_) and whole(step)) or step < 1
       or start > M.CEILING or end_ < M.FLOOR or end_ > start - step then
        return {error = "TEMPTOWER: BAD RANGE"}
    end

    local h = S.nozzle / 2
    local n = math.floor((start - end_) / step + 1e-9) + 1
    local base_layers = math.max(M.BASE_MIN_LAYERS, (S.disable_fan_first_layers or 0) + 1)
    local base_h = base_layers * h
    local height = base_h + n * M.BLOCK_H
    if type(S.max_print_height) == "number" and height > S.max_print_height then
        return {error = "TEMPTOWER: TOO TALL"}
    end

    local temps, inserts = {}, {}
    for i = 0, n - 1 do
        temps[i + 1] = start - i * step
        -- block 0 changes on the base's top layer; the others on their first layer
        local z = (i == 0) and (base_h - h / 2) or (base_h + i * M.BLOCK_H + h / 2)
        inserts[i + 1] = {z = round_z(z), gcode = string.format("M104 T%d S%d", S.tool - 1, temps[i + 1])}
    end
    local plan = {h = h, n = n, step = step, temps = temps, base_layers = base_layers,
                  base_h = base_h, height = height, inserts = inserts}
    plan.badge_text = M.badge_text(S, plan)
    return plan
end

return M
