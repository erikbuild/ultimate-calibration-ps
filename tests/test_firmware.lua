-- ABOUTME: Tests for the firmware module's flavor detection and G-code dialect helpers.
-- ABOUTME: Covers the pure surface only; the bed-reading adapter is verified in the app.

-- Run from the repo root: lua5.4 tests/test_firmware.lua

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path

local t = require("harness")
local firmware = require("firmware")

-- The CORE One (L, Oak and INDX variants included), MK4, MK3.9 and XL profiles declare
-- prusabuddy, the MK2 and MK3 profiles marlin; every other model is taken as marlin2.
-- Model strings below are as reported by the Firmware Probe against real profiles, or
-- as Prusa's vendor file lists them, not assumed.
t.test("INDX resolves to prusabuddy", function()
    t.eq(firmware.resolve("auto", "COREONE_INDX8T"), "prusabuddy")
end)

-- The tool-count suffix is a variant marker, so match the family rather than one model.
t.test("other INDX variants resolve to prusabuddy", function()
    t.eq(firmware.resolve("auto", "COREONE_INDX4T"), "prusabuddy")
    t.eq(firmware.resolve("auto", "COREONE_INDX"), "prusabuddy")
end)

t.test("plain CORE One resolves to prusabuddy", function()
    t.eq(firmware.resolve("auto", "COREONE"), "prusabuddy")
end)

-- Detection goes by the model's family, never by its tool count.
t.test("XL resolves to prusabuddy", function()
    t.eq(firmware.resolve("auto", "XLIS"), "prusabuddy")
    t.eq(firmware.resolve("auto", "XLP"), "prusabuddy")
end)

t.test("MK4 resolves to prusabuddy", function()
    t.eq(firmware.resolve("auto", "MK4S"), "prusabuddy")
end)

t.test("an unknown or empty model falls back to marlin2", function()
    t.eq(firmware.resolve("auto", ""), "marlin2")
    t.eq(firmware.resolve("auto", nil), "marlin2")
    t.eq(firmware.resolve("auto", "SOME_THIRD_PARTY"), "marlin2")
end)

t.test("detect: Buddy families are prusabuddy", function()
    for _, model in ipairs{
        "COREONE", "COREONEOAK", "COREONEL", "COREONE_INDX8T", "COREONEL_INDX8T",
        "MK4", "MK4S", "MK3.9", "MK3.9S", "XLIS", "XLP",
    } do
        t.eq(firmware.detect(model), "prusabuddy", model)
    end
end)

-- The MK2.5 is an MK2 with another extruder, and the MMU names are the same printers.
t.test("detect: the MK2 and MK3 families are marlin", function()
    for _, model in ipairs{
        "MK2S", "MK2.5", "MK2.5S", "MK2.5SMMU2S", "MK3", "MK3S", "MK3SMMU2S", "MK3SMMU3",
    } do
        t.eq(firmware.detect(model), "marlin", model)
    end
end)

-- The MK3.5 is an MK3 frame on a Buddy board whose profile declares marlin2.
-- Also a model that only contains a family name, or could not be read at all.
t.test("detect: every other model, or none, is marlin2", function()
    for _, model in ipairs{
        "MINI", "MINIIS", "MK3.5", "MK3.5S", "MK3.5MMU3", "ENDER3", "NOT_MK4", "NOT_MK3", "",
    } do
        t.eq(firmware.detect(model), "marlin2", model)
    end
    t.eq(firmware.detect(nil), "marlin2")
end)

t.test("an explicit choice overrides detection", function()
    for _, flavor in ipairs{"marlin", "marlin2", "prusabuddy", "klipper", "rrf"} do
        t.eq(firmware.resolve(flavor, "COREONE_INDX8T"), flavor, flavor)
    end
end)

-- Runtime errors are invisible in the plugin UI, so an unusable value must degrade
-- to detection rather than throw.
t.test("an unrecognised choice falls back to detection", function()
    t.eq(firmware.resolve("bogus", "COREONE_INDX8T"), "prusabuddy")
    t.eq(firmware.resolve("", "MK4S"), "prusabuddy")
    t.eq(firmware.resolve(nil, "MK4S"), "prusabuddy")
    for _, requested in ipairs{"auto", "", "bogus"} do
        t.eq(firmware.resolve(requested, "COREONE_INDX8T"), "prusabuddy", requested)
        t.eq(firmware.resolve(requested, "MINI"), "marlin2", requested)
    end
    t.eq(firmware.resolve(nil, "COREONE_INDX8T"), "prusabuddy")
end)

-- The field is free text, so people type the name as they know it.
t.test("a choice is recognised whatever its case and surrounding spaces", function()
    t.eq(firmware.resolve("Klipper", "COREONE_INDX8T"), "klipper")
    t.eq(firmware.resolve("KLIPPER", "MINI"), "klipper")
    t.eq(firmware.resolve(" rrf ", "MK4S"), "rrf")
    t.eq(firmware.resolve("Marlin2\t", "COREONE"), "marlin2")
    t.eq(firmware.resolve(" AUTO ", "COREONE"), "prusabuddy")
end)

-- Command dialects, cross-checked against OrcaSlicer's GCodeWriter, which already
-- solves this: set_temperature (GCodeWriter.cpp:242-290) and set_pressure_advance (:499).

t.test("temperature is M104 S on the Marlin-family dialects", function()
    t.eq(firmware.set_temperature("marlin", 215), "M104 S215")
    t.eq(firmware.set_temperature("marlin2", 215), "M104 S215")
    t.eq(firmware.set_temperature("prusabuddy", 215), "M104 S215")
    t.eq(firmware.set_temperature("klipper", 215), "M104 S215")
end)

t.test("temperature uses G10 on RepRapFirmware and M104 P on Mach3", function()
    t.eq(firmware.set_temperature("rrf", 215), "G10 S215")
    t.eq(firmware.set_temperature("mach3", 215), "M104 P215")
    t.eq(firmware.set_temperature("machinekit", 215), "M104 P215")
end)

t.test("temperature is emitted as a whole number", function()
    t.eq(firmware.set_temperature("marlin2", 214.6), "M104 S215")
end)

t.test("temperature rounds to whole degrees in each dialect's command", function()
    for _, case in ipairs{
        {"prusabuddy", 254.6, "M104 S255"},
        {"klipper", 200.4, "M104 S200"},
        {"rrf", 230, "G10 S230"},
        {"mach3", 210, "M104 P210"},
        {"machinekit", 210, "M104 P210"},
    } do
        t.eq(firmware.set_temperature(case[1], case[2]), case[3], case[1])
    end
end)

-- Cross-checked against PrusaSlicer's GCodeWriter::set_acceleration_internal. M204 P
-- sets the acceleration of printing moves alone; the older M204 S also changes
-- travel moves, and is what legacy Marlin and Klipper understand.
t.test("acceleration follows each dialect", function()
    for _, case in ipairs{
        {"marlin", "M204 S4000"},
        {"marlin2", "M204 P4000"},
        {"prusabuddy", "M204 P4000"},
        {"klipper", "M204 S4000"},
        {"rrf", "M204 P4000"},
        {"repetier", "M201 X4000 Y4000"},
    } do
        t.eq(firmware.set_acceleration(case[1], 4000), case[2], case[1])
    end
end)

t.test("acceleration is emitted as a whole number", function()
    t.eq(firmware.set_acceleration("rrf", 2500.6), "M204 P2501")
end)

t.test("pressure advance follows each dialect", function()
    t.eq(firmware.set_pressure_advance("marlin2", 0.045), "M900 K0.045")
    t.eq(firmware.set_pressure_advance("prusabuddy", 0.045), "M572 S0.045")
    t.eq(firmware.set_pressure_advance("klipper", 0.045), "SET_PRESSURE_ADVANCE ADVANCE=0.045")
    t.eq(firmware.set_pressure_advance("rrf", 0.045), "M572 D0 S0.045")
    t.eq(firmware.set_pressure_advance("repetier", 0.045), "M233 X0.045 Y0.045")
end)

t.test("pressure advance formats each dialect's value", function()
    for _, case in ipairs{
        {"marlin", 0.05, "M900 K0.05"},
        {"marlin2", 0.0005, "M900 K0.0005"},
        {"prusabuddy", 0.02, "M572 S0.02"},
        {"rrf", 0.1, "M572 D0 S0.1"},
        {"repetier", 0.08, "M233 X0.08 Y0.08"},
    } do
        t.eq(firmware.set_pressure_advance(case[1], case[2]), case[3], case[1])
    end
end)

t.test("auto on a CORE One L sets pressure advance with M572", function()
    t.eq(firmware.set_pressure_advance(firmware.resolve("auto", "COREONEL"), 0.02), "M572 S0.02")
end)

-- Mach3/Machinekit have no pressure-advance concept. Returning nil lets a caller skip
-- the calibration rather than emit a command that means nothing on that controller.
t.test("pressure advance is nil where the dialect has no such command", function()
    t.eq(firmware.set_pressure_advance("mach3", 0.045), nil)
    t.eq(firmware.set_pressure_advance("machinekit", 0.045), nil)
    t.eq(firmware.set_pressure_advance("mach3", 0.05), nil)
    t.eq(firmware.set_pressure_advance("machinekit", 0.05), nil)
end)

-- A param declared without a default aborts PrusaSlicer during the startup scan
-- (SIGABRT), and only four type strings are accepted -- anything
-- else panics when the dialog opens. Both are worth guarding in a test.
t.test("PARAM is well-formed for the plugin dialog", function()
    local p = firmware.PARAM
    t.eq(type(p), "table")
    t.eq(p.name, "firmware")
    t.eq(type(p.label), "string")
    t.eq(p.type, "string")
    t.eq(p.default, "auto")
    t.eq(p.default ~= nil, true, "a param without a default crashes the app at startup")
end)

t.test("PARAM's label lists values resolve actually accepts", function()
    local choices = firmware.PARAM.label:match("%((.-)%)")
    t.eq(type(choices), "string", "label should list its choices in parentheses")
    local count = 0
    for word in choices:gmatch("[^|]+") do
        count = count + 1
        if word ~= "auto" then
            t.eq(firmware.FLAVORS[word] or false, true,
                 "label advertises '" .. word .. "' but resolve would reject it")
        end
    end
    t.eq(count > 1, true, "label should advertise more than one choice")
end)

t.test("PARAM's label lists every dialect that has a pressure-advance command", function()
    local choices = "|" .. firmware.PARAM.label:match("%((.-)%)") .. "|"
    for flavor in pairs(firmware.FLAVORS) do
        if firmware.set_pressure_advance(flavor, 0) then
            t.eq(choices:find("|" .. flavor .. "|", 1, true) ~= nil, true,
                 "label leaves out '" .. flavor .. "'")
        end
    end
end)

-- `require` does not exist during the startup metadata scan, so a plugin's `info` table
-- cannot pull the parameter from this module and has to repeat it literally. Load the
-- real plugin file in a bare environment (no `require`, as the scan provides) and check
-- the two definitions still agree.
t.test("pa_pattern's inline firmware param matches firmware.PARAM", function()
    local path = "build.erik.ultimate-calibration/pa_pattern.lua"
    local source = assert(io.open(path)):read("a")
    local env = {string = string, table = table, math = math, pcall = pcall}
    local chunk = assert(load(source, path, "t", env))
    local ok, err = pcall(chunk)
    t.eq(ok, true, "file scope must not need require: " .. tostring(err))
    t.eq(type(env.info), "table", "plugin must define a global info table")

    local declared
    for _, p in ipairs(env.info.params) do
        if p.name == "firmware" then declared = p end
    end
    t.eq(type(declared), "table", "plugin should declare the firmware param")
    for _, field in ipairs({"name", "label", "type", "default"}) do
        t.eq(declared[field], firmware.PARAM[field],
             "param field '" .. field .. "' has drifted from firmware.PARAM")
    end
    for key, value in pairs(firmware.PARAM) do
        t.eq(declared[key], value, "pa_pattern's firmware param lacks or changes '" .. key .. "'")
    end
    for key, value in pairs(declared) do
        t.eq(firmware.PARAM[key], value, "firmware.PARAM lacks or changes '" .. key .. "'")
    end
end)

-- The stricter form of the load above: nothing at all in scope, not even the
-- standard libraries.
t.test("pa_pattern's file scope runs in an empty environment", function()
    local plugin = {}
    local ok, err = pcall(assert(loadfile("build.erik.ultimate-calibration/pa_pattern.lua", "t", plugin)))
    t.eq(ok, true, "file scope must not use any global: " .. tostring(err))
    t.eq(type(plugin.info), "table", "plugin must define a global info table")
end)

-- Buddy firmware (>= 5.0.0) uses M572 natively; M900 only works via a
-- compatibility conversion, so the prusabuddy flavor emits the native command.
t.test("prusabuddy emits M572", function()
    t.eq(firmware.set_pressure_advance("prusabuddy", 0.045), "M572 S0.045")
    t.eq(firmware.set_pressure_advance("prusabuddy", 0), "M572 S0")
end)

-- RepRapFirmware keeps pressure advance per extruder drive, and tool n feeds from
-- drive n - 1 in the usual set-up.
t.test("rrf sets pressure advance on the drive of the tool in use", function()
    t.eq(firmware.set_pressure_advance("rrf", 0.045, 3), "M572 D2 S0.045")
    t.eq(firmware.set_pressure_advance("rrf", 0.045, 1), "M572 D0 S0.045")
    t.eq(firmware.set_pressure_advance("rrf", 0.045), "M572 D0 S0.045")
end)

t.test("the other dialects set pressure advance the same way whatever the tool", function()
    for _, flavor in ipairs{"marlin", "marlin2", "prusabuddy", "klipper", "repetier"} do
        t.eq(firmware.set_pressure_advance(flavor, 0.045, 3),
             firmware.set_pressure_advance(flavor, 0.045), flavor)
    end
end)

t.test("marlin2 still emits M900", function()
    t.eq(firmware.set_pressure_advance("marlin2", 0.045), "M900 K0.045")
end)

t.run()
