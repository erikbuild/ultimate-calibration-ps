-- ABOUTME: Tests for the test harness's own assertion helpers.
-- ABOUTME: Keeps near() honest since every numeric test depends on it.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")

t.test("near passes within tolerance", function()
    t.near(0.1 + 0.2, 0.3, 1e-9)
end)

t.test("near fails outside tolerance", function()
    local ok = pcall(t.near, 1.0, 1.1, 1e-3)
    t.eq(ok, false, "near should error for a 0.1 difference at eps 1e-3")
end)

t.run()
