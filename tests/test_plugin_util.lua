-- ABOUTME: Tests for the shared glue helpers: numeric string parsing.
-- ABOUTME: show_error/guarded need the live api and are exercised in e2e.

package.path = "build.erik.ultimate-calibration/?.lua;tests/?.lua;" .. package.path
local t = require("harness")
local util = require("plugin_util")

t.test("parse_number falls back on garbage", function()
    t.eq(util.parse_number("0.05", 1), 0.05)
    t.eq(util.parse_number("abc", 0.08), 0.08)
    t.eq(util.parse_number("", 0.08), 0.08)
    t.eq(util.parse_number(nil, 2), 2)
end)

t.test("parse_number treats a comma decimal as garbage", function()
    t.eq(util.parse_number("0,25", 0.5), 0.5)       -- not 0.25
end)

t.run()
