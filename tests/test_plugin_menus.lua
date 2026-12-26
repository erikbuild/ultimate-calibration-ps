-- ABOUTME: Checks that every plugin in the bundle lists under one "Ultimate Calibration"
-- ABOUTME: menu folder, separate from the slicer's own Calibration menu and its names.

package.path = "tests/?.lua;" .. package.path
local t = require("harness")

local DIR = "build.erik.calibration/"
local PLUGINS = {"pa_pattern", "flow_ratio", "retraction", "max_volumetric_flow", "voron_cube", "temperature_tower"}

for _, name in ipairs(PLUGINS) do
    t.test(name .. " is in the Ultimate Calibration menu", function()
        local env = setmetatable({}, {__index = _G})
        assert(loadfile(DIR .. name .. ".lua", "t", env))()
        t.eq(env.info.menu:match("^Ultimate Calibration/") ~= nil, true, env.info.menu)
    end)
end

t.test("max volumetric flow is shown as Max Volumetric Speed, the slicers' name", function()
    local env = setmetatable({}, {__index = _G})
    assert(loadfile(DIR .. "max_volumetric_flow.lua", "t", env))()
    t.eq(env.info.title, "Max Volumetric Speed")
    t.eq(env.info.menu, "Ultimate Calibration/Max Volumetric Speed")
end)

t.test("voron cube is listed as Voron Test Cube and loads without require", function()
    local env = {}                  -- the startup scan provides no require
    assert(loadfile(DIR .. "voron_cube.lua", "t", env))()
    t.eq(env.info.menu, "Ultimate Calibration/Voron Test Cube")
end)

-- The slicer files menu items by name alone and aborts at startup when a plugin's
-- menu entry repeats a name already in use; 3.0.0-beta1 bundles Calibration/Flow Tower
-- and Calibration/Temperature Tower.
local SLICER_MENU_NAMES = {["Calibration"] = true, ["Flow Tower"] = true, ["Temperature Tower"] = true}

t.test("no menu entry repeats a name in use by the slicer or this bundle", function()
    local seen = {["Ultimate Calibration"] = true}
    for _, name in ipairs(PLUGINS) do
        local env = setmetatable({}, {__index = _G})
        assert(loadfile(DIR .. name .. ".lua", "t", env))()
        local entry = env.info.menu:match("([^/]+)$")
        t.eq(SLICER_MENU_NAMES[entry], nil, env.info.menu)
        t.eq(seen[entry], nil, env.info.menu)
        seen[entry] = true
    end
end)

t.run()
