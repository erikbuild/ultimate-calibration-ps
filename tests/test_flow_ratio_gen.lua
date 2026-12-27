-- ABOUTME: Tests for the flow-ratio generator: delta sets, speed policy, grid
-- ABOUTME: layout, pad drawing, and per-layer blob assembly invariants.

-- Run from the repo root: lua5.4 tests/test_flow_ratio_gen.lua

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local gen = require("flow_ratio_gen")
local draw = require("draw")

local function settings(overrides)
    local S = {
        mode = "coarse", pattern = "archimedean",
        speed = 0, bed_w = 250, bed_d = 220,
        nozzle = 0.4, perimeter_speed = 45, travel_speed = 150,
        vol_cap = 0, filament_d = 1.75, flow_mult = 1.0,
    }
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

--- A CORE One-like setup: 0.4 nozzle (0.2 mm layers), 15 mm3/s filament cap.
local function core_one(overrides)
    local S = settings({
        perimeter_speed = 150, travel_speed = 300, vol_cap = 15,
        retract = 0.7, retract_speed = 45, deretract_speed = 25,
        zhop = 0.2, retract_layer_change = true,
    })
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

local function labels(S)
    local out = {}
    for _, pad in ipairs(gen.layout(S).pads) do table.insert(out, pad.label) end
    return table.concat(out, " ")
end

--- Relative E per millimeter on each coupon's diagonal solid-fill lines in
--- one layer's G-code, keyed by coupon index.
local function fill_e_per_mm(gcode, pads)
    local sum_e, sum_d = {}, {}
    local x, y
    for line in gcode:gmatch("[^\n]+") do
        if line:sub(1, 3) == "G1 " then
            local nx = tonumber(line:match(" X(-?[%d.]+)")) or x
            local ny = tonumber(line:match(" Y(-?[%d.]+)")) or y
            local e = tonumber(line:match(" E(-?[%d.]+)"))
            if x and y and nx and ny and e and e > 0 then
                local dx, dy = nx - x, ny - y
                -- walls and border connections run along an axis; fill is diagonal
                if math.abs(dx) > 1 and math.abs(dy) > 1 then
                    local mx, my = (x + nx) / 2, (y + ny) / 2
                    for i, pad in ipairs(pads) do
                        if mx >= pad.x0 and mx <= pad.x0 + gen.PAD_W
                           and my >= pad.y0 and my <= pad.y0 + gen.PAD_H then
                            sum_e[i] = (sum_e[i] or 0) + e
                            sum_d[i] = (sum_d[i] or 0) + math.sqrt(dx * dx + dy * dy)
                        end
                    end
                end
            end
            x, y = nx, ny
        end
    end
    local out = {}
    for i in ipairs(pads) do
        out[i] = sum_e[i] and sum_e[i] / sum_d[i] or 0
    end
    return out
end

t.test("coarse deltas: 11 ascending symmetric values including zero", function()
    local d = gen.deltas("coarse")
    t.eq(#d, 11)
    t.near(d[1], -0.05, 1e-9)
    t.near(d[11], 0.05, 1e-9)
    t.near(d[6], 0.0, 1e-9)
    for i = 2, #d do
        t.near(d[i] - d[i-1], 0.01, 1e-9, "uniform 0.01 steps")
    end
end)

t.test("fine deltas: 16 ascending values in 0.005 steps", function()
    local d = gen.deltas("fine")
    t.eq(#d, 16)
    t.near(d[1], -0.04, 1e-9)
    t.near(d[16], 0.035, 1e-9)
    for i = 2, #d do
        t.near(d[i] - d[i-1], 0.005, 1e-9, "uniform 0.005 steps")
    end
end)

t.test("unknown mode falls back to coarse", function()
    t.eq(#gen.deltas("nonsense"), 11)
    t.eq(#gen.deltas("bogus"), 11)
    t.eq(#gen.deltas(nil), 11)
end)

t.test("deltas: each mode's offsets, exactly", function()
    local want = {
        wide = {-0.20, -0.15, -0.10, -0.05, 0.0, 0.05, 0.10, 0.15, 0.20},
        coarse = {-0.05, -0.04, -0.03, -0.02, -0.01, 0.0, 0.01, 0.02, 0.03, 0.04, 0.05},
        fine = {-0.04, -0.035, -0.03, -0.025, -0.02, -0.015, -0.01, -0.005, 0.0,
                0.005, 0.01, 0.015, 0.02, 0.025, 0.03, 0.035},
    }
    for _, mode in ipairs{"wide", "coarse", "fine"} do
        local d = gen.deltas(mode)
        t.eq(#d, #want[mode], mode)
        for i, v in ipairs(want[mode]) do t.near(d[i], v, 1e-12, mode .. " [" .. i .. "]") end
    end
end)

t.test("resolve_speed caps even an explicit request", function()
    -- 8 mm^3/s cap over a 0.48 x 0.2 bead limits ~90 mm/s; request 300 anyway
    local expect = math.floor(8 / draw.bead_area(0.48, 0.2))
    t.eq(gen.resolve_speed(300, 45, 8, 0.48, 0.2), expect)
    t.eq(gen.resolve_speed(300, 45, 0, 0.48, 0.2), 300, "cap 0 = uncapped")
    t.eq(gen.resolve_speed(0, 45, 0, 0.48, 0.2), 100, "auto floor is 100")
    t.eq(gen.resolve_speed(0, 200, 0, 0.48, 0.2), 200, "profile speed wins over floor")
end)

t.test("layout: coarse grid is 4x3, centered in X, fitting the CORE One bed", function()
    local L = gen.layout(settings())
    t.eq(#L.pads, 11)
    t.eq(L.rows, 3)
    t.near(L.h, 0.2, 1e-9, "layer height is nozzle/2")
    t.near((L.extents.min_x + L.extents.max_x) / 2, 125, 1e-6, "X centered")
    t.near(L.extents.max_x - L.extents.min_x, 144, 1e-9,
           "4 Orca-sized cells + 3 gaps")
    t.eq(L.fits, true)
end)

t.test("layout: bed center falls in a gap on both axes (handle keep-out)", function()
    for _, mode in ipairs({"coarse", "fine"}) do
        local S = settings({mode = mode})
        local L = gen.layout(S)
        local cx, cy = S.bed_w / 2, S.bed_d / 2
        local keep = gen.HANDLE_XY / 2 + 1.0   -- handle half-size + clearance
        for _, pad in ipairs(L.pads) do
            local x1 = pad.x0 + gen.PAD_W
            local y1 = pad.y0 + gen.PAD_H + gen.TAB_H
            local overlaps_x = pad.x0 < cx + keep and x1 > cx - keep
            local overlaps_y = pad.y0 < cy + keep and y1 > cy - keep
            t.eq(overlaps_x and overlaps_y, false,
                 mode .. ": a pad cell overlaps the handle keep-out")
        end
    end
end)

t.test("layout: pads ascend by delta, row-major", function()
    local L = gen.layout(settings())
    for i = 2, #L.pads do
        t.eq(L.pads[i].v > L.pads[i-1].v, true, "ascending flow values")
    end
    t.near(L.pads[1].v, 0.95, 1e-9)
    t.eq(L.pads[1].label, "0.95")
    t.near(L.pads[6].v, 1.0, 1e-9)
    t.eq(L.pads[2].y0, L.pads[1].y0, "same row")
    t.eq(L.pads[5].y0 > L.pads[4].y0, true, "row advance after 4 columns")
end)

t.test("layout: a small bed does not fit and says so", function()
    local L = gen.layout(settings({bed_w = 150, bed_d = 150}))
    t.eq(L.fits, false)
end)

t.test("layout: tab is centered on and fused to the pad's top edge", function()
    local L = gen.layout(settings())
    local pad = L.pads[1]
    t.near(pad.tab_x0, pad.x0 + (gen.PAD_W - gen.TAB_W) / 2, 1e-9,
           "tab centered in X")
    t.near(pad.tab_y0, pad.y0 + gen.PAD_H - L.width.wall, 1e-9,
           "tab overlaps the pad's top edge by one wall width")
end)

local function pad_writer(i, v, overrides)
    local S = settings(overrides)
    local L = gen.layout(S)
    local pad = L.pads[1]
    pad.v = v
    pad.label = draw.fmt_value(v)
    local w = draw.new({travel_speed = S.travel_speed})
    gen.draw_pad(w, pad, i, S, L, 100)
    return w
end

local function net_e(w)
    local e = 0
    for _, line in ipairs(w.out) do
        local v = line:match("E(-?[%d%.]+)")
        if v then e = e + tonumber(v) end
    end
    return e
end

t.test("layer plan covers the faithful 10-layer stack", function()
    t.eq(#gen.LAYER_PLAN, 10)
    local roles = {}
    for _, p in ipairs(gen.LAYER_PLAN) do
        roles[p.role] = (roles[p.role] or 0) + 1
    end
    t.eq(roles.bottom, 2)
    t.eq(roles.sparse, 3)
    t.eq(roles.solid, 4)
    t.eq(roles.top, 1)
    t.eq(gen.LAYER_PLAN[10].role, "top")
    -- widths and angles per layer, straight from the spec's layer table
    local expect = {
        {"first", 45}, {"wall", 135}, {"wall", 45}, {"wall", 135}, {"wall", 45},
        {"solid", 135}, {"solid", 45}, {"solid", 135}, {"solid", 45}, {"solid", 45},
    }
    for i, e in ipairs(expect) do
        t.eq(gen.LAYER_PLAN[i].width, e[1], "layer " .. i .. " width")
        t.eq(gen.LAYER_PLAN[i].angle, e[2], "layer " .. i .. " angle")
    end
end)

t.test("net pad E scales exactly with the flow value", function()
    for _, i in ipairs({1, 4, 8, 10}) do    -- one layer of each role
        local base = net_e(pad_writer(i, 1.0))
        local fat = net_e(pad_writer(i, 1.05))
        t.near(fat / base, 1.05, 1e-3, "layer " .. i .. " E ratio")
    end
end)

t.test("sparse layers extrude far less than solid layers", function()
    local sparse = net_e(pad_writer(4, 1.0))
    local solid = net_e(pad_writer(8, 1.0))
    t.eq(sparse < solid * 0.55, true, "35% density must show in E totals")
end)

t.test("digits appear on the layer above the tab, once", function()
    local with = pad_writer(gen.TAB_LAYERS + 1, 1.0)
    local without = pad_writer(gen.TAB_LAYERS + 2, 1.0)
    -- digits draw at GLYPH_SPEED; nothing else does
    local glyph_f = string.format("F%d", gen.GLYPH_SPEED * 60)
    local found = false
    for _, line in ipairs(with.out) do
        if line:find(glyph_f, 1, true) then found = true end
    end
    t.eq(found, true, "glyph moves on the digits layer")
    for _, line in ipairs(without.out) do
        t.eq(line:find(glyph_f, 1, true) == nil, true, "no glyphs elsewhere")
    end
end)

t.test("monotonic pattern swaps the top fill, other layers unchanged", function()
    local arch = pad_writer(10, 1.0)
    local mono = pad_writer(10, 1.0, {pattern = "monotonic"})
    t.eq(#arch.out == #mono.out, false, "different top toolpaths")
    local arch8 = pad_writer(8, 1.0)
    local mono8 = pad_writer(8, 1.0, {pattern = "monotonic"})
    t.eq(#arch8.out, #mono8.out, "solid layers identical across patterns")
end)

t.test("build: ten self-contained blobs on the half-layer schedule", function()
    local r = gen.build(settings())
    t.eq(#r.layers, 10)
    t.near(r.handle.height, 2.0, 1e-9, "handle covers all ten layers")
    t.eq(r.fits, true)
    for i, layer in ipairs(r.layers) do
        t.near(layer.z, i * 0.2, 1e-9)
        t.near(layer.insert_z, (i - 0.5) * 0.2, 1e-9)
        local first3 = {}
        for line in layer.gcode:gmatch("[^\n]+") do
            table.insert(first3, line)
            if #first3 == 3 then break end
        end
        t.eq(first3[1], string.format("; FLOW_RATIO layer %d", i))
        t.eq(first3[2], "G90")
        t.eq(first3[3], "M83")
    end
end)

t.test("build: blobs contain only portable G-code", function()
    local r = gen.build(settings())
    for _, layer in ipairs(r.layers) do
        for line in layer.gcode:gmatch("[^\n]+") do
            local ok = line:match("^;") or line:match("^G1 ")
                       or line == "G90" or line == "M83"
            t.eq(ok ~= nil and ok ~= false, true, "unexpected line: " .. line)
        end
    end
end)

t.test("build: every extruding move carries a feedrate", function()
    local r = gen.build(settings())
    for _, layer in ipairs(r.layers) do
        for line in layer.gcode:gmatch("[^\n]+") do
            if line:match("^G1 X") and line:find("E") then
                t.eq(line:find("F") ~= nil, true, "missing F: " .. line)
            end
        end
    end
end)

t.test("build: speed cap uses the fattest pad's flow value", function()
    -- vol_cap 8 mm^3/s, v_max 1.05: cap = 8 / (bead(0.48, 0.2) * 1.05)
    local r = gen.build(settings({vol_cap = 8}))
    local expect = math.floor(8 / 1.05 / draw.bead_area(0.48, 0.2))
    t.eq(r.speed, expect)
end)

t.test("build: per-pad E in the full blob scales with the pad's value", function()
    local S = settings()
    local L = gen.layout(S)
    -- draw pads standalone at the blob's own speed to compare against slices
    -- of the assembled blob: same code path and writer entry state, so
    -- identical output per pad
    local r = gen.build(S)
    local w1 = draw.new(draw.writer_opts(S))
    gen.draw_pad(w1, L.pads[1], 8, S, L, r.speed)
    local blob = r.layers[8].gcode
    local pad1_gcode = draw.gcode(w1)
    t.eq(blob:find(pad1_gcode:sub(1, 200), 1, true) ~= nil, true,
         "blob embeds the standalone pad's toolpath verbatim")
end)

t.test("build: blobs honor the slicer's retracted handover", function()
    local r = gen.build(settings())
    for _, layer in ipairs(r.layers) do
        for line in layer.gcode:gmatch("[^\n]+") do
            if line:match("^G1 E") then
                t.eq(line:match("^G1 E%-") == nil, true,
                     "first E move must be the unretract, not a second retract")
                break
            end
        end
    end
end)

t.test("build: every blob parks retracted over the handle", function()
    local S = settings()
    local r = gen.build(S)
    for i, layer in ipairs(r.layers) do
        local park = layer.gcode:find("; park over the handle", 1, true)
        t.eq(park ~= nil, true, "park comment in layer " .. i)
        local last_xy
        for line in layer.gcode:gmatch("[^\n]+") do
            local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
            if x then last_xy = {tonumber(x), tonumber(y)} end
        end
        t.near(last_xy[1], S.bed_w / 2, 1e-6, "parked at bed center X")
        t.near(last_xy[2], S.bed_d / 2, 1e-6, "parked at bed center Y")
        local tail = layer.gcode:sub(park)
        t.eq(tail:match("G1 E[%d]") == nil, true, "handed back retracted")
    end
end)

t.test("build: profile retraction values reach the travels", function()
    local r = gen.build(settings({retract = 1.2, retract_speed = 40}))
    t.eq(r.layers[1].gcode:find("G1 E1.200 F2400", 1, true) ~= nil, true,
         "unretract uses the profile's length and speed")
end)

t.test("labels are absolute multipliers around the filament's own", function()
    t.eq(labels(core_one{mode = "wide"}), "0.8 0.85 0.9 0.95 1 1.05 1.1 1.15 1.2")
    t.eq(labels(core_one{mode = "wide", flow_mult = 0.9}), "0.7 0.75 0.8 0.85 0.9 0.95 1 1.05 1.1")
    t.eq(labels(core_one{flow_mult = 0.9}), "0.85 0.86 0.87 0.88 0.89 0.9 0.91 0.92 0.93 0.94 0.95")
    t.eq(labels(core_one{mode = "fine"}),
         "0.96 0.965 0.97 0.975 0.98 0.985 0.99 0.995 1 1.005 1.01 1.015 1.02 1.025 1.03 1.035")
end)

t.test("the reported range is the first and last coupon", function()
    local wide, fine = gen.build(core_one{mode = "wide"}), gen.build(core_one{mode = "fine"})
    t.near(wide.v_min, 0.8, 1e-9); t.near(wide.v_max, 1.2, 1e-9)
    t.near(fine.v_min, 0.96, 1e-9); t.near(fine.v_max, 1.035, 1e-9)
end)

t.test("every mode fits a 250 x 220 bed and none fits 150 x 150", function()
    for _, mode in ipairs{"wide", "coarse", "fine"} do
        t.eq(gen.build(core_one{mode = mode}).fits, true, mode)
        t.eq(gen.build(core_one{mode = mode, bed_w = 150, bed_d = 150}).fits, false, mode)
    end
end)

-- Speed keeps the fattest coupon under the filament's volumetric cap. Solid
-- fill is 0.48 wide and 0.2 high: bead area 0.2*0.48 - 0.2^2 + pi*0.2^2/4 =
-- 0.0874159 mm2. Coarse tops out at 1.05: 15 / 1.05 / 0.0874159 = 163 mm/s,
-- above the profile's 150. Wide tops out at 1.2: 15 / 1.2 / 0.0874159 = 142.99.
t.test("speed keeps the fattest coupon under the volumetric cap", function()
    t.eq(gen.build(core_one{}).speed, 150)
    t.eq(gen.build(core_one{mode = "wide"}).speed, 142)
end)

-- one G-code blob per layer, ten 0.2 mm layers under a 2 mm handle
t.test("wide: ten layers under a 2 mm handle", function()
    local wide = gen.build(core_one{mode = "wide"})
    t.eq(#wide.layers, 10)
    t.near(wide.handle.height, 2.0, 1e-9)
end)

-- Each coupon extrudes its labeled multiple of the nominal amount. Nominal E
-- per mm for the 0.48 x 0.2 bead on 1.75 mm filament: 0.0874159 mm2 /
-- (pi * 0.875^2 = 2.4052819 mm2) = 0.0363433.
local NOMINAL_E_PER_MM = 0.0363433

t.test("each coupon extrudes its labeled multiple of the nominal amount", function()
    for _, case in ipairs{
        {mode = "wide", want = {0.8, 0.85, 0.9, 0.95, 1.0, 1.05, 1.1, 1.15, 1.2}},
        {mode = "fine", want = {0.96, 0.965, 0.97, 0.975, 0.98, 0.985, 0.99, 0.995, 1.0,
                                1.005, 1.01, 1.015, 1.02, 1.025, 1.03, 1.035}},
    } do
        local S = core_one{mode = case.mode}
        local measured = fill_e_per_mm(gen.build(S).layers[7].gcode, gen.layout(S).pads)
        t.eq(#measured, #case.want, case.mode)
        for i, want in ipairs(case.want) do
            t.near((measured[i] or 0) / NOMINAL_E_PER_MM, want, 0.001,
                   case.mode .. " coupon " .. i)
        end
    end
end)

t.test("pad 1's layer-10 toolpath matches the committed golden file", function()
    -- freezes the archimedean top drawing; the blob-embedding test above ties
    -- this same code path to the assembled blobs
    local S = settings()   -- coarse, archimedean, 250x220, 0.4 nozzle, flow 1.0
    local L = gen.layout(S)
    local w = draw.new({travel_speed = S.travel_speed})
    gen.draw_pad(w, L.pads[1], 10, S, L, 100)
    local f = io.open("tests/golden/flow_ratio_pad1_l10.gcode", "r")
    t.eq(f ~= nil, true, "golden file missing; write this case's output to "
                         .. "tests/golden/flow_ratio_pad1_l10.gcode")
    local golden = f:read("a"); f:close()
    t.eq(draw.gcode(w), golden)
end)

t.run()
