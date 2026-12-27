-- ABOUTME: A stand-in for the slicer's plugin API: a bed with presets per print, tool and
-- ABOUTME: material slot, and a record of what a plugin's execute() did to the project.

local M = {}

local DIR = "build.erik.ultimate-calibration/"

--- A preset box over a plain table. Like the slicer's, it raises on a name it does
--- not hold when read, and takes any write.
local function box(values, name, rec)
    return {
        value = function(_, key)
            if values[key] == nil then
                error("Invalid preset item name '" .. key .. "': not found")
            end
            return values[key]
        end,
        set = function(_, key, value)
            values[key] = value
            table.insert(rec.sets, {box = name, key = key, value = value})
        end,
    }
end

local function mesh(shape, bounds)
    return {shape = shape, bounds = function()
        if not bounds then error("empty mesh") end
        return bounds
    end}
end

--- Build a bed and the record of what is done to it.
-- @param printer table {printer = {...}, print = {...}, tools = {{nozzle =, print = {...}}, ...},
--                       slots = {{...}, ...}, svg_bounds = {[file] = bounds}}
-- Tools and slots are numbered from 1 here and from 0 in the API, as in the slicer.
function M.bed(printer)
    local rec = {sets = {}, objects = {}, inserts = {}, printed = {}, cleared = 0}
    local bed = {}
    function bed:printer_presets() return box(printer.printer, "printer", rec) end
    function bed:print_presets() return box(printer.print, "print", rec) end
    function bed:tool_print_presets(index)
        local tool = printer.tools[index + 1]
        if not tool then error("no tool " .. index) end
        return box(tool.print, "tool" .. (index + 1), rec)
    end
    function bed:material_presets(index)
        local slot = printer.slots[index + 1]
        if not slot then error("no material slot " .. index) end
        return box(slot, "slot" .. (index + 1), rec)
    end
    function bed:printer_config()
        local tools = {}
        for i, tool in ipairs(printer.tools) do
            tools[i] = {
                nozzle_diameter = function() return tool.nozzle end,
                feature = function(_, name) return tool[name] end,
            }
        end
        return {tool_count = #printer.tools, tools = tools}
    end
    return bed, rec
end

local function api_for(bed, rec, printer)
    local text_bounds = {min_x = 0, max_x = 30, min_y = 0, max_y = 8, min_z = 0, max_z = 1}
    return {
        project = {
            current_bed = function() return bed end,
            add_object = function(_, def) table.insert(rec.objects, def) end,
            insert_layer_custom_gcode = function(_, _, z, gcode)
                table.insert(rec.inserts, {z = z, gcode = gcode})
            end,
            clear_layer_custom_steps = function() rec.cleared = rec.cleared + 1 end,
        },
        make_cube = function(x, y, z) return mesh("cube") end,
        make_cylinder = function(r, h) return mesh("cylinder") end,
        make_cone = function(r, h) return mesh("cone") end,
        get_default_font = function() return "font" end,
        emboss_text = function(def)
            local m = mesh("text", text_bounds)
            m.text = def.text
            return m
        end,
        emboss_svg = function(file) return mesh(file, (printer.svg_bounds or {})[file]) end,
    }
end

--- Run a plugin's execute() on a printer, with the dialog's defaults unless overridden.
-- The API and print are globals while it runs, as they are in the slicer, so the
-- modules the plugin requires see them too.
-- @return table the record: sets, objects, inserts, printed lines, cleared count
function M.run(printer, plugin, overrides)
    local bed, rec = M.bed(printer)
    local saved = {api = _G.api, VolumeType = _G.VolumeType, print = _G.print}
    _G.api = api_for(bed, rec, printer)
    _G.VolumeType = {Solid = "solid", Modifier = "modifier", Negative = "negative"}
    _G.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
        table.insert(rec.printed, table.concat(parts, "\t"))
    end
    local ok, err = pcall(function()
        local env = setmetatable({}, {__index = _G})
        assert(loadfile(DIR .. plugin .. ".lua", "t", env))()
        local opts = {}
        for _, param in ipairs(env.info.params or {}) do opts[param.name] = param.default end
        for name, value in pairs(overrides or {}) do opts[name] = value end
        env.execute(opts)
    end)
    _G.api, _G.VolumeType, _G.print = saved.api, saved.VolumeType, saved.print
    if not ok then error(err, 0) end
    return rec
end

--- A single-tool CORE One as 3.0.0-beta1 presents it: the print preset holds the
--- values in effect, and the tool's print preset holds other numbers.
function M.core_one()
    return {
        printer = {printer_model = "COREONE", use_relative_e_distances = true, max_print_height = 270},
        print = {layer_height = 0.2, perimeter_speed = 150, travel_speed = 350, retract_length = 0.7,
                 retract_lift = 0.2, retract_speed = 45, deretract_speed = 25,
                 retract_layer_change = true, complete_objects = false},
        tools = {{nozzle = 0.4,
                  print = {perimeter_speed = 60, travel_speed = 130, retract_length = 2.0,
                           retract_lift = 0.0, retract_speed = 40, deretract_speed = 0,
                           retract_layer_change = false}}},
        slots = {{filament_type = "ASA", temperature = 260, filament_max_volumetric_speed = 15,
                  filament_diameter = 1.75, extrusion_multiplier = 1.0}},
    }
end

--- A CORE One INDX with three of its tools: the tool's print preset overrides the
--- print preset, so every value the two share differs between them here, and tool 3
--- (0.6 nozzle, its own retract speed and filament) differs from the other two.
function M.indx()
    local function tool(nozzle, retract_speed)
        return {nozzle = nozzle,
                print = {perimeter_speed = 250, travel_speed = 350, retract_length = 0.8,
                         retract_lift = 0.2, retract_speed = retract_speed, deretract_speed = 30,
                         retract_layer_change = true}}
    end
    local function slot(filament_type, volumetric, multiplier)
        return {filament_type = filament_type, temperature = 230,
                filament_max_volumetric_speed = volumetric,
                filament_diameter = 1.75, extrusion_multiplier = multiplier}
    end
    return {
        printer = {printer_model = "COREONE_INDX8T", use_relative_e_distances = true, max_print_height = 270},
        print = {layer_height = 0.2, perimeter_speed = 170, travel_speed = 300, retract_length = 0.6,
                 retract_lift = 0.3, retract_speed = 35, deretract_speed = 25,
                 retract_layer_change = false, complete_objects = false},
        tools = {tool(0.4, 40), tool(0.4, 40), tool(0.6, 50)},
        slots = {slot("ASA", 30, 1.0), slot("PETG", 28, 1.0), slot("PLA", 24, 0.93)},
    }
end

--- An XL+ with one tool (0.6 HF nozzle), as a project saved by 3.0.0-beta1 holds it: the
--- XL family keeps print values per tool whatever the tool count, so the tool's print
--- preset overrides the print preset here too, and the two differ.
function M.xl_one_tool()
    return {
        printer = {printer_model = "XLP1T", use_relative_e_distances = true, max_print_height = 360},
        print = {layer_height = 0.3, perimeter_speed = 170, travel_speed = 400, retract_length = 0.8,
                 retract_lift = 0.3, retract_speed = 35, deretract_speed = 25,
                 retract_layer_change = true, complete_objects = false},
        tools = {{nozzle = 0.6,
                  print = {perimeter_speed = 160, travel_speed = 400, retract_length = 0.7,
                           retract_lift = 0.2, retract_speed = 45, deretract_speed = 25,
                           retract_layer_change = true}}},
        slots = {{filament_type = "PC", temperature = 285, filament_max_volumetric_speed = 18,
                  filament_diameter = 1.75, extrusion_multiplier = 1.04}},
    }
end

--- The text of the error a plugin put on the plate, or nil when it put none.
function M.error_shown(rec)
    for _, object in ipairs(rec.objects) do
        if object.mesh and object.mesh.text then return object.mesh.text end
    end
    return nil
end

return M
