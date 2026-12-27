-- ABOUTME: Checks that every Lua file in the bundle survives the slicer's startup scan,
-- ABOUTME: which runs each one as a plugin candidate in a state that has no require.

package.path = "tests/?.lua;" .. package.path
local t = require("harness")

local DIR = "build.erik.ultimate-calibration/"

-- The scan's Lua state opens the base, table, math and string libraries only.
local function scan_environment()
    local absent = {require = true, package = true, io = true, os = true}
    return setmetatable({}, {__index = function(_, name)
        if not absent[name] then return _G[name] end
    end})
end

local files = {}
for path in io.popen('ls "' .. DIR .. '"*.lua'):lines() do
    table.insert(files, path)
end

t.test("the bundle holds Lua files to scan", function()
    t.eq(#files > 0, true)
end)

for _, path in ipairs(files) do
    t.test(path:sub(#DIR + 1) .. " runs to the end under the startup scan", function()
        local ok, err = pcall(assert(loadfile(path, "t", scan_environment())))
        t.eq(ok, true, tostring(err))
    end)
end

t.run()
