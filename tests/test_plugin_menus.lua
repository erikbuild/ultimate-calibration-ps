-- ABOUTME: Checks that every plugin in the bundle lists under one "Ultimate Calibration"
-- ABOUTME: menu folder, under an entry name no other known plugin uses.

package.path = "tests/?.lua;" .. package.path
local t = require("harness")

local DIR = "build.erik.ultimate-calibration/"
local PLUGINS = {"pa_pattern", "flow_ratio", "retraction", "max_volumetric_flow", "voron_cube", "temperature_tower"}
-- Each entry reads as an action: run a test, or load the cube.
local ENTRIES = {
    pa_pattern = "run PA Pattern", flow_ratio = "run Flow Ratio", retraction = "run Retraction",
    max_volumetric_flow = "run Max Volumetric Speed", voron_cube = "load Voron Cube",
    temperature_tower = "run Temp Tower",
}

for _, name in ipairs(PLUGINS) do
    t.test(name .. " is listed as Ultimate Calibration/" .. ENTRIES[name], function()
        local env = setmetatable({}, {__index = _G})
        assert(loadfile(DIR .. name .. ".lua", "t", env))()
        t.eq(env.info.menu, "Ultimate Calibration/" .. ENTRIES[name])
    end)
end

t.test("max volumetric flow is shown as Max Volumetric Speed, the slicers' name", function()
    local env = setmetatable({}, {__index = _G})
    assert(loadfile(DIR .. "max_volumetric_flow.lua", "t", env))()
    t.eq(env.info.title, "Max Volumetric Speed")
    t.eq(env.info.menu, "Ultimate Calibration/run Max Volumetric Speed")
end)

t.test("voron cube is listed as load Voron Cube and loads without require", function()
    local env = {}                  -- the startup scan provides no require
    assert(loadfile(DIR .. "voron_cube.lua", "t", env))()
    t.eq(env.info.menu, "Ultimate Calibration/load Voron Cube")
end)

-- The slicer files menu items by name alone and aborts at startup when a plugin's
-- menu entry repeats a name already in use, even under another submenu. 3.0.0-beta1
-- bundles Calibration/Flow Tower and Calibration/Temperature Tower; the Marketplace
-- plugin "Calibration Tools (Ironing, PA, Flow, Retraction)" lists Flow Ratio,
-- PA Pattern, Retraction, Ironing and Firmware Probe under Calibration (SmokeXXL).
local TAKEN_MENU_NAMES = {
    ["Calibration"] = true, ["Flow Tower"] = true, ["Temperature Tower"] = true,
    ["Calibration (SmokeXXL)"] = true, ["Flow Ratio"] = true, ["PA Pattern"] = true,
    ["Retraction"] = true, ["Ironing"] = true, ["Firmware Probe"] = true,
}

t.test("no menu entry repeats a name in use by the slicer, a Marketplace plugin or this bundle", function()
    local seen = {["Ultimate Calibration"] = true}
    for _, name in ipairs(PLUGINS) do
        local env = setmetatable({}, {__index = _G})
        assert(loadfile(DIR .. name .. ".lua", "t", env))()
        local entry = env.info.menu:match("([^/]+)$")
        t.eq(TAKEN_MENU_NAMES[entry], nil, env.info.menu)
        t.eq(seen[entry], nil, env.info.menu)
        seen[entry] = true
    end
end)

t.run()
