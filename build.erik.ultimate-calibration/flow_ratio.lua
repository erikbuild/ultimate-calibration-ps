-- ABOUTME: Flow-ratio calibration plugin: prints a grid of pads at stepped flow
-- ABOUTME: multipliers via per-layer custom G-code, each labeled on a tab.

info = {
    id = "flow_ratio",
    type = "project.plugin",
    title = "Flow Ratio",
    menu = "Ultimate Calibration/run Flow Ratio",
    params = {
        {name = "mode", label = "Mode (wide|coarse|fine)", type = "string",
         default = "coarse"},
        {name = "pattern", label = "Top Pattern (archimedean|monotonic)",
         type = "string", default = "archimedean"},
        {name = "speed", label = "Speed [mm/s] (0 = auto)", type = "int",
         default = 0},
        {name = "extruder", label = "Tool/Extruder", type = "int", default = 1},
        {name = "bed_width", label = "Bed Width [mm] (0 = from the printer)", type = "int",
         default = 0},
        {name = "bed_depth", label = "Bed Depth [mm] (0 = from the printer)", type = "int",
         default = 0},
    },
}

function execute(opts)
    local util = require("plugin_util")
    local gen = require("flow_ratio_gen")

    local bed = api.project:current_bed()

    local rel_e = util.guarded(true, function()
        return bed:printer_presets():value("use_relative_e_distances")
    end)
    if rel_e ~= true then
        util.show_error("Flow Ratio", "FLOW: NEEDS RELATIVE E")
        return
    end

    local slot, tool, tool_count = util.resolve_tool(bed, opts.extruder)
    if not slot then
        util.show_error("Flow Ratio", "FLOW: BAD EXTRUDER")
        return
    end
    local bed_w, bed_d = util.resolve_bed_size(bed, opts.bed_width, opts.bed_depth)
    if not (bed_w and bed_d) then
        util.show_error("Flow Ratio", "FLOW: SET BED SIZE")
        return
    end

    local S = util.motion_settings(bed, slot, tool, tool_count)
    S.mode = util.typed_choice(opts.mode)
    S.pattern = util.typed_choice(opts.pattern)
    S.speed = opts.speed
    S.bed_w, S.bed_d = bed_w, bed_d

    local r = gen.build(S)
    if not r.fits then
        util.show_error("Flow Ratio", "FLOW: BED TOO SMALL")
        return
    end

    -- Known layer grid: the handle's slicing must match the blob z schedule.
    bed:print_presets():set("layer_height", S.nozzle / 2)
    util.set_first_layer_height(bed, tool, tool_count, S.nozzle / 2)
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

    print(string.format(
        "Flow Ratio: %s/%s, flow %.3f..%.3f (baseline %.3f), speed %d mm/s, extruder %d",
        S.mode, S.pattern, r.v_min, r.v_max, S.flow_mult, r.speed, opts.extruder))
end
