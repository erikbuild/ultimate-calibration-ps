-- ABOUTME: Tests for the G-code drawing library: flow math, moves, boxes, digits.
-- ABOUTME: Pure-Lua; parses emitted G-code strings to verify coordinates and E values.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local draw = require("draw")

-- Bead model: rectangle with semicircular ends, A = h*w - h^2 + pi*h^2/4.
t.test("bead_area matches hand computation", function()
    t.near(draw.bead_area(0.45, 0.3), 0.3 * 0.45 - 0.09 + math.pi * 0.09 / 4, 1e-9)
end)

t.test("e_per_mm divides by filament cross-section", function()
    local a = draw.bead_area(0.45, 0.3)
    t.near(draw.e_per_mm(0.45, 0.3, 1.75, 1.0), a / (math.pi * (1.75 / 2) ^ 2), 1e-9)
    t.near(draw.e_per_mm(0.45, 0.3, 1.75, 0.95),
           0.95 * a / (math.pi * (1.75 / 2) ^ 2), 1e-9)
end)

t.test("line_to emits E = distance * epm and F in mm/min", function()
    local w = draw.new({})
    draw.line_to(w, 10, 0, 0.05, 100)
    t.eq(w.out[1], "G1 X10.000 Y0.000 E0.50000 F6000")
    t.eq(w.x, 10); t.eq(w.y, 0)
end)

t.test("travel_to retracts, hops, moves, drops, unretracts", function()
    local w = draw.new({retract = 0.8, retract_speed = 35, zhop = 0.5, travel_speed = 150})
    draw.travel_to(w, 30, 40, 0.2)
    t.eq(#w.out, 5)
    t.eq(w.out[1], "G1 E-0.800 F2100")
    t.eq(w.out[2], "G1 Z0.700 F9000")
    t.eq(w.out[3], "G1 X30.000 Y40.000 F9000")
    t.eq(w.out[4], "G1 Z0.200 F9000")
    t.eq(w.out[5], "G1 E0.800 F2100")
end)

t.test("a writer created retracted skips the retract on its first travel", function()
    local w = draw.new({retract = 0.8, retract_speed = 35, zhop = 0.5, travel_speed = 150,
                        retracted = true})
    draw.travel_to(w, 30, 40, 0.2)
    t.eq(#w.out, 4, "hop, move, drop, unretract - no leading retract")
    t.eq(w.out[1], "G1 Z0.700 F9000")
    t.eq(w.out[4], "G1 E0.800 F2100")
    t.eq(w.retracted, false)
end)

t.test("park_at ends retracted and the next travel does not retract again", function()
    local w = draw.new({retract = 0.8, retract_speed = 35, zhop = 0.5, travel_speed = 150})
    draw.park_at(w, 30, 40, 0.2)
    t.eq(#w.out, 4, "retract, hop, move, drop - no unretract")
    t.eq(w.out[1], "G1 E-0.800 F2100")
    t.eq(w.out[4], "G1 Z0.200 F9000")
    t.eq(w.retracted, true)
    draw.travel_to(w, 50, 60, 0.2)
    t.eq(#w.out, 8, "second travel adds hop, move, drop, unretract only")
    t.eq(w.out[5], "G1 Z0.700 F9000")
    t.eq(w.out[8], "G1 E0.800 F2100")
end)

t.test("retract and unretract are no-ops when already in that state", function()
    local w = draw.new({})
    draw.unretract(w)
    t.eq(#w.out, 0, "primed writer ignores unretract")
    draw.retract(w); draw.retract(w)
    t.eq(#w.out, 1, "second retract is a no-op")
    draw.unretract(w); draw.unretract(w)
    t.eq(#w.out, 2, "second unretract is a no-op")
end)

t.test("deretract_speed sets the unretract feed and defaults to the retract speed", function()
    local w = draw.new({retract = 0.7, retract_speed = 45, deretract_speed = 25, travel_speed = 150})
    draw.travel_to(w, 1, 1, 0.2)
    t.eq(w.out[1], "G1 E-0.700 F2700")
    t.eq(w.out[5], "G1 E0.700 F1500")
    local d = draw.new({retract = 0.7, retract_speed = 45, travel_speed = 150})
    draw.travel_to(d, 1, 1, 0.2)
    t.eq(d.out[5], "G1 E0.700 F2700")
end)

t.test("a zero z-hop emits no Z moves", function()
    local w = draw.new({zhop = 0, travel_speed = 150})
    draw.travel_to(w, 30, 40, 0.2)
    t.eq(#w.out, 3, "retract, move, unretract")
    t.eq(w.out[2], "G1 X30.000 Y40.000 F9000")
end)

t.test("gcode joins with newlines and terminates", function()
    local w = draw.new({})
    draw.emit(w, "; hello")
    draw.emit(w, "G90")
    t.eq(draw.gcode(w), "; hello\nG90\n")
end)

-- Shared helper: parse every emitted line's X/Y (when present).
local function points_of(w)
    local pts = {}
    for _, line in ipairs(w.out) do
        local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
        if x then table.insert(pts, {tonumber(x), tonumber(y)}) end
    end
    return pts
end

local BOX_OPTS = {perimeters = 2, line_width = 0.5, layer_height = 0.2,
                  epm = 0.05, speed = 100, layer_z = 0.2}

t.test("draw_box emits 4 extruding sides per perimeter", function()
    local w = draw.new({})
    draw.draw_box(w, 10, 10, 20, 20, BOX_OPTS)
    local e_moves = 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 X.* E") then e_moves = e_moves + 1 end
    end
    t.eq(e_moves, 8, "2 perimeters x 4 sides")
end)

t.test("draw_box outermost perimeter starts at the box edge", function()
    local w = draw.new({})
    draw.draw_box(w, 10, 10, 20, 20, BOX_OPTS)
    local min_x = math.huge
    for _, p in ipairs(points_of(w)) do min_x = math.min(min_x, p[1]) end
    t.near(min_x, 10, 1e-9, "outermost perimeter starts at the box edge")
end)

t.test("draw_box clamps perimeter count on tiny boxes", function()
    local w = draw.new({})
    local opts = {perimeters = 50, line_width = 0.5, layer_height = 0.2,
                  epm = 0.05, speed = 100, layer_z = 0.2}
    draw.draw_box(w, 0, 0, 2, 2, opts)   -- only ~2 perimeters fit
    local e_moves = 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 X.* E") then e_moves = e_moves + 1 end
    end
    t.eq(e_moves <= 4 * 3, true, "perimeter count was clamped")
end)

t.test("fill_zigzag stays inside its rectangle", function()
    local w = draw.new({})
    local opts = {line_width = 0.5, layer_height = 0.2, epm = 0.05,
                  speed = 100, layer_z = 0.2}
    draw.fill_zigzag(w, 5, 5, 10, 10, opts)
    local pts = points_of(w)
    t.eq(#pts > 10, true, "fill produced moves")
    for _, p in ipairs(pts) do
        t.eq(p[1] >= 5 - 0.001 and p[1] <= 15.001, true, "x in range: " .. p[1])
        t.eq(p[2] >= 5 - 0.001 and p[2] <= 15.001, true, "y in range: " .. p[2])
    end
end)

t.test("fill_zigzag of an empty rectangle emits nothing", function()
    local w = draw.new({})
    draw.fill_zigzag(w, 5, 5, 0, 10,
                     {line_width = 0.5, layer_height = 0.2, epm = 0.05,
                      speed = 100, layer_z = 0.2})
    t.eq(#w.out, 0)
end)

t.test("fmt_value keeps PA values within 5 glyphs", function()
    t.eq(draw.fmt_value(0.005), "0.005")
    t.eq(draw.fmt_value(0.08), "0.08")
    t.eq(draw.fmt_value(0), "0")
    t.eq(draw.fmt_value(0.0475), "0.048")   -- %.4g gives 6 chars; falls back
    t.eq(#draw.fmt_value(0.1234567) <= 5, true)
end)

local NUM_OPTS = {epm = 0.03, speed = 60, layer_z = 0.4}

t.test("draw_number '1' draws its two segments rotated CCW", function()
    local w = draw.new({})
    draw.draw_number(w, 10, 0, "1", NUM_OPTS)
    -- '1' = segments b (2,2)-(2,4) and c (2,0)-(2,2); world = (ox - v, oy + u)
    local xy_e = 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 X.* Y.* E") then xy_e = xy_e + 1 end
    end
    t.eq(xy_e, 2)
    -- segment b: travel to (10-2, 0+2)=(8,2), extrude to (10-4, 0+2)=(6,2)
    local found = false
    for _, line in ipairs(w.out) do
        if line:match("^G1 X6%.000 Y2%.000 E") then found = true end
    end
    t.eq(found, true, "rotated segment b endpoint present")
end)

t.test("draw_number advances 3 mm per glyph in +Y", function()
    local w1 = draw.new({})
    draw.draw_number(w1, 10, 0, "11", NUM_OPTS)
    -- second '1' segment b starts at (8, 3+2)=(8,5)
    local found = false
    for _, line in ipairs(w1.out) do
        if line:match("Y5%.000") then found = true end
    end
    t.eq(found, true, "second glyph shifted by the 3 mm pitch")
end)

t.test("draw_number retracts before every segment", function()
    local function retract_count(str)
        local w = draw.new({})
        draw.draw_number(w, 10, 0, str, NUM_OPTS)
        local n = 0
        for _, line in ipairs(w.out) do
            if line:match("^G1 E%-") then n = n + 1 end
        end
        return n
    end
    t.eq(retract_count("8"), 7, "one retracted travel per segment of an 8")
    t.eq(retract_count("0.5"), 6 + 1 + 5, "every segment of every glyph, and the dot")
end)

t.test("draw_number counts segments for 8 and .", function()
    local function xy_e_count(str)
        local w = draw.new({})
        draw.draw_number(w, 10, 0, str, NUM_OPTS)
        local n = 0
        for _, line in ipairs(w.out) do
            if line:match("^G1 X.* Y.* E") then n = n + 1 end
        end
        return n
    end
    t.eq(xy_e_count("8"), 7)
    t.eq(xy_e_count("."), 1)
    t.eq(xy_e_count("0.5"), 6 + 1 + 5)
end)

local function fill_writer(opts)
    local w = draw.new({travel_speed = 150})
    draw.fill_zigzag(w, 10, 10, 20, 20, opts)
    return w
end

-- Shared helper: reconstruct XY segments of extruding moves from emitted G-code.
local function extrusion_segments(w)
    local segs, px, py = {}, nil, nil
    for _, line in ipairs(w.out) do
        local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
        if x then
            x, y = tonumber(x), tonumber(y)
            if line:find("E") and px then
                table.insert(segs, {px, py, x, y})
            end
            px, py = x, y
        end
    end
    return segs
end

t.test("fill_zigzag at 135 degrees emits x+y=const diagonals inside the box", function()
    local w = fill_writer({line_width = 0.45, layer_height = 0.2,
                           epm = 0.03, speed = 100, layer_z = 0.2, angle = 135})
    local segs = extrusion_segments(w)
    t.eq(#segs > 10, true, "expected many segments")
    local diagonals = 0
    for _, s in ipairs(segs) do
        local dx, dy = s[3] - s[1], s[4] - s[2]
        if math.abs(dx) > 0.5 and math.abs(dy) > 0.5 then
            diagonals = diagonals + 1
            t.near(dx, -dy, 1e-6, "135-degree diagonal must have dx = -dy")
        end
        for _, v in ipairs({s[1], s[3]}) do
            t.eq(v >= 10 - 1e-6 and v <= 30 + 1e-6, true, "x inside box")
        end
    end
    t.eq(diagonals > 5, true, "expected diagonal strokes")
end)

t.test("fill_zigzag spacing override widens the line grid", function()
    local dense = fill_writer({line_width = 0.45, layer_height = 0.2,
                               epm = 0.03, speed = 100, layer_z = 0.2})
    local sparse = fill_writer({line_width = 0.45, layer_height = 0.2,
                                epm = 0.03, speed = 100, layer_z = 0.2,
                                spacing = 1.2})
    t.eq(#extrusion_segments(sparse) < #extrusion_segments(dense) / 2, true,
         "wider spacing must draw far fewer lines")
end)

t.test("fill_zigzag without angle or spacing keeps the 45-degree default", function()
    local w = fill_writer({line_width = 0.45, layer_height = 0.2,
                           epm = 0.03, speed = 100, layer_z = 0.2})
    for _, s in ipairs(extrusion_segments(w)) do
        local dx, dy = s[3] - s[1], s[4] - s[2]
        if math.abs(dx) > 0.5 and math.abs(dy) > 0.5 then
            t.near(dx, dy, 1e-6, "45-degree diagonal must have dx = dy")
        end
    end
end)

t.test("archimedean polylines stay inside the rectangle", function()
    local polys = draw.archimedean_polylines(0, 0, 27, 27, 0.43, 0.8)
    t.eq(#polys > 1, true, "expected a spiral plus corner chords")
    for _, pl in ipairs(polys) do
        t.eq(#pl >= 2, true, "every polyline has at least two points")
        for _, p in ipairs(pl) do
            t.eq(p[1] >= -1e-6 and p[1] <= 27 + 1e-6, true, "x inside")
            t.eq(p[2] >= -1e-6 and p[2] <= 27 + 1e-6, true, "y inside")
        end
    end
end)

local function polyline_length(pl)
    local d = 0
    for i = 2, #pl do
        d = d + math.sqrt((pl[i][1] - pl[i-1][1])^2 + (pl[i][2] - pl[i-1][2])^2)
    end
    return d
end

t.test("the center spiral is last, longest, and runs inside-out", function()
    local polys = draw.archimedean_polylines(0, 0, 27, 27, 0.43, 0.8)
    local spiral = polys[#polys]
    for i = 1, #polys - 1 do
        t.eq(polyline_length(polys[i]) < polyline_length(spiral), true,
             "spiral must be the longest polyline")
    end
    local cx, cy = 13.5, 13.5
    local d_first = (spiral[1][1] - cx)^2 + (spiral[1][2] - cy)^2
    local d_last = (spiral[#spiral][1] - cx)^2 + (spiral[#spiral][2] - cy)^2
    t.eq(d_first < d_last, true, "spiral must start near the center (inside-out)")
end)

t.test("chained chords cluster by corner: few long jumps", function()
    local polys = draw.archimedean_polylines(0, 0, 27, 27, 0.43, 0.8)
    local jumps = 0
    for i = 2, #polys - 1 do   -- gaps between consecutive chords
        local a, b = polys[i - 1], polys[i]
        local d = math.sqrt((b[1][1] - a[#a][1])^2 + (b[1][2] - a[#a][2])^2)
        if d > 5 then jumps = jumps + 1 end
    end
    t.eq(jumps <= 4, true, "at most one long jump per corner region")
end)

t.test("total archimedean length approximates area over pitch", function()
    local polys = draw.archimedean_polylines(0, 0, 27, 27, 0.43, 0.8)
    local total = 0
    for _, pl in ipairs(polys) do total = total + polyline_length(pl) end
    t.near(total, 27 * 27 / 0.43, 27 * 27 / 0.43 * 0.15, "coverage sanity")
end)

t.test("a rectangle smaller than the pitch yields no crash and little output", function()
    local polys = draw.archimedean_polylines(0, 0, 0.3, 0.3, 0.43, 0.8)
    for _, pl in ipairs(polys) do
        for _, p in ipairs(pl) do
            t.eq(p[1] >= -1e-6 and p[1] <= 0.3 + 1e-6, true, "x inside tiny box")
        end
    end
end)

t.test("fill_archimedean_chords hops short gaps and travels long ones", function()
    local w = draw.new({travel_speed = 150})
    draw.fill_archimedean_chords(w, 0, 0, 27, 27,
        {line_width = 0.48, layer_height = 0.2, epm = 0.03, speed = 60,
         layer_z = 2.0})
    local retracts, hops = 0, 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 E%-") then retracts = retracts + 1 end
        if line:match("^G1 X[%d%.%-]+ Y[%d%.%-]+ F%d+$") then hops = hops + 1 end
    end
    t.eq(retracts >= 1 and retracts <= 8, true,
         "one travel per corner-ish, not one per chord")
    t.eq(hops > 10, true, "sub-limit gaps use plain hops")
end)

t.test("draw_number horizontal advances +X with upright glyphs", function()
    local w = draw.new({})
    draw.draw_number(w, 10, 0, "11", {epm = 0.03, speed = 60, layer_z = 0.4,
                                      horizontal = true})
    -- '1' = segs b (2,2)-(2,4) and c (2,0)-(2,2); world = (ox + adv + u, oy + v)
    local hits = {}
    for _, line in ipairs(w.out) do
        local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+) E")
        if x then table.insert(hits, x .. "," .. y) end
    end
    local function seen(s)
        for _, h in ipairs(hits) do if h == s then return true end end
        return false
    end
    t.eq(seen("12.000,4.000"), true, "first glyph seg b endpoint")
    t.eq(seen("12.000,2.000"), true, "first glyph seg c endpoint")
    t.eq(seen("15.000,4.000"), true, "second glyph advanced +3 in X")
end)

local CIRCLE_OPTS = {perimeters = 2, line_width = 0.45, layer_height = 0.2,
                     epm = 0.03, speed = 60, layer_z = 1.0, seam_deg = 180}

t.test("draw_circle points sit on two concentric radii, seam at the given angle", function()
    local w = draw.new({})
    draw.draw_circle(w, 50, 50, 6, CIRCLE_OPTS)
    local spacing = 0.45 - 0.2 * (1 - math.pi / 4)
    local radii = {}
    for _, line in ipairs(w.out) do
        local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
        if x then
            local d = math.sqrt((tonumber(x) - 50)^2 + (tonumber(y) - 50)^2)
            radii[string.format("%.2f", d)] = true
        end
    end
    t.eq(radii[string.format("%.2f", 6)] ~= nil, true, "outer radius present")
    t.eq(radii[string.format("%.2f", 6 - spacing)] ~= nil, true, "inner radius present")
    -- seam at 180 degrees: first XY of the entry travel is (50 - r_inner, 50)
    local fx, fy
    for _, line in ipairs(w.out) do
        fx, fy = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
        if fx then break end
    end
    t.near(tonumber(fx), 50 - (6 - spacing), 1e-3, "starts at the inner loop's seam")
    t.near(tonumber(fy), 50, 1e-3)
end)

t.test("draw_circle: one retract for the stack, loops closed, short segments", function()
    local w = draw.new({})
    draw.draw_circle(w, 50, 50, 6, CIRCLE_OPTS)
    local retracts, e_total = 0, 0
    local px, py, maxseg = nil, nil, 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 E%-") then retracts = retracts + 1 end
        local e = line:match("E([%d%.]+) F")
        local x, y = line:match("^G1 X([%d%.%-]+) Y([%d%.%-]+)")
        if x then
            x, y = tonumber(x), tonumber(y)
            if e and px then
                local d = math.sqrt((x - px)^2 + (y - py)^2)
                if d > maxseg then maxseg = d end
                e_total = e_total + tonumber(e)
            end
            px, py = x, y
        end
    end
    t.eq(retracts, 1, "concentric loops hop, only the entry retracts")
    t.eq(maxseg <= 0.5 + 1e-6, true, "segments at most seg_len")
    local spacing = 0.45 - 0.2 * (1 - math.pi / 4)
    local expect = 2 * math.pi * (6 + 6 - spacing) * 0.03
    t.near(e_total, expect, expect * 0.01, "E ~= sum of circumferences x epm")
end)

t.test("draw_circle primes before extruding when the inner loops collapse", function()
    -- r smaller than the perimeter stack: the inner loops fall through the
    -- center guard, so the surviving loop is the one that must travel in
    local w = draw.new({retracted = true})
    draw.draw_circle(w, 50, 50, 0.5, {perimeters = 3, line_width = 0.45,
                                      layer_height = 0.2, epm = 0.03,
                                      speed = 60, layer_z = 1.0})
    local retracted, extrusions, dry = true, 0, 0
    for _, line in ipairs(w.out) do
        if line:match("^G1 E%-") then
            retracted = true
        elseif line:match("^G1 E[%d%.]") then
            retracted = false
        elseif line:match("^G1 X[%d%.%-]+ Y[%d%.%-]+ E") then
            extrusions = extrusions + 1
            if retracted then dry = dry + 1 end
        end
    end
    t.eq(extrusions > 0, true, "the loop that clears the guard still draws")
    t.eq(dry, 0, "no extruding move runs while retracted")
end)

t.run()
