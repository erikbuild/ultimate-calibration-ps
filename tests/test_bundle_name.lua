-- ABOUTME: Checks that the bundle goes by one name: the manifest's name,
-- ABOUTME: which is also the README's title.

package.path = "tests/?.lua;" .. package.path
local t = require("harness")

local function read(path)
    local f = assert(io.open(path))
    local text = f:read("a")
    f:close()
    return text
end

local name = read("build.erik.calibration/manifest.json"):match('"name"%s*:%s*"(.-)"')

t.test("the bundle is named Ultimate Calibration for PrusaSlicer3", function()
    t.eq(name, "Ultimate Calibration for PrusaSlicer3")
end)

t.test("the README's title is the bundle's name", function()
    t.eq(read("README.md"):match("^# ([^\n]*)"), name)
end)

t.run()
