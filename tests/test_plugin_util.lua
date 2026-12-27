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

t.run()
