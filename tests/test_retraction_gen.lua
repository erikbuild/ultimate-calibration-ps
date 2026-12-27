-- ABOUTME: Tests for the retraction tower generator: band schedule, geometry,
-- ABOUTME: retraction-length swapping, and blob assembly invariants.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local gen = require("retraction_gen")
local draw = require("draw")

local function settings(overrides)
    local S = {
        ret_start = 0, ret_end = 2, ret_step = 0.1,
        bed_w = 250, bed_d = 220,
        nozzle = 0.4, perimeter_speed = 45, travel_speed = 150,
        vol_cap = 0, filament_d = 1.75,
        retract = 0.7, retract_speed = 35, deretract_speed = 0,
        zhop = 0.2, retract_layer_change = true,
    }
    for k, v in pairs(overrides or {}) do S[k] = v end
    return S
end

t.test("bands counts inclusive steps", function()
    t.eq(gen.bands(0, 2, 0.1), 21)
    t.eq(gen.bands(0.5, 1.5, 0.25), 5)
    t.eq(gen.bands(1, 1, 0.1), 1)
end)

t.test("band_length steps once per mm above the base, clamped", function()
    -- base_top 0.4: first tower layer 0.6 is band 0; 1.4 is band 1 (the
    -- float trap: 1.4 - 0.4 < 1.0 in doubles without the epsilon)
    t.near(gen.band_length(0.6, 0.4, 0, 0.1, 21), 0.0, 1e-9)
    t.near(gen.band_length(1.2, 0.4, 0, 0.1, 21), 0.0, 1e-9)
    t.near(gen.band_length(1.4, 0.4, 0, 0.1, 21), 0.1, 1e-9)
    t.near(gen.band_length(21.2, 0.4, 0, 0.1, 21), 2.0, 1e-9)
    t.near(gen.band_length(30.0, 0.4, 0, 0.1, 21), 2.0, 1e-9, "clamped at the top band")
    t.near(gen.band_length(10.6, 0.4, 0, 0.1, 21), 1.0, 1e-9)
end)

t.test("resolve_speed uses the profile speed, vol-capped, no floor", function()
    t.eq(gen.resolve_speed(45, 0, 0.45, 0.2), 45)
    local expect = math.floor(8 / draw.bead_area(0.45, 0.2))
    t.eq(gen.resolve_speed(200, 8, 0.45, 0.2), expect)
    t.eq(gen.resolve_speed(nil, 0, 0.45, 0.2), 45, "fallback 45")
end)

t.test("layout: Orca tower geometry at the +25 Y offset", function()
    local L = gen.layout(settings())
    t.eq(L.valid, true)
    t.eq(L.bands, 21)
    t.near(L.h, 0.2, 1e-9)
    t.near(L.base_top, 0.4, 1e-9)
    t.eq(L.layers, 106, "2 base + 21 bands x 5 layers - 1")
    t.near(L.tower_top, 21.2, 1e-9)
    t.near(L.posts[2].x - L.posts[1].x, 31.5, 1e-9, "centers 31.5 mm apart")
    t.near(L.posts[1].y, 110 + 25, 1e-9)
    t.near(L.posts[1].x, 125 - 15.75, 1e-9)
    t.near(L.base.x0, 125 - 20, 1e-9)
    t.near(L.base.y0, 135 - 7.5, 1e-9)
    t.near(L.r, 3 - L.width.wall / 2, 1e-9, "outer wall centerline inside the diameter")
    t.eq(L.posts[1].seam_deg, 0, "seam A faces into the gap")
    t.eq(L.posts[2].seam_deg, 180, "seam B faces into the gap")
    t.near(L.extents.max_x - L.extents.min_x, 40, 1e-9,
           "posts overhang the 40 mm base by 2 mm each side")
    t.eq(L.fits, true)
end)

t.test("layout: layer count covers the band schedule at any layer height", function()
    -- h = 0.3 divides 1 mm unevenly: the top band must still be printed, so
    -- the count follows the band schedule's top z, not layers-per-mm
    local L = gen.layout(settings({nozzle = 0.6}))
    t.near(L.h, 0.3, 1e-9)
    t.eq(L.layers, 71)
    t.near(L.tower_top, 21.3, 1e-9)
    t.near(gen.band_length(21.3, 0.6, 0, 0.1, 21), 2.0, 1e-9,
           "top layer prints the last band")
end)

t.test("layout: invalid ranges and small beds are flagged", function()
    t.eq(gen.layout(settings({ret_step = 0})).valid, false)
    t.eq(gen.layout(settings({ret_end = -1})).valid, false)
    t.eq(gen.layout(settings({ret_end = 10, ret_step = 0.1})).valid, false,
         "101 bands exceeds MAX_BANDS")
    local L = gen.layout(settings({bed_w = 60, bed_d = 60}))
    t.eq(L.fits, false, "tower offset pushes past the 60 mm bed's margin")
end)

local function blob(i, overrides)
    local r = gen.build(settings(overrides))
    return r.layers[i].gcode, r
end

t.test("build: one blob per layer, base then posts, park tail", function()
    local r = gen.build(settings())
    t.eq(#r.layers, 106)
    t.near(r.handle.height, 21.2, 1e-9)
    for i, layer in ipairs(r.layers) do
        t.near(layer.z, i * 0.2, 1e-9)
        t.near(layer.insert_z, (i - 0.5) * 0.2, 1e-9)
        t.eq(layer.gcode:find(string.format("; RETRACTION layer %d\nG90\nM83", i),
                              1, true), 1, "prelude of layer " .. i)
        t.eq(layer.gcode:find("; park over the handle", 1, true) ~= nil, true)
    end
end)

t.test("build: the handle is a cylinder whose girth scales with the tower", function()
    local r = gen.build(settings())
    t.near(r.handle.diameter, 21.2 / 2.5, 1e-9, "2.5:1 aspect, not the 5 mm floor")
    t.near(r.handle.height, 21.2, 1e-9)
    local short = gen.build(settings({ret_end = 0.4}))
    t.near(short.handle.diameter, gen.HANDLE_XY, 1e-9, "short towers keep the floor")
end)

t.test("build: entry and park use the profile length, one travel per layer at the band's", function()
    -- band at z = 10.6 has length 1.0; profile retract 0.7 distinguishes them
    local g = blob(53)
    local first_e = g:match("G1 E(%-?[%d%.]+)")
    t.eq(first_e, "0.700", "entry unretract feeds what the slicer pulled")
    local band_retracts = select(2, g:gsub("G1 E%-1%.000 F", ""))
    t.eq(band_retracts, 1, "exactly one band-length retract")
    -- the park (blob tail) retracts the profile length again
    -- parenthesized: find's second return would become sub's end index
    local tail = g:sub((g:find("; park over the handle", 1, true)))
    t.eq(tail:match("G1 E%-([%d%.]+)"), "0.700", "park retracts the profile length")
    t.eq(tail:match("G1 E[%d]") == nil, true, "handed back retracted")
end)

t.test("build: band lengths step 0.1 per mm of height", function()
    local r = gen.build(settings())
    -- first tower layer (band 0, length 0): zero-length retract on the travel
    t.eq(r.layers[3].gcode:find("G1 E-0.000 F", 1, true) ~= nil, true)
    -- z = 5.0 -> band 4 -> 0.4
    t.eq(r.layers[25].gcode:find("G1 E-0.400 F", 1, true) ~= nil, true)
    -- top layer z = 21.2 -> band 20 -> 2.0
    t.eq(r.layers[106].gcode:find("G1 E-2.000 F", 1, true) ~= nil, true)
end)

t.test("build: the profile's extrusion multiplier scales every bead", function()
    local function extruded_e(g)
        local sum = 0
        for line in g:gmatch("[^\n]+") do
            local e = line:match("^G1 X.*E([%d%.%-]+)")
            if e then sum = sum + tonumber(e) end
        end
        return sum
    end
    local plain = extruded_e(blob(53, {flow_mult = 1.0}))
    local rich = extruded_e(blob(53, {flow_mult = 1.05}))
    t.eq(plain > 0, true, "the tower layer extrudes")
    t.near(rich / plain, 1.05, 1e-3, "beads scale with the multiplier")
end)

t.test("build: base layers are solid fills, tower layers are four loops", function()
    local base = blob(1)
    t.eq(select(2, base:gsub("\n", "")) > 100, true, "base fill is dense")
    local tower = blob(50)
    -- two posts x two perimeters: exactly two full travels (entry + band)
    local travels = select(2, tower:gsub("G1 E%-[%d%.]+ F", ""))
    t.eq(travels, 2, "entry retract-noop is silent; band travel + park retract")
end)

t.test("build: blobs contain only portable G-code", function()
    local r = gen.build(settings())
    for _, layer in ipairs(r.layers) do
        for line in layer.gcode:gmatch("[^\n]+") do
            local ok = line:match("^;") or line:match("^G1 ")
                       or line == "G90" or line == "M83"
            t.eq(ok ~= nil and ok ~= false, true, "unexpected line: " .. line)
            if line:match("^G1 X") and line:find("E") then
                t.eq(line:find("F") ~= nil, true, "missing F: " .. line)
            end
        end
    end
end)

t.test("build: invalid settings yield valid=false and nothing else", function()
    local r = gen.build(settings({ret_step = 0}))
    t.eq(r.valid, false)
    t.eq(r.layers == nil, true)
end)

t.test("layer 53 blob matches the committed golden file", function()
    local r = gen.build(settings())   -- z = 10.6, band 10, length 1.0
    local f = io.open("tests/golden/retraction_l53.gcode", "r")
    t.eq(f ~= nil, true, "golden file missing; write this case's output to "
                         .. "tests/golden/retraction_l53.gcode")
    local golden = f:read("a"); f:close()
    t.eq(r.layers[53].gcode, golden)
end)

t.test("build: every blob's last move parks over the handle at bed center", function()
    local S = settings()
    local r = gen.build(S)
    for i, layer in ipairs(r.layers) do
        local last_xy
        for line in layer.gcode:gmatch("[^\n]+") do
            local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
            if x then last_xy = {x, y} end
        end
        t.eq(last_xy[1], "125.000", "layer " .. i .. " parks at bed center X")
        t.eq(last_xy[2], "110.000", "layer " .. i .. " parks at bed center Y")
    end
end)

t.test("build: an unretracting profile is handed over and back primed", function()
    -- retract_layer_change off: the slicer leaves the nozzle primed, so the
    -- blob must pull the profile length itself and give it back at the end
    local g = blob(53, {retract_layer_change = false})
    local first_e = g:match("G1 E(%-?[%d%.]+)")
    t.eq(first_e, "-0.700", "blob retracts first, entering primed")
    local band_retracts = select(2, g:gsub("G1 E%-1%.000 F", ""))
    t.eq(band_retracts, 1, "still exactly one band-length retract")
    local last_e
    for line in g:gmatch("[^\n]+") do
        local e = line:match("^G1 E(%-?[%d%.]+)")
        if e then last_e = e end
    end
    t.eq(last_e, "0.700", "handed back primed by the profile length")
end)

t.run()
