-- ABOUTME: Tests for the shared glue helpers: number parsing, the bed a printer has, and
-- ABOUTME: the tool, slot and settings a plugin prints with, read from a stand-in bed.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local util = require("plugin_util")
local fake = require("fake_slicer")

t.test("parse_number falls back on garbage", function()
    t.eq(util.parse_number("0.05", 1), 0.05)
    t.eq(util.parse_number("abc", 0.08), 0.08)
    t.eq(util.parse_number("", 0.08), 0.08)
    t.eq(util.parse_number(nil, 2), 2)
end)

t.test("parse_number reads a decimal comma as a decimal point", function()
    t.eq(util.parse_number("0,25", 0.5), 0.25)
    t.eq(util.parse_number("0,005", 1), 0.005)
    t.eq(util.parse_number(" 1,5 ", 0), 1.5)
end)

t.test("parse_number falls back when a comma does not make a number", function()
    t.eq(util.parse_number("1,2,3", 9), 9)
    t.eq(util.parse_number(",", 9), 9)
    t.eq(util.parse_number("1.000,5", 9), 9)
end)

t.test("typed_choice lower-cases a typed word and drops the spaces around it", function()
    t.eq(util.typed_choice("Wide"), "wide")
    t.eq(util.typed_choice("  fine\t"), "fine")
    t.eq(util.typed_choice("MONOTONIC "), "monotonic")
    t.eq(util.typed_choice("coarse"), "coarse")
    t.eq(util.typed_choice(""), "")
end)

t.test("typed_choice gives nothing for a value that is no text", function()
    t.eq(util.typed_choice(nil), nil)
    t.eq(util.typed_choice(3), nil)
    t.eq(util.typed_choice(true), nil)
end)

t.test("bed_size knows the bed of each Prusa family", function()
    for _, case in ipairs{
        {"COREONE", 250, 220}, {"COREONEOAK", 250, 220},
        {"COREONE_INDX", 248, 205}, {"COREONE_INDX8T", 248, 205},
        {"COREONEL", 300, 300}, {"COREONEL_INDX", 300, 275},
        {"MINI", 180, 180},
        {"MK4", 250, 210}, {"MK4S", 250, 210}, {"MK3.9S", 250, 210}, {"MK3.5", 250, 210},
        {"MK3S", 250, 210}, {"MK2.5S", 250, 210}, {"MK2S", 250, 210},
        {"XL", 360, 360}, {"XLIS", 360, 360}, {"XLP", 360, 360},
    } do
        local w, d = util.bed_size(case[1])
        t.eq(w, case[2], case[1] .. " width")
        t.eq(d, case[3], case[1] .. " depth")
    end
end)

t.test("bed_size has nothing for a printer it does not list", function()
    for _, model in ipairs{"", "VORON24", "ENDER3"} do
        t.eq(util.bed_size(model), nil, model)
    end
    t.eq(util.bed_size(nil), nil)
end)

t.test("bed_size matches a family only at the start of the model's name", function()
    for _, model in ipairs{"PRUSA_MINI", "XMK4", "MYCOREONE", "BIGXL"} do
        t.eq(util.bed_size(model), nil, model)
    end
end)

t.test("resolve_bed_size takes the printer's bed when the fields are 0", function()
    local w, d = util.resolve_bed_size(fake.bed(fake.indx()), 0, 0)
    t.eq(w, 248)
    t.eq(d, 205)
end)

t.test("resolve_bed_size lets a typed size win, each side on its own", function()
    local bed = fake.bed(fake.indx())
    local w, d = util.resolve_bed_size(bed, 200, 0)
    t.eq(w, 200)
    t.eq(d, 205)
    w, d = util.resolve_bed_size(bed, 0, 180)
    t.eq(w, 248)
    t.eq(d, 180)
end)

t.test("resolve_bed_size has no size for an unlisted printer left at 0", function()
    local printer = fake.core_one()
    printer.printer.printer_model = "VORON24"
    local bed = fake.bed(printer)
    local w, d = util.resolve_bed_size(bed, 0, 0)
    t.eq(w, nil)
    t.eq(d, nil)
    w, d = util.resolve_bed_size(bed, 350, 0)
    t.eq(w, 350)
    t.eq(d, nil)
    w, d = util.resolve_bed_size(bed, 350, 340)
    t.eq(w, 350)
    t.eq(d, 340)
end)

t.test("resolve_bed_size survives a printer whose model cannot be read", function()
    local printer = fake.core_one()
    printer.printer.printer_model = nil
    local w, d = util.resolve_bed_size(fake.bed(printer), 0, 220)
    t.eq(w, nil)
    t.eq(d, 220)
end)

t.test("resolve_bed_size survives a model that is no text", function()
    local printer = fake.core_one()
    printer.printer.printer_model = 4
    local w, d = util.resolve_bed_size(fake.bed(printer), 0, 0)
    t.eq(w, nil)
    t.eq(d, nil)
end)

t.test("resolve_tool gives extruder n slot n and tool n on a multi-tool printer", function()
    local slot, tool, tool_count = util.resolve_tool(fake.bed(fake.indx()), 3)
    t.eq(slot:value("filament_type"), "PLA")
    t.eq(tool, 3)
    t.eq(tool_count, 3)
end)

t.test("resolve_tool puts every slot of a single-tool printer on tool 1", function()
    local printer = fake.core_one()
    table.insert(printer.slots, {filament_type = "PETG"})
    local slot, tool, tool_count = util.resolve_tool(fake.bed(printer), 2)
    t.eq(slot:value("filament_type"), "PETG")
    t.eq(tool, 1)
    t.eq(tool_count, 1)
end)

t.test("resolve_tool refuses an extruder the printer lacks", function()
    local indx, core_one = fake.bed(fake.indx()), fake.bed(fake.core_one())
    for _, extruder in ipairs{0, -1, 4, 9} do
        t.eq(util.resolve_tool(indx, extruder), nil, "INDX " .. extruder)
    end
    t.eq(util.resolve_tool(core_one, 2), nil, "CORE One 2")
    t.eq(util.resolve_tool(core_one, nil), nil, "no number")
end)

t.test("motion_settings reads a multi-tool printer's tool, slot and tool print preset", function()
    local bed = fake.bed(fake.indx())
    local slot, tool, tool_count = util.resolve_tool(bed, 3)
    local S = util.motion_settings(bed, slot, tool, tool_count)
    t.eq(S.nozzle, 0.6)
    t.eq(S.retract_speed, 50)           -- tool 3's, not the print preset's 35
    t.eq(S.deretract_speed, 30)
    t.eq(S.perimeter_speed, 250)
    t.eq(S.travel_speed, 350)
    t.eq(S.retract, 0.8)
    t.eq(S.zhop, 0.2)
    t.eq(S.retract_layer_change, true)
    t.eq(S.vol_cap, 24)                 -- slot 3's
    t.eq(S.flow_mult, 0.93)
end)

t.test("motion_settings reads a single-tool printer's print preset", function()
    local bed = fake.bed(fake.core_one())
    local slot, tool, tool_count = util.resolve_tool(bed, 1)
    local S = util.motion_settings(bed, slot, tool, tool_count)
    t.eq(S.nozzle, 0.4)
    t.eq(S.retract, 0.7)                -- the print preset's, not the tool preset's 2.0
    t.eq(S.retract_speed, 45)
    t.eq(S.deretract_speed, 25)
    t.eq(S.perimeter_speed, 150)
    t.eq(S.travel_speed, 350)
    t.eq(S.zhop, 0.2)
    t.eq(S.retract_layer_change, true)
    t.eq(S.vol_cap, 15)
    t.eq(S.filament_d, 1.75)
    t.eq(S.flow_mult, 1.0)
end)

t.test("motion_settings falls back to usable values where nothing can be read", function()
    local bed = fake.bed{printer = {}, print = {}, tools = {{print = {}}}, slots = {{}}}
    local slot, tool, tool_count = util.resolve_tool(bed, 1)
    local S = util.motion_settings(bed, slot, tool, tool_count)
    for name, value in pairs{nozzle = 0.4, perimeter_speed = 0, travel_speed = 150, retract = 0.8,
                             retract_speed = 35, deretract_speed = 0, zhop = 0.5,
                             retract_layer_change = true, vol_cap = 0, filament_d = 1.75,
                             flow_mult = 1.0} do
        t.eq(S[name], value, name)
    end
end)

local function first_layer_writes(printer, extruder)
    local bed, rec = fake.bed(printer)
    local _, tool, tool_count = util.resolve_tool(bed, extruder)
    util.set_first_layer_height(bed, tool, tool_count, 0.3)
    local boxes = {}
    for _, write in ipairs(rec.sets) do
        t.eq(write.key, "first_layer_height")
        t.eq(write.value, 0.3)
        table.insert(boxes, write.box)
    end
    return table.concat(boxes, ",")
end

t.test("set_first_layer_height writes only the print preset on a single-tool printer", function()
    t.eq(first_layer_writes(fake.core_one(), 1), "print")
end)

t.test("set_first_layer_height also writes the tool's print preset on a multi-tool printer", function()
    t.eq(first_layer_writes(fake.indx(), 3), "print,tool3")
end)

t.test("set_first_layer_height also writes the tool's print preset on a one-tool XL", function()
    t.eq(first_layer_writes(fake.xl_one_tool(), 1), "print,tool1")
end)

t.test("motion_settings reads the tool's print preset on a one-tool XL", function()
    local bed = fake.bed(fake.xl_one_tool())
    local slot, tool, tool_count = util.resolve_tool(bed, 1)
    local S = util.motion_settings(bed, slot, tool, tool_count)
    t.eq(S.nozzle, 0.6)
    t.eq(S.retract, 0.7)
    t.eq(S.retract_speed, 45)
    t.eq(S.zhop, 0.2)
    t.eq(S.perimeter_speed, 160)
    t.eq(S.vol_cap, 18)
    t.eq(S.flow_mult, 1.04)
end)

local function model_named(model)
    local printer = fake.core_one()
    printer.printer.printer_model = model
    return fake.bed(printer)
end

t.test("tool_presets_apply: yes on a printer with several tools", function()
    t.eq(util.tool_presets_apply(fake.bed(fake.indx()), 3), true)
    t.eq(util.tool_presets_apply(model_named("SOME_THIRD_PARTY"), 2), true)
end)

t.test("tool_presets_apply: yes on every XL, with one tool too", function()
    for _, model in ipairs{"XLIS", "XL", "XL2IS", "XLP", "XLP1T", "XLP5T"} do
        t.eq(util.tool_presets_apply(model_named(model), 1), true, model)
    end
end)

t.test("tool_presets_apply: no on a single-tool printer of another family", function()
    for _, model in ipairs{"COREONE", "COREONEL", "MK4S", "MINI", "NOT_XL", "SOME_THIRD_PARTY", ""} do
        t.eq(util.tool_presets_apply(model_named(model), 1), false, model)
    end
end)

t.test("tool_presets_apply: no when a single-tool printer's model cannot be read", function()
    t.eq(util.tool_presets_apply(model_named(nil), 1), false)
    t.eq(util.tool_presets_apply(model_named(42), 1), false)
end)

t.run()
