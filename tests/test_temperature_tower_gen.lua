-- ABOUTME: Tests for the Temperature Tower planner: auto ranges per filament type, block
-- ABOUTME: count and temperatures, base layers, insert heights, badge text, and validation.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local gen = require("temperature_tower_gen")

local function settings(overrides)
    local S = {
        temp_start = nil, temp_end = nil, temp_step = 5,
        filament_type = "ASA", temperature = 270,
        nozzle = 0.4, high_flow = true,
        disable_fan_first_layers = 4, slowdown = 10,
        max_print_height = 270, tool = 1, note = "Numakers ASA",
    }
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

local function ranged(start, end_, overrides)
    local o = overrides or {}
    o.temp_start, o.temp_end = start, end_
    return settings(o)
end

t.test("auto range table", function()
    for _, row in ipairs{{"ASA", 270, 230}, {"ABS", 270, 230}, {"PLA", 230, 190}, {"PETG", 250, 230},
                         {"PET", 250, 230}, {"FLEX", 240, 210}, {"TPU", 240, 210}, {"PCTG", 280, 240}} do
        local s, e = gen.auto_range(row[1], 999)
        t.eq(s, row[2], row[1]); t.eq(e, row[3], row[1])
    end
end)

t.test("unknown type centers on the temperature", function()
    local p = gen.build(settings{filament_type = "PC", temperature = 277})    -- 275 +- 20
    t.eq(p.temps[1], 295); t.eq(p.temps[p.n], 255)
end)

t.test("an auto start above the ceiling is capped", function()
    local p = gen.build(settings{filament_type = "PC", temperature = 287})    -- 285 + 20 = 305
    t.eq(p.temps[1], 300); t.eq(p.temps[p.n], 265)
    local q = gen.build(settings{filament_type = "PA-CF"})                  -- 320/280
    t.eq(q.temps[1], 300); t.eq(q.n, 5); t.eq(q.temps[5], 280)
end)

t.test("defaults for ASA", function()
    local p = gen.build(settings())
    t.eq(p.error, nil)
    t.eq(p.n, 9); t.eq(p.temps[1], 270); t.eq(p.temps[9], 230)
    t.near(p.h, 0.2, 1e-12); t.eq(p.base_layers, 5); t.near(p.base_h, 1.0, 1e-9)
    t.near(p.height, 91.0, 1e-9)
    t.eq(#p.inserts, 9)
    t.eq(p.inserts[1].z, 0.9); t.eq(p.inserts[1].gcode, "M104 T0 S270")    -- base's top layer
    t.eq(p.inserts[2].z, 11.1); t.eq(p.inserts[2].gcode, "M104 T0 S265")
    t.eq(p.inserts[9].z, 81.1); t.eq(p.inserts[9].gcode, "M104 T0 S230")
    for i = 2, 9 do t.eq(p.inserts[i].z > p.inserts[i - 1].z, true, "ascending at " .. i) end
end)

t.test("tool 3 targets T2", function()
    t.eq(gen.build(settings{tool = 3}).inserts[1].gcode, "M104 T2 S270")
end)

t.test("fan-off layers deepen the base", function()
    local p = gen.build(settings{disable_fan_first_layers = 6})
    t.eq(p.base_layers, 7); t.near(p.base_h, 1.4, 1e-9)
end)

t.test("insert heights at a 0.6 nozzle", function()
    local p = gen.build(settings{nozzle = 0.6})
    t.near(p.h, 0.3, 1e-12); t.near(p.base_h, 1.5, 1e-9)
    t.eq(p.inserts[1].z, 1.35); t.eq(p.inserts[2].z, 11.65)
end)

t.test("garbage fields use the auto range", function()
    local p = gen.build(ranged(nil, 240))                -- the start field didn't parse
    t.eq(p.temps[1], 270); t.eq(p.temps[p.n], 240)
end)

t.test("uneven step stops at the last whole block", function()
    local p = gen.build(ranged(270, 231))
    t.eq(p.n, 8); t.eq(p.temps[8], 235)
    t.eq(p.badge_text:find("270-235C", 1, true) ~= nil, true)
end)

t.test("badge lines", function()
    t.eq(gen.build(settings()).badge_text, "ASA  0.4HF  0.20mm\n270-230C  -5C  slow 10s\nNumakers ASA")
    t.eq(gen.build(settings{slowdown = 0, note = ""}).badge_text, "ASA  0.4HF  0.20mm\n270-230C  -5C  slow off")
end)

t.test("errors", function()
    t.eq(gen.build(ranged(310, 270)).error, "TEMPTOWER: BAD RANGE")
    t.eq(gen.build(ranged(200, 150)).error, "TEMPTOWER: BAD RANGE")
    t.eq(gen.build(ranged(270, 230, {temp_step = 0})).error, "TEMPTOWER: BAD RANGE")
    t.eq(gen.build(ranged(270, 268)).error, "TEMPTOWER: BAD RANGE")
    t.eq(gen.build(ranged(270.5, 230)).error, "TEMPTOWER: BAD RANGE")
    t.eq(gen.build(settings{max_print_height = 50}).error, "TEMPTOWER: TOO TALL")
    t.eq(gen.build(settings{filament_type = false, temperature = false}).error, "TEMPTOWER: NO TYPE")
end)

t.run()
