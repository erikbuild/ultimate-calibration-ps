-- ABOUTME: Shared helpers for plugin glue scripts: guarded preset reads, plate-visible
-- ABOUTME: errors, number parsing, the printer's bed size, and the tool a plugin prints with.

local M = {}

--- Run fn safely; any error or nil result yields the fallback. Runtime errors
--- are invisible in the UI, so no preset read is allowed to take the run down.
function M.guarded(fallback, fn)
    local ok, v = pcall(fn)
    if ok and v ~= nil then return v end
    return fallback
end

--- Failures must be visible: emboss the message as an object on the plate.
function M.show_error(prefix, msg)
    print(prefix .. ": " .. msg)
    local ok = pcall(function()
        api.project:add_object{
            mesh = api.emboss_text{font = api.get_default_font(),
                                   text = msg, depth = 1},
            type = VolumeType.Solid,
        }
    end)
    if not ok then print(prefix .. ": could not create the error object") end
end

--- The word typed into a free-text field that stands in for a dropdown: lower-cased
--- and without the spaces around it, so "Wide " picks the same thing as "wide".
--- Nil when the value is no text.
function M.typed_choice(value)
    if type(value) ~= "string" then return nil end
    return (value:lower():match("^%s*(.-)%s*$"))
end

--- Parse a numeric string param; garbage or nil yields the fallback. One comma
--- counts as the decimal point, for people who write 0,25.
function M.parse_number(s, default)
    if type(s) == "string" then s = s:gsub(",", ".", 1) end
    local v = tonumber(s)
    if v == nil then return default end
    return v
end

--- Bed width and depth [mm] of Prusa's printers by model family, from Prusa's preset
--- bundle. A project's model name starts with its family and may carry a suffix
--- ("COREONE_INDX8T", "MK4S"), so a longer family stands before the one it starts with.
local BED_SIZES = {
    {"COREONEL_INDX", 300, 275},
    {"COREONEL", 300, 300},
    {"COREONE_INDX", 248, 205},
    {"COREONE", 250, 220},
    {"MINI", 180, 180},
    {"XL", 360, 360},
    {"MK4", 250, 210},
    {"MK3", 250, 210},
    {"MK2", 250, 210},
}

--- The printer preset's model name, or nil where it cannot be read.
local function printer_model(bed)
    return M.guarded(nil, function() return bed:printer_presets():value("printer_model") end)
end

--- Width and depth of a printer model's bed, or nil for a model not listed.
-- @param model string|nil the printer preset's printer_model
function M.bed_size(model)
    if type(model) ~= "string" then return nil end
    for _, entry in ipairs(BED_SIZES) do
        local family = entry[1]
        if model:sub(1, #family) == family then
            return entry[2], entry[3]
        end
    end
    return nil
end

--- The bed a plugin draws on. The slicer does not let a plugin read the bed's size,
--- so it comes from the printer's model; a width or depth typed into the dialog wins
--- over it. Either result is nil where the printer is not listed and the field is 0.
-- @param bed BedInstRef
-- @param width number|nil typed width [mm], 0 = from the printer
-- @param depth number|nil typed depth [mm], 0 = from the printer
function M.resolve_bed_size(bed, width, depth)
    local w, d = M.bed_size(printer_model(bed))
    if width and width > 0 then w = width end
    if depth and depth > 0 then d = depth end
    return w, d
end

--- The material slot and the tool an extruder number stands for.
-- Extruder numbers count material slots. A single-tool printer feeds every slot
-- through tool 1 (an MMU); on any other, slot n loads tool n. The API raises an error
-- for a slot or tool that does not exist, which is caught here.
-- @param bed BedInstRef
-- @param extruder number 1-based, as typed into the dialog
-- @return ConfigBox|nil the slot's material presets, then the tool number and the
--         printer's tool count; nil for an extruder the printer lacks
function M.resolve_tool(bed, extruder)
    if type(extruder) ~= "number" or extruder < 1 then return nil end
    local tool_count = M.guarded(1, function() return bed:printer_config().tool_count end)
    local tool = (tool_count == 1) and 1 or extruder
    local ok, slot = pcall(function()
        bed:tool_print_presets(tool - 1)
        return bed:material_presets(extruder - 1)
    end)
    if not ok then return nil end
    return slot, tool, tool_count
end

--- Whether a tool's own print preset is the one the slicer follows, overriding the
--- print preset. It is on a printer with several tools, and on the XL family with one
--- tool as well: an XL keeps print values per tool whatever its tool count. The slicer
--- goes by a hardware feature of the printer that a plugin cannot read, so the model
--- name stands in for it. On any other single-tool printer the print preset alone
--- counts, and the slicer refuses to slice once a tool's preset is written.
-- @param bed BedInstRef
-- @param tool_count number from resolve_tool
function M.tool_presets_apply(bed, tool_count)
    if tool_count > 1 then return true end
    local model = printer_model(bed)
    return type(model) == "string" and model:sub(1, 2) == "XL"
end

--- The nozzle, speeds, retraction and filament values a plugin that draws its own
--- G-code prints with, for one tool: from the tool's print preset where that is the
--- one in effect (see tool_presets_apply), else from the print preset. Every read is
--- guarded and falls back to a usable value.
-- @param bed BedInstRef
-- @param slot ConfigBox the material presets, from resolve_tool
-- @param tool number from resolve_tool
-- @param tool_count number from resolve_tool
function M.motion_settings(bed, slot, tool, tool_count)
    local per_tool = M.tool_presets_apply(bed, tool_count)
    local function print_value(name, fallback)
        return M.guarded(fallback, function()
            local presets = per_tool and bed:tool_print_presets(tool - 1)
                            or bed:print_presets()
            return presets:value(name)
        end)
    end
    local function slot_value(name, fallback)
        return M.guarded(fallback, function() return slot:value(name) end)
    end
    return {
        nozzle = M.guarded(0.4, function()
            return bed:printer_config().tools[tool]:nozzle_diameter()
        end),
        perimeter_speed = print_value("perimeter_speed", 0),
        travel_speed = print_value("travel_speed", 150),
        retract = print_value("retract_length", 0.8),
        retract_speed = print_value("retract_speed", 35),
        deretract_speed = print_value("deretract_speed", 0),
        zhop = print_value("retract_lift", 0.5),
        retract_layer_change = print_value("retract_layer_change", true),
        vol_cap = slot_value("filament_max_volumetric_speed", 0),
        filament_d = slot_value("filament_diameter", 1.75),
        flow_mult = slot_value("extrusion_multiplier", 1.0),
    }
end

--- Set the height of the first layer one tool prints: on the print preset, and on the
--- tool's print preset too where that is the one in effect (see tool_presets_apply).
function M.set_first_layer_height(bed, tool, tool_count, height)
    bed:print_presets():set("first_layer_height", height)
    if M.tool_presets_apply(bed, tool_count) then
        bed:tool_print_presets(tool - 1):set("first_layer_height", height)
    end
end

return M
