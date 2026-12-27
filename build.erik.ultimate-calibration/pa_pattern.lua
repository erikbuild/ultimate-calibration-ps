-- ABOUTME: PA Pattern calibration plugin: prints the Ellis pressure-advance pattern
-- ABOUTME: via a handle object plus per-layer custom G-code with printed value labels.

-- `require` is unavailable at scan time, so params are written literally; tests in
-- tests/test_firmware.lua keep the firmware param equal to firmware.PARAM.
info = {
    id = "pa_pattern",
    type = "project.plugin",
    title = "PA Pattern",
    menu = "Ultimate Calibration/run PA Pattern",
    params = {
        -- PA values are strings: the dialog rounds a float param's fractional
        -- default to a whole number (upstream bug), so a fractional default
        -- cannot use type "float".
        {name = "pa_start", label = "PA Start", type = "string", default = "0"},
        {name = "pa_end", label = "PA End", type = "string", default = "0.08"},
        {name = "pa_step", label = "PA Step", type = "string", default = "0.005"},
        {name = "speed", label = "Speed [mm/s] (0 = auto)", type = "int", default = 0},
        {name = "accel", label = "Acceleration [mm/s^2] (0 = leave alone)", type = "int", default = 0},
        {name = "extruder", label = "Tool/Extruder", type = "int", default = 1},
        {name = "bed_width", label = "Bed Width [mm] (0 = from the printer)", type = "int", default = 0},
        {name = "bed_depth", label = "Bed Depth [mm] (0 = from the printer)", type = "int", default = 0},
        {
            name = "firmware",
            label = "Firmware (auto|marlin|marlin2|prusabuddy|klipper|rrf|repetier)",
            type = "string",
            default = "auto",
        },
    },
}

function execute(opts)
    local util = require("plugin_util")
    local firmware = require("firmware")
    local gen = require("pa_pattern_gen")

    local bed = api.project:current_bed()
    local flavor = firmware.from_bed(bed, opts.firmware)
    if firmware.set_pressure_advance(flavor, 0) == nil then
        util.show_error("PA Pattern", "PA: NO PA COMMAND FOR " .. flavor)
        return
    end

    local rel_e = util.guarded(true, function()
        return bed:printer_presets():value("use_relative_e_distances")
    end)
    if rel_e ~= true then
        util.show_error("PA Pattern", "PA: NEEDS RELATIVE E")
        return
    end

    local slot, tool, tool_count = util.resolve_tool(bed, opts.extruder)
    if not slot then
        util.show_error("PA Pattern", "PA: BAD EXTRUDER")
        return
    end
    local bed_w, bed_d = util.resolve_bed_size(bed, opts.bed_width, opts.bed_depth)
    if not (bed_w and bed_d) then
        util.show_error("PA Pattern", "PA: SET BED SIZE")
        return
    end

    local S = util.motion_settings(bed, slot, tool, tool_count)
    S.pa_start = util.parse_number(opts.pa_start, 0)
    S.pa_end = util.parse_number(opts.pa_end, 0.08)
    S.pa_step = util.parse_number(opts.pa_step, 0.005)
    S.speed = opts.speed
    S.accel = opts.accel
    S.bed_w, S.bed_d = bed_w, bed_d
    S.flavor = flavor
    S.tool = tool
    S.layer_height = util.guarded(0.2, function()
        return bed:print_presets():value("layer_height")
    end)

    if S.pa_start < 0 or S.pa_step <= 0 or S.pa_end < S.pa_start + S.pa_step then
        util.show_error("PA Pattern", "PA: BAD RANGE")
        return
    end

    local r = gen.build(S)

    -- Known layer grid (first_layer_height is unreadable but settable), and keep
    -- slicer-drawn loops out of the pattern area.
    util.set_first_layer_height(bed, tool, tool_count, S.layer_height)
    bed:print_presets():set("brim_type", "no_brim")
    bed:print_presets():set("skirts", 0)

    -- Custom-gcode inserts poke the bed instance directly and fire no
    -- slicing-input-changed event; add_object does. Inserting first means the
    -- snapshot taken when the handle appears carries the blobs with it.
    api.project:clear_layer_custom_steps(bed)
    for _, layer in ipairs(r.layers) do
        api.project:insert_layer_custom_gcode(bed, layer.insert_z, layer.gcode)
    end
    api.project:add_object{
        mesh = api.make_cube(gen.HANDLE_XY, gen.HANDLE_XY, r.handle.height),
        type = VolumeType.Solid,
        object_params = {extruder = opts.extruder},
    }

    print(string.format("PA Pattern: %s, PA %g..%g step %g, speed %d mm/s, extruder %d",
                        flavor, S.pa_start, r.pa_end_effective, S.pa_step, r.speed,
                        opts.extruder))
    if r.clamped then
        print(string.format("PA Pattern: range clamped to fit the bed; PA End now %g",
                            r.pa_end_effective))
    end
end
