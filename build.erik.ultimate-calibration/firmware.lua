-- ABOUTME: Determines which G-code dialect the active printer speaks, and builds
-- ABOUTME: dialect-correct commands for calibration plugins that emit custom G-code.

local M = {}

--- Parameter to splice into a plugin's info.params. The dialog has no dropdown control,
--- so this is a free-text field whose label carries the valid values, and "auto" leaves
--- the choice to detection. A default is mandatory: a param without one aborts the
--- application during the startup plugin scan.
M.PARAM = {
    name = "firmware",
    label = "Firmware (auto|marlin|marlin2|prusabuddy|klipper|rrf|repetier)",
    type = "string",
    default = "auto",
}

--- Dialects this module can emit commands for. Anything outside this set is treated
--- as unusable input, not as an error.
M.FLAVORS = {
    marlin = true, marlin2 = true, prusabuddy = true,
    klipper = true, rrf = true, repetier = true,
    mach3 = true, machinekit = true,
}

--- Model-name prefixes of Prusa's printer families, each with the dialect its profile
--- declares. The longer prefix comes first where one starts with another: an MK3.5 or
--- MK3.9 is no MK3.
local FAMILIES = {
    {"COREONE", "prusabuddy"},      -- L, Oak and INDX variants included
    {"MK4", "prusabuddy"},
    {"MK3.9", "prusabuddy"},
    {"XL", "prusabuddy"},
    {"MK3.5", "marlin2"},
    {"MK3", "marlin"},
    {"MK2", "marlin"},              -- MK2.5 and MK2S included
}

--- Infer the dialect from what the plugin API lets us observe about the printer.
-- gcode_flavor is unreadable from Lua and printer_vendor/printer_variant come back empty,
-- so printer_model is the only identifier available. Models carry variant suffixes
-- ("COREONE_INDX8T" ends in a tool-count marker, "MK4S" in a revision), so match the
-- family rather than one exact string. Every other model is taken as marlin2.
-- @param model string|nil printer_model, may be empty
function M.detect(model)
    for _, family in ipairs(FAMILIES) do
        local prefix, flavor = family[1], family[2]
        if model and model:sub(1, #prefix) == prefix then
            return flavor
        end
    end
    return "marlin2"
end

--- Pick a dialect from the user's choice, falling back to detection.
-- The choice is typed into a free-text field, so its case and the spaces around it
-- do not count.
-- "auto", an empty value, or anything unrecognised all fall through to detection:
-- plugin runtime errors are invisible in the UI, so bad input must never throw.
-- @param requested string|nil the firmware parameter's value
function M.resolve(requested, model)
    local choice = require("plugin_util").typed_choice(requested)
    if choice and M.FLAVORS[choice] then
        return choice
    end
    return M.detect(model)
end

--- Resolve a dialect from the live project.
-- The only function here that touches the plugin API, and so the only one not unit
-- tested. Every read is guarded: a plugin runtime error closes the dialog with no
-- message to the user, so an unexpected API shape must degrade to detection rather
-- than take the whole run down.
-- @param bed BedInstRef from api.project:current_bed()
-- @param requested string|nil the firmware parameter's value
function M.from_bed(bed, requested)
    local ok, model = pcall(function()
        return bed:printer_presets():value("printer_model")
    end)
    if not ok or type(model) ~= "string" then model = "" end
    return M.resolve(requested, model)
end

--- Set the hotend temperature, without waiting.
-- @param flavor string a value from M.FLAVORS
-- @param celsius number target temperature; emitted as a whole number
function M.set_temperature(flavor, celsius)
    local degrees = math.floor(celsius + 0.5)
    if flavor == "rrf" then
        return string.format("G10 S%d", degrees)          -- M104 is deprecated on RRF
    elseif flavor == "mach3" or flavor == "machinekit" then
        return string.format("M104 P%d", degrees)         -- P rather than S
    end
    return string.format("M104 S%d", degrees)
end

--- Set the acceleration of printing moves, in the command PrusaSlicer writes for
--- each dialect.
-- M204 P leaves travel moves alone; Marlin 2, Prusa Buddy and RepRapFirmware have it.
-- RepRapFirmware reads M204 S only while it emulates Marlin. Repetier's M204 sets
-- PID values, so it gets M201. The rest get M204 S, which also changes travel moves.
-- @param flavor string a value from M.FLAVORS
-- @param accel number acceleration [mm/s^2]; emitted as a whole number
function M.set_acceleration(flavor, accel)
    local value = math.floor(accel + 0.5)
    if flavor == "rrf" or flavor == "marlin2" or flavor == "prusabuddy" then
        return string.format("M204 P%d", value)
    elseif flavor == "repetier" then
        return string.format("M201 X%d Y%d", value, value)
    end
    return string.format("M204 S%d", value)
end

--- Set the pressure advance / linear advance factor.
-- Returns nil where the dialect has no equivalent, so a caller can skip the
-- calibration rather than emit a command the controller will ignore or misread.
-- RepRapFirmware keeps the factor per extruder drive and has to be told which; the
-- drive is taken as the tool's own, tool n feeding from drive n - 1. The other
-- dialects act on the extruder in use, or on all of them.
-- @param flavor string a value from M.FLAVORS
-- @param k number the advance factor
-- @param tool number|nil the tool that prints, counted from 1; 1 when left out
function M.set_pressure_advance(flavor, k, tool)
    local value = string.format("%g", k)
    if flavor == "klipper" then
        return "SET_PRESSURE_ADVANCE ADVANCE=" .. value
    elseif flavor == "rrf" then
        return string.format("M572 D%d S%s", (tool or 1) - 1, value)
    elseif flavor == "repetier" then
        return string.format("M233 X%s Y%s", value, value)
    elseif flavor == "prusabuddy" then
        return "M572 S" .. value                  -- Buddy-native; M900 only converted
    elseif flavor == "mach3" or flavor == "machinekit" then
        return nil
    end
    return "M900 K" .. value
end

return M
