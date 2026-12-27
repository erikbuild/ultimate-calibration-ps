-- ABOUTME: Tests for the Max Volumetric Flow generator: bead geometry, Orca's per-layer
-- ABOUTME: speed schedule, validation, and the note badge text.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local gen = require("max_volumetric_flow_gen")

local function settings(overrides)
    local S = {
        flow_start = 5, flow_end = 20, flow_step = 0.5,
        nozzle = 0.4, flow_mult = 1.0,
        temperature = 270, high_flow = true, note = "Numakers ASA", filament_type = "ASA",
        bed_w = 250,
    }
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

t.test("bead at 0.4: 0.32 x 0.70, area 0.20202", function()
    local h, w, a = gen.bead(0.4)
    t.near(h, 0.32, 1e-12); t.near(w, 0.70, 1e-12); t.near(a, 0.202025, 1e-6)
end)

t.test("defaults: 94 layers, 30.08 mm, 26 -> 99 mm/s, top 20.04 (stops at end)", function()
    local p = gen.build(settings())
    t.eq(p.layers, 94); t.near(p.height, 30.08, 1e-9)
    t.eq(p.speeds[1], 26); t.eq(p.speeds[94], 99); t.near(p.top_flow, 20.04, 1e-9)
    for k = 2, 94 do t.eq(p.speeds[k] >= p.speeds[k - 1], true, "monotonic at " .. k) end
end)

t.test("flow multiplier 0.95 raises speed: top 104", function()
    t.eq(gen.build(settings{flow_mult = 0.95}).speeds[94], 104)
end)

t.test("0.25 nozzle: h 0.2, 150 layers, top 253", function()
    local p = gen.build(settings{nozzle = 0.25})
    t.near(p.h, 0.2, 1e-12); t.eq(p.layers, 150); t.eq(p.speeds[150], 253)
end)

t.test("0.6 nozzle: 63 layers, top flow 20.12 shown as 20.1", function()
    local p = gen.build(settings{nozzle = 0.6})
    t.eq(p.layers, 63); t.near(p.top_flow, 20.12, 1e-9)
    t.eq(p.badge_text:find("5-20.1 mm3/s", 1, true) ~= nil, true)
end)

t.test("non-integer height rounds: step 0.3 -> 156 layers", function()
    t.eq(gen.build(settings{flow_step = 0.3}).layers, 156)
end)

t.test("end = start + step in 0.1 steps validates", function()
    local p = gen.build(settings{flow_start = 0.2, flow_end = 0.3, flow_step = 0.1})
    t.eq(p.error, nil); t.eq(p.layers, 3)
end)

t.test("BAD RANGE cases", function()
    for _, o in ipairs{{flow_start = 0}, {flow_step = 0}, {flow_end = 5.4}, {flow_end = 53.1}} do
        t.eq(gen.build(settings(o)).error, "MAXFLOW: BAD RANGE")
    end
    t.eq(gen.build(settings{flow_end = 53}).layers, 300)      -- the limit itself is allowed
end)

t.test("BED TOO SMALL below 200", function()
    t.eq(gen.build(settings{bed_w = 199}).error, "MAXFLOW: BED TOO SMALL")
    t.eq(gen.build(settings{bed_w = 200}).error, nil)
end)

t.test("badge text: type and conditions on line 1, the note on line 2; minimal is one line", function()
    t.eq(gen.build(settings()).badge_text, "ASA  270C  0.4HF  5-20 mm3/s  +0.5/mm\nNumakers ASA")
    -- false stands in for an unreadable value: a nil override can't remove a
    -- key from the defaults table
    t.eq(gen.build(settings{note = "", temperature = false, high_flow = false,
                            filament_type = false}).badge_text,
         "0.4  5-20 mm3/s  +0.5/mm")
    t.eq(gen.build(settings{filament_type = ""}).badge_text,
         "270C  0.4HF  5-20 mm3/s  +0.5/mm\nNumakers ASA")
end)

t.test("speeds match the committed golden file", function()
    local f = io.open("tests/golden/max_volumetric_flow_speeds.txt", "r")
    t.eq(f ~= nil, true, "golden file missing; write this case's output to "
                         .. "tests/golden/max_volumetric_flow_speeds.txt")
    local golden = f:read("a"); f:close()
    t.eq(table.concat(gen.build(settings()).speeds, "\n") .. "\n", golden)
end)

t.run()
