-- ABOUTME: Checks that the bundle goes by one name and one id: the manifest's name is
-- ABOUTME: the README's title, and the manifest's id is the bundle folder's name.

package.path = "tests/?.lua;" .. package.path
local t = require("harness")

local BUNDLE = "build.erik.ultimate-calibration"

local function read(path)
    local f = assert(io.open(path))
    local text = f:read("a")
    f:close()
    return text
end

local function manifest(field)
    return read(BUNDLE .. "/manifest.json"):match('"' .. field .. '"%s*:%s*"(.-)"')
end

t.test("the bundle is named Ultimate Calibration for PrusaSlicer3", function()
    t.eq(manifest("name"), "Ultimate Calibration for PrusaSlicer3")
end)

t.test("the README's title is the bundle's name", function()
    t.eq(read("README.md"):match("^# ([^\n]*)"), manifest("name"))
end)

t.test("the bundle's id is its folder's name", function()
    t.eq(manifest("id"), BUNDLE)
end)

t.test("the README's install step names the bundle's folder", function()
    t.eq(read("README.md"):match("Copy %(or symlink%) the `(.-)` directory"), BUNDLE)
end)

t.test("release.sh zips the bundle's folder", function()
    t.eq(read("release.sh"):match("\nBUNDLE=([^\n]*)"), BUNDLE)
end)

t.run()
