-- ABOUTME: Tests for the PA pattern generator: speed resolution, layout math,
-- ABOUTME: bed clamping, and the per-layer blob assembly invariants.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local gen = require("pa_pattern_gen")
local draw = require("draw")

local function settings(overrides)
    local S = {
        pa_start = 0, pa_end = 0.08, pa_step = 0.005,
        speed = 0, accel = 0,
        bed_w = 250, bed_d = 220,
        flavor = "marlin2",
        layer_height = 0.2, nozzle = 0.4,
        perimeter_speed = 45, vol_cap = 0,
        filament_d = 1.75, flow_mult = 1.0,
    }
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

t.test("resolve_speed honors an explicit request", function()
    t.eq(gen.resolve_speed(150, 45, 0, 0.45, 0.2), 150)
end)

t.test("resolve_speed auto is at least 100 and volumetric-capped", function()
    t.eq(gen.resolve_speed(0, 45, 0, 0.45, 0.2), 100)
    -- cap: 8 mm^3/s over a 0.45 x 0.2 bead
    local expect = math.floor(8 / draw.bead_area(0.45, 0.2))
    t.eq(gen.resolve_speed(0, 45, 8, 0.45, 0.2), expect)
    t.eq(gen.resolve_speed(0, 200, 0, 0.45, 0.2), 200)
end)

t.test("default range gives 17 chevrons", function()
    local L = gen.layout(settings())
    t.eq(L.num_patterns, 17)
    t.eq(L.clamped, false)
end)

t.test("range with float noise still lands on the intended count", function()
    -- 0.06 / 0.005 = 11.999999... must give 12 + 1, not 13 + 1
    local L = gen.layout(settings({pa_end = 0.06}))
    t.eq(L.num_patterns, 13)
end)

t.test("layout fits the default bed with margin", function()
    local S = settings()
    local L = gen.layout(S)
    t.eq(L.frame_min_x >= 10, true, "left margin")
    t.eq(L.frame_min_x + L.frame_w <= S.bed_w - 10, true, "right margin")
    t.eq(L.tab_min_y + L.tab_h <= S.bed_d - 10, true, "rear margin")
    t.eq(L.frame_min_y >= 10, true, "front margin")
end)

t.test("handle sits inside the frame's left notch, Orca-style", function()
    local S = settings()
    local L = gen.layout(S)
    local cx, cy = S.bed_w / 2, S.bed_d / 2
    -- the auto-centered handle spans cx +/- 2.5, cy +/- 2.5; it must clear the
    -- left wall band and sit vertically centered in the frame
    t.eq(cx - 2.5 - (L.frame_min_x + L.wall_band) >= 0.5, true,
         "gap between the left wall and the handle")
    t.near(L.frame_min_y + L.frame_h / 2, cy, 1e-9, "frame vertically centered on the handle")
    -- chevron material at mid-height starts at pat_min_x + dx; the handle's
    -- right edge must clear it comfortably
    t.eq(L.pat_min_x + L.dx - (cx + 2.5) >= 5, true, "clearance to the chevron vertices")
end)

t.test("a 160 mm bed still fits the full default pattern", function()
    local L = gen.layout(settings({bed_w = 160}))
    t.eq(L.clamped, false)
    t.eq(L.num_patterns, 17)
end)

t.test("a 120 mm bed clamps under the notch placement", function()
    local L = gen.layout(settings({bed_w = 120}))
    t.eq(L.clamped, true)
    t.eq(L.num_patterns >= 2, true)
end)

t.test("narrow bed clamps the chevron count", function()
    local L = gen.layout(settings({bed_w = 80}))
    t.eq(L.clamped, true)
    t.eq(L.num_patterns < 17, true)
    t.eq(L.num_patterns >= 2, true)
end)

t.test("build produces 4 layers on the layer-height grid", function()
    local r = gen.build(settings())
    t.eq(#r.layers, 4)
    for i = 1, 4 do
        t.near(r.layers[i].z, i * 0.2, 1e-9)
        t.near(r.layers[i].insert_z, (i - 0.5) * 0.2, 1e-9)
    end
    t.near(r.handle.height, 0.8, 1e-9)
    t.eq(r.handle.size_xy, 5.0)
end)

t.test("every blob carries marker, G90 + M83, and no M204 when accel is 0", function()
    local r = gen.build(settings())
    for i, layer in ipairs(r.layers) do
        t.eq(layer.gcode:match("^; PA_PATTERN layer " .. i) ~= nil, true, "marker " .. i)
        -- Marlin-family G90 sets E absolute too; M83 must follow immediately
        -- or every relative E value becomes an absolute target (near-zero flow)
        t.eq(layer.gcode:find("\nG90\nM83\n", 1, true) ~= nil, true, "G90 then M83 " .. i)
        t.eq(layer.gcode:find("M204", 1, true), nil, "no M204 " .. i)
    end
end)

t.test("accel > 0 sets the printing acceleration in every blob", function()
    local r = gen.build(settings({accel = 4000}))
    for _, layer in ipairs(r.layers) do
        t.eq(layer.gcode:find("M204 P4000", 1, true) ~= nil, true)
    end
end)

t.test("a legacy Marlin pattern sets acceleration with M204 S", function()
    local r = gen.build(settings({accel = 4000, flavor = "marlin"}))
    for _, layer in ipairs(r.layers) do
        t.eq(layer.gcode:find("M204 S4000", 1, true) ~= nil, true)
    end
end)

t.test("an rrf pattern steps pressure advance on the drive of the tool it prints with", function()
    local r = gen.build(settings({flavor = "rrf", tool = 3}))
    for i, layer in ipairs(r.layers) do
        t.eq(layer.gcode:find("M572 D2 S", 1, true) ~= nil, true, "M572 D2 " .. i)
        t.eq(layer.gcode:find("M572 D0", 1, true), nil, "no M572 D0 " .. i)
    end
end)

t.test("an rrf pattern with no tool given steps drive 0", function()
    local r = gen.build(settings({flavor = "rrf"}))
    for i, layer in ipairs(r.layers) do
        t.eq(layer.gcode:find("M572 D0 S", 1, true) ~= nil, true, "M572 D0 " .. i)
    end
end)

t.test("an rrf pattern sets acceleration with M204 P", function()
    local r = gen.build(settings({accel = 4000, flavor = "rrf"}))
    for i, layer in ipairs(r.layers) do
        t.eq(layer.gcode:find("M204 P4000", 1, true) ~= nil, true, "M204 P " .. i)
        t.eq(layer.gcode:find("M204 S", 1, true), nil, "no M204 S " .. i)
    end
end)

t.test("a chevron-only layer sets PA once per column", function()
    local r = gen.build(settings())
    local n = 0
    for _ in r.layers[3].gcode:gmatch("M900 K") do n = n + 1 end
    t.eq(n, 17)
end)

t.test("the final layer resets PA to zero", function()
    local r = gen.build(settings({pa_start = 0.02}))
    local last = r.layers[4].gcode
    -- the very last M900 in the stream is the reset
    local final
    for cmd in last:gmatch("M900 K[%d%.]+") do final = cmd end
    t.eq(final, "M900 K0")
end)

t.test("prusabuddy blobs use M572", function()
    local r = gen.build(settings({flavor = "prusabuddy"}))
    t.eq(r.layers[3].gcode:find("M572 S", 1, true) ~= nil, true)
    t.eq(r.layers[3].gcode:find("M900", 1, true), nil)
end)

t.test("net E of a chevron-only layer matches the analytic volume", function()
    local S = settings()
    local r = gen.build(S)
    local total = 0
    for e in r.layers[3].gcode:gmatch("E(%-?[%d%.]+)") do
        total = total + tonumber(e)
    end
    -- retract/unretract pairs cancel; what remains is 17 chevrons x 3 walls
    -- x 2 legs x 30 mm, plus the frame-height prime line, at the pattern width
    local epm = draw.e_per_mm(1.125 * S.nozzle, S.layer_height, S.filament_d, S.flow_mult)
    local L = gen.layout(S)
    t.near(total, (17 * 3 * 2 * 30 + L.frame_h) * epm, 0.02)
end)

t.test("every extruding move carries a feedrate", function()
    local r = gen.build(settings())
    for _, layer in ipairs(r.layers) do
        for line in layer.gcode:gmatch("[^\n]+") do
            if line:match("^G1") and line:find("E", 1, true) then
                t.eq(line:find("F", 1, true) ~= nil, true, "missing F: " .. line)
            end
        end
    end
end)

t.test("layer 1 draws frame and tab; layers 3-4 draw only chevrons", function()
    local r = gen.build(settings())
    t.eq(#r.layers[1].gcode > #r.layers[3].gcode, true, "layer 1 includes anchor + tab")
    t.eq(#r.layers[2].gcode > #r.layers[3].gcode, true, "layer 2 includes glyphs")
    t.near(#r.layers[3].gcode, #r.layers[4].gcode, 40, "3 and 4 differ only by the PA reset")
end)

t.test("pa_end_effective reflects clamping", function()
    local r = gen.build(settings({bed_w = 80}))
    t.eq(r.clamped, true)
    t.eq(r.pa_end_effective < 0.08, true)
    local full = gen.build(settings())
    t.eq(full.clamped, false)
    t.near(full.pa_end_effective, 0.08, 1e-9)
end)

t.test("chevron legs both ascend, forming a sideways V that cannot cross neighbors", function()
    local S = settings()
    local L = gen.layout(S)
    local r = gen.build(S)
    -- first chevron wall of layer 3: travel to (x0, y0), extrude up-right to
    -- the vertex (x0+dx, y0+dy), extrude up-LEFT back to (x0, y0+2*dy)
    local x0, y0 = L.pat_min_x, L.pat_min_y
    local vertex = string.format("G1 X%.3f Y%.3f E", x0 + L.dx, y0 + L.dy)
    local top = string.format("G1 X%.3f Y%.3f E", x0, y0 + 2 * L.dy)
    t.eq(r.layers[3].gcode:find(vertex, 1, true) ~= nil, true, "vertex point")
    t.eq(r.layers[3].gcode:find(top, 1, true) ~= nil, true,
         "second leg must end above the start, not back at the baseline")
end)

t.test("chevron legs span the frame outer edge to outer edge; layer 1 shrinks inside", function()
    local S = settings()
    local L = gen.layout(S)
    local r = gen.build(S)
    local band = L.wall_band
    -- layers 2+: legs run from the frame's outer bottom edge to its outer top
    -- edge, crossing the whole wall band at both ends (Orca: pattern bottom
    -- equals the trick line's bottom, 2*dy equals the frame height)
    t.near(L.pat_min_y, L.frame_min_y, 1e-9, "legs start at the frame outer edge")
    t.near(L.frame_h, 2 * L.dy, 1e-9, "frame height equals the chevron height")
    local top = string.format("Y%.3f E", L.pat_min_y + 2 * L.dy)
    t.eq(r.layers[3].gcode:find(top, 1, true) ~= nil, true, "top leg end present")
    -- layer 1: chevrons shrunk to sit inside the frame walls with clearance
    local y1 = string.format("Y%.3f", L.first_y0)
    t.eq(r.layers[1].gcode:find(y1, 1, true) ~= nil, true, "layer-1 chevron start")
    t.eq(L.first_y0 >= L.frame_min_y + band + 0.4, true, "clear of the bottom wall")
    t.eq(L.first_y0 + 2 * L.first_dy <= L.frame_min_y + L.frame_h - band - 0.4, true,
         "clear of the top wall")
end)

t.test("layers 2+ open with a prime line up the frame's left band", function()
    local S = settings()
    local L = gen.layout(S)
    local r = gen.build(S)
    local x = L.frame_min_x + L.wall_band / 2
    local line = string.format("G1 X%.3f Y%.3f E", x, L.frame_min_y + L.frame_h)
    for i = 2, 4 do
        t.eq(r.layers[i].gcode:find(line, 1, true) ~= nil, true, "prime line, layer " .. i)
        -- it precedes the first chevron's PA command so flow is primed first
        t.eq(r.layers[i].gcode:find(line, 1, true) < r.layers[i].gcode:find("M900 K", 1, true),
             true, "prime before the first PA command, layer " .. i)
    end
    t.eq(r.layers[1].gcode:find(line, 1, true), nil, "no prime line on layer 1")
end)

-- Every extruding move except a chevron's second leg follows its own retracted
-- travel, so the retract count pins the label segments to one travel each.
t.test("glyphs draw at 20 mm/s and every label segment is a retracted travel", function()
    local S = settings()
    local L = gen.layout(S)
    local r = gen.build(S)
    t.eq(r.layers[2].gcode:find("F1200", 1, true) ~= nil, true, "glyph speed 20 mm/s")
    local retracts, xy_e = 0, 0
    for line in r.layers[2].gcode:gmatch("[^\n]+") do
        if line:match("^G1 E%-") then retracts = retracts + 1 end
        if line:match("^G1 X.* Y.* E") then xy_e = xy_e + 1 end
    end
    t.eq(retracts, xy_e - L.num_patterns * gen.WALLS,
         "one retract per extruding move, minus the chevrons' second legs")
end)

t.test("blobs enter retracted: the first E move is the unretract of the first travel", function()
    local r = gen.build(settings())
    for i, layer in ipairs(r.layers) do
        local first = layer.gcode:match("\nG1 E(%-?[%d%.]+)")
        t.eq(tonumber(first) > 0, true, "layer " .. i .. " must not retract on top of the slicer")
    end
end)

t.test("blobs end parked over the handle, still retracted", function()
    local S = settings()
    local r = gen.build(S)
    local park = string.format("; park over the handle\nG1 E-0.800 F2100\nG1 Z%.3f F9000\nG1 X%.3f Y%.3f F9000\nG1 Z%.3f F9000\n",
                               0.6 + 0.5, S.bed_w / 2, S.bed_d / 2, 0.6)
    t.eq(r.layers[3].gcode:sub(-#park), park, "layer 3 ends with the park sequence")
    -- the last layer resets PA before parking
    t.eq(r.layers[4].gcode:find("M900 K0\n; park over the handle", 1, true) ~= nil, true)
end)

t.test("retract_layer_change off: blobs enter primed and leave primed", function()
    local r = gen.build(settings({retract_layer_change = false}))
    local g = r.layers[3].gcode
    local first = g:match("\nG1 E(%-?[%d%.]+)")
    t.eq(tonumber(first) < 0, true, "first E move retracts because the slicer did not")
    t.eq(g:sub(-#"G1 E0.800 F2100\n"), "G1 E0.800 F2100\n", "ends with an unretract")
end)

t.test("retraction values come from the settings; deretract 0 means the retract speed", function()
    local r = gen.build(settings({retract = 0.7, retract_speed = 45, deretract_speed = 25, zhop = 0.2}))
    local g = r.layers[3].gcode
    t.eq(g:find("G1 E-0.700 F2700", 1, true) ~= nil, true, "retract length and speed")
    t.eq(g:find("G1 E0.700 F1500", 1, true) ~= nil, true, "deretract speed")
    t.eq(g:find("G1 Z0.800 F9000", 1, true) ~= nil, true, "hop of 0.2 above layer 3 at z 0.6")
    t.eq(g:find("Z1.100", 1, true), nil, "the default 0.5 hop is gone")
    local d = gen.build(settings({retract = 0.7, retract_speed = 45, deretract_speed = 0}))
    t.eq(d.layers[3].gcode:find("G1 E0.700 F2700", 1, true) ~= nil, true, "0 falls back to the retract speed")
end)

t.test("travel speed comes from the profile when provided", function()
    local r = gen.build(settings({travel_speed = 350}))
    t.eq(r.layers[3].gcode:find("F21000", 1, true) ~= nil, true, "profile travel speed used")
    local d = gen.build(settings())
    t.eq(d.layers[3].gcode:find("F9000", 1, true) ~= nil, true, "default 150 mm/s without one")
end)

t.test("flow label sits two slots past the last chevron column", function()
    local S = settings()
    local L = gen.layout(S)
    local r = gen.build(S)
    -- flow value at defaults is 150 * bead_area = 12.21; its first glyph '1'
    -- draws segment b starting at glyph (2,2) -> world (ox-2, oy+2)
    local ox = L.pat_min_x + (L.num_patterns + 2) * L.pitch + 4
    local oy = L.tab_min_y + 1
    local seg = string.format("G1 X%.3f Y%.3f E", ox - 4, oy + 2)
    t.eq(r.layers[2].gcode:find(seg, 1, true) ~= nil, true,
         "flow label glyph at slot n+2")
end)

t.test("layer 4 blob matches the committed golden file", function()
    local S = settings({pa_end = 0.01, pa_step = 0.005, speed = 100})
    local r = gen.build(S)   -- 3 chevrons; layer 4 = chevrons + PA reset only
    local f = io.open("tests/golden/pa_layer4.gcode", "r")
    t.eq(f ~= nil, true, "golden file missing; write this case's output to "
                         .. "tests/golden/pa_layer4.gcode")
    local golden = f:read("a"); f:close()
    t.eq(r.layers[4].gcode, golden)
end)

t.run()
