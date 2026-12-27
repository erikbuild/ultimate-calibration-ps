-- ABOUTME: Runs each plugin's execute() against a stand-in for the slicer's API and
-- ABOUTME: checks what it does to the project: the bed it draws on and the tool it uses.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local fake = require("fake_slicer")

-- The three plugins that draw their own G-code around a handle object.
-- first_layer is the first layer's height each wants on the stand-in INDX's tool 3:
-- PA Pattern keeps the print's layer height, the other two take half the nozzle (0.6).
local DRAWN = {
    {file = "pa_pattern", name = "PA Pattern", code = "PA", first_layer = 0.2},
    {file = "flow_ratio", name = "Flow Ratio", code = "FLOW", first_layer = 0.3},
    {file = "retraction", name = "Retraction", code = "RET", first_layer = 0.3},
}

--- Every blob ends parked over the handle, which the slicer puts at the bed's centre.
local function parks_at(rec, x, y)
    local move = string.format("G1 X%.3f Y%.3f F", x, y)
    for i, insert in ipairs(rec.inserts) do
        if not insert.gcode:find(move, 1, true) then return false, i end
    end
    return #rec.inserts > 0
end

--- Speeds [mm/s] of the retraction moves in the plugin's G-code, as a set.
local function retract_speeds(rec)
    local speeds = {}
    for _, insert in ipairs(rec.inserts) do
        for feed in insert.gcode:gmatch("G1 E%-[%d.]+ F(%d+)") do
            speeds[tonumber(feed) / 60] = true
        end
    end
    return speeds
end

--- The speed [mm/s] a plugin reports in its summary line.
local function speed(rec)
    return tonumber(rec.printed[#rec.printed]:match("speed (%d+) mm/s"))
end

local function only(set, value)
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    return n == 1 and set[value] == true
end

for _, plugin in ipairs(DRAWN) do
    local name = plugin.name

    t.test(name .. " draws around the centre of the printer's own bed", function()
        local rec = fake.run(fake.indx(), plugin.file)
        t.eq(fake.error_shown(rec), nil)
        t.eq(parks_at(rec, 124, 102.5), true)       -- 248 x 205
    end)

    t.test(name .. " lets a typed bed size win", function()
        local rec = fake.run(fake.indx(), plugin.file, {bed_width = 300, bed_depth = 280})
        t.eq(fake.error_shown(rec), nil)
        t.eq(parks_at(rec, 150, 140), true)
    end)

    t.test(name .. " asks for a bed size on a printer it does not know", function()
        local printer = fake.core_one()
        printer.printer.printer_model = "VORON24"
        local rec = fake.run(printer, plugin.file)
        t.eq(fake.error_shown(rec), plugin.code .. ": SET BED SIZE")
        t.eq(#rec.inserts, 0)
        t.eq(#rec.sets, 0)
    end)

    t.test(name .. " takes a typed bed size on a printer it does not know", function()
        local printer = fake.core_one()
        printer.printer.printer_model = "VORON24"
        local rec = fake.run(printer, plugin.file, {bed_width = 350, bed_depth = 350})
        t.eq(fake.error_shown(rec), nil)
        t.eq(parks_at(rec, 175, 175), true)
    end)

    t.test(name .. " prints with the tool it is given, and that tool's settings", function()
        local rec = fake.run(fake.indx(), plugin.file, {extruder = 3})
        t.eq(fake.error_shown(rec), nil)
        t.eq(rec.objects[1].object_params.extruder, 3)
        t.eq(only(retract_speeds(rec), 50), true, "tool 3 retracts at 50 mm/s")
    end)

    t.test(name .. " prints with tool 1 unless told otherwise", function()
        local rec = fake.run(fake.indx(), plugin.file)
        t.eq(rec.objects[1].object_params.extruder, 1)
        t.eq(only(retract_speeds(rec), 40), true, "tool 1 retracts at 40 mm/s")
    end)

    t.test(name .. " reads a single-tool printer's print preset", function()
        local rec = fake.run(fake.core_one(), plugin.file)
        t.eq(fake.error_shown(rec), nil)
        t.eq(parks_at(rec, 125, 110), true)         -- 250 x 220
        t.eq(only(retract_speeds(rec), 45), true, "the print preset retracts at 45 mm/s")
    end)

    t.test(name .. " refuses a tool the printer lacks", function()
        local rec = fake.run(fake.indx(), plugin.file, {extruder = 9})
        t.eq(fake.error_shown(rec), plugin.code .. ": BAD EXTRUDER")
        t.eq(#rec.inserts, 0)
        t.eq(#rec.sets, 0)
    end)

    t.test(name .. " sets the first layer height where the tool reads it", function()
        local boxes = {}
        for _, write in ipairs(fake.run(fake.indx(), plugin.file, {extruder = 3}).sets) do
            if write.key == "first_layer_height" then
                table.insert(boxes, write.box)
                t.eq(write.value, plugin.first_layer, write.box)
            end
        end
        t.eq(table.concat(boxes, ","), "print,tool3")
    end)

    t.test(name .. " reads the filament of the tool it is given", function()
        local usual = speed(fake.run(fake.indx(), plugin.file, {extruder = 3}))
        local capped = fake.indx()
        capped.slots[3].filament_max_volumetric_speed = 2
        t.eq(speed(fake.run(capped, plugin.file, {extruder = 3})) < usual, true,
             "tool 3's own filament caps the speed")
        local other = fake.indx()
        other.slots[1].filament_max_volumetric_speed = 2
        t.eq(speed(fake.run(other, plugin.file, {extruder = 3})), usual,
             "tool 1's filament does not")
    end)

    t.test(name .. " asks for a bed size when only one side is typed on a printer it does not know", function()
        local printer = fake.core_one()
        printer.printer.printer_model = "VORON24"
        local rec = fake.run(printer, plugin.file, {bed_width = 350})
        t.eq(fake.error_shown(rec), plugin.code .. ": SET BED SIZE")
        t.eq(#rec.inserts, 0)
    end)
end

t.test("PA Pattern draws on the layer height of the print", function()
    local printer = fake.indx()
    printer.print.layer_height = 0.15
    local rec = fake.run(printer, "pa_pattern", {extruder = 3})
    t.eq(fake.error_shown(rec), nil)
    for _, write in ipairs(rec.sets) do
        if write.key == "first_layer_height" then t.eq(write.value, 0.15, write.box) end
    end
    t.near(rec.inserts[2].z - rec.inserts[1].z, 0.15, 1e-9)
end)

t.test("Flow Ratio steps around the multiplier of the tool's own filament", function()
    local rec = fake.run(fake.indx(), "flow_ratio", {extruder = 3})
    t.eq(rec.printed[#rec.printed]:find("baseline 0.930", 1, true) ~= nil, true,
         rec.printed[#rec.printed])
end)

t.test("Flow Ratio and Retraction slice at half the nozzle of the tool they print with", function()
    for _, file in ipairs{"flow_ratio", "retraction"} do
        local layer_height
        for _, write in ipairs(fake.run(fake.indx(), file, {extruder = 3}).sets) do
            if write.key == "layer_height" then layer_height = write.value end
        end
        t.eq(layer_height, 0.3, file)               -- tool 3 has a 0.6 nozzle
    end
end)

-- The two plugins that build their object from the bundle's SVG profiles.
local tower_gen = require("temperature_tower_gen")
local flow_gen = require("max_volumetric_flow_gen")

--- Give a printer's slicer the bundle's SVGs, embossed at the widths the plugins check.
local function with_profiles(printer)
    local function profile(width)
        return {min_x = 0, max_x = width, min_y = 0, max_y = 10, min_z = 0, max_z = 1}
    end
    printer.svg_bounds = {
        [tower_gen.BLOCK_SVG] = profile(tower_gen.BLOCK_W_TOP),
        [tower_gen.WEDGE_SVG] = profile(5),
        [flow_gen.COMB_SVG] = profile(flow_gen.COMB_W),
    }
    return printer
end

local function named(printer, model)
    printer.printer.printer_model = model
    return printer
end

local function boxes_written(rec, key)
    local boxes = {}
    for _, write in ipairs(rec.sets) do
        if write.key == key then table.insert(boxes, write.box) end
    end
    return table.concat(boxes, ",")
end

t.test("Max Volumetric Speed checks its tower against the printer's own bed", function()
    local rec = fake.run(with_profiles(named(fake.core_one(), "MINI")), "max_volumetric_flow")
    t.eq(fake.error_shown(rec), "MAXFLOW: BED TOO SMALL")      -- 180 mm wide
end)

t.test("Max Volumetric Speed lets a typed bed width win", function()
    local rec = fake.run(with_profiles(named(fake.core_one(), "MINI")), "max_volumetric_flow",
                         {bed_width = 250})
    t.eq(fake.error_shown(rec), nil)
    t.eq(#rec.objects, 1)
end)

t.test("Max Volumetric Speed asks for a bed width on a printer it does not know", function()
    local rec = fake.run(with_profiles(named(fake.core_one(), "VORON24")), "max_volumetric_flow")
    t.eq(fake.error_shown(rec), "MAXFLOW: SET BED WIDTH")
    t.eq(#rec.sets, 0)
end)

t.test("Max Volumetric Speed refuses a tool the printer lacks", function()
    local rec = fake.run(with_profiles(fake.indx()), "max_volumetric_flow", {extruder = 9})
    t.eq(fake.error_shown(rec), "MAXFLOW: BAD EXTRUDER")
    t.eq(#rec.sets, 0)
end)

t.test("Max Volumetric Speed prints with the tool it is given and lifts that tool's limits", function()
    local rec = fake.run(with_profiles(fake.indx()), "max_volumetric_flow", {extruder = 3})
    t.eq(fake.error_shown(rec), nil)
    t.eq(rec.objects[1].object_params.extruder, 3)
    t.eq(boxes_written(rec, "filament_max_volumetric_speed"), "slot3")
    t.eq(boxes_written(rec, "first_layer_height"), "print,tool3")
end)

t.test("Max Volumetric Speed writes no tool preset on a single-tool printer", function()
    local rec = fake.run(with_profiles(fake.core_one()), "max_volumetric_flow")
    t.eq(fake.error_shown(rec), nil)
    t.eq(boxes_written(rec, "first_layer_height"), "print")
end)

t.test("Temp Tower refuses a tool the printer lacks", function()
    local rec = fake.run(with_profiles(fake.indx()), "temperature_tower", {extruder = 9})
    t.eq(fake.error_shown(rec), "TEMPTOWER: BAD EXTRUDER")
    t.eq(#rec.inserts, 0)
end)

t.test("Temp Tower prints with the tool it is given", function()
    local rec = fake.run(with_profiles(fake.indx()), "temperature_tower", {extruder = 3})
    t.eq(fake.error_shown(rec), nil)
    t.eq(rec.objects[1].object_params.extruder, 3)
    t.eq(#rec.inserts > 0, true)
    for _, insert in ipairs(rec.inserts) do
        t.eq(insert.gcode:match("^M104 (T%d+) S"), "T2", insert.gcode)
    end
end)

t.test("Temp Tower takes a second material slot of a single-tool printer", function()
    local printer = with_profiles(fake.core_one())
    table.insert(printer.slots, {filament_type = "PETG", temperature = 240})
    local rec = fake.run(printer, "temperature_tower", {extruder = 2})
    t.eq(fake.error_shown(rec), nil)
    t.eq(rec.objects[1].object_params.extruder, 2)
    t.eq(#rec.inserts > 0, true)
    for _, insert in ipairs(rec.inserts) do
        t.eq(insert.gcode:match("^M104 (T%d+) S"), "T0", insert.gcode)   -- the one hotend
    end
end)

--- Every G-code line a plugin inserted, joined.
local function inserted(rec)
    local parts = {}
    for _, insert in ipairs(rec.inserts) do table.insert(parts, insert.gcode) end
    return table.concat(parts, "\n")
end

-- The Firmware field stays on auto in these two, so the printer's model decides.
t.test("PA Pattern sets acceleration the way an MK3S reads it", function()
    local rec = fake.run(named(fake.core_one(), "MK3S"), "pa_pattern", {accel = 1500})
    t.eq(fake.error_shown(rec), nil)
    local gcode = inserted(rec)
    t.eq(gcode:find("M204 S1500", 1, true) ~= nil, true, "M204 S1500")
    t.eq(gcode:find("M204 P", 1, true), nil, "M204 P")
end)

t.test("PA Pattern sets acceleration the way an MK3.5 reads it", function()
    local rec = fake.run(named(fake.core_one(), "MK3.5"), "pa_pattern", {accel = 1500})
    t.eq(fake.error_shown(rec), nil)
    local gcode = inserted(rec)
    t.eq(gcode:find("M204 P1500", 1, true) ~= nil, true, "M204 P1500")
    t.eq(gcode:find("M204 S", 1, true), nil, "M204 S")
end)

t.test("Flow Ratio reads its Mode whatever its case and the spaces around it", function()
    local typed = inserted(fake.run(fake.core_one(), "flow_ratio", {mode = " Wide "}))
    t.eq(typed == inserted(fake.run(fake.core_one(), "flow_ratio", {mode = "wide"})), true,
         "the plate of wide")
    t.eq(typed ~= inserted(fake.run(fake.core_one(), "flow_ratio")), true,
         "not the plate of the default, coarse")
end)

t.test("Flow Ratio reads its Top Pattern whatever its case and the spaces around it", function()
    local typed = inserted(fake.run(fake.core_one(), "flow_ratio", {pattern = "MONOTONIC "}))
    t.eq(typed == inserted(fake.run(fake.core_one(), "flow_ratio", {pattern = "monotonic"})),
         true, "the plate of monotonic")
    t.eq(typed ~= inserted(fake.run(fake.core_one(), "flow_ratio")), true,
         "not the plate of the default, archimedean")
end)

t.test("Flow Ratio's summary names the mode and pattern it drew", function()
    local rec = fake.run(fake.core_one(), "flow_ratio", {mode = "FINE", pattern = " Monotonic"})
    t.eq(rec.printed[#rec.printed]:match("^Flow Ratio: ([^,]+),"), "fine/monotonic")
end)

-- The XL family keeps print values per tool whatever the tool count, so on an XL with
-- one tool the tool's print preset is still the one the slicer follows.
t.test("the drawn plates take a one-tool XL's values from its tool's print preset", function()
    for _, plugin in ipairs(DRAWN) do
        local rec = fake.run(fake.xl_one_tool(), plugin.file)
        t.eq(fake.error_shown(rec), nil, plugin.name)
        local speeds = retract_speeds(rec)
        t.eq(speeds[45], true, plugin.name .. ": the tool's 45 mm/s")
        t.eq(speeds[35], nil, plugin.name .. ": the print preset's 35 mm/s")
        t.eq(parks_at(rec, 180, 180), true, plugin.name .. ": centred on 360 x 360")
    end
end)

t.test("the drawn plates set a one-tool XL's first layer on its tool's print preset too", function()
    for _, plugin in ipairs(DRAWN) do
        local rec = fake.run(fake.xl_one_tool(), plugin.file)
        t.eq(boxes_written(rec, "first_layer_height"), "print,tool1", plugin.name)
    end
end)

t.test("Max Volumetric Speed writes a one-tool XL's tool print preset too", function()
    local rec = fake.run(with_profiles(fake.xl_one_tool()), "max_volumetric_flow")
    t.eq(fake.error_shown(rec), nil)
    t.eq(boxes_written(rec, "first_layer_height"), "print,tool1")
end)

t.test("PA Pattern steps RepRapFirmware's pressure advance on its tool's drive", function()
    local rec = fake.run(fake.indx(), "pa_pattern", {extruder = 3, firmware = "rrf"})
    t.eq(fake.error_shown(rec), nil)
    local gcode = inserted(rec)
    t.eq(gcode:find("M572 D2 S", 1, true) ~= nil, true, "M572 D2")
    t.eq(gcode:find("M572 D0", 1, true), nil, "M572 D0")
end)

t.run()
