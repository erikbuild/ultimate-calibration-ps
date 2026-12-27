-- ABOUTME: Retraction calibration plugin: prints Orca's twin-post tower whose
-- ABOUTME: inter-post travel retracts more per 1 mm height band.

info = {
    id = "retraction",
    type = "project.plugin",
    title = "Retraction",
    menu = "Ultimate Calibration/run Retraction",
    params = {
        {name = "ret_start", label = "Start Length [mm]", type = "string",
         default = "0"},
        {name = "ret_end", label = "End Length [mm]", type = "string",
         default = "2"},
        {name = "ret_step", label = "Step [mm per 1mm band]", type = "string",
         default = "0.1"},
        {name = "extruder", label = "Tool/Extruder", type = "int", default = 1},
        {name = "bed_width", label = "Bed Width [mm] (0 = from the printer)", type = "int",
         default = 0},
        {name = "bed_depth", label = "Bed Depth [mm] (0 = from the printer)", type = "int",
         default = 0},
    },
}

function execute(opts)
    local util = require("plugin_util")
    local gen = require("retraction_gen")

    local bed = api.project:current_bed()

    local rel_e = util.guarded(true, function()
        return bed:printer_presets():value("use_relative_e_distances")
    end)
    if rel_e ~= true then
        util.show_error("Retraction", "RET: NEEDS RELATIVE E")
        return
    end

    local slot, tool, tool_count = util.resolve_tool(bed, opts.extruder)
    if not slot then
        util.show_error("Retraction", "RET: BAD EXTRUDER")
        return
    end
    local bed_w, bed_d = util.resolve_bed_size(bed, opts.bed_width, opts.bed_depth)
    if not (bed_w and bed_d) then
        util.show_error("Retraction", "RET: SET BED SIZE")
        return
    end

    local S = util.motion_settings(bed, slot, tool, tool_count)
    S.ret_start = util.parse_number(opts.ret_start, 0)
    S.ret_end = util.parse_number(opts.ret_end, 2)
    S.ret_step = util.parse_number(opts.ret_step, 0.1)
    S.bed_w, S.bed_d = bed_w, bed_d

    local r = gen.build(S)
    if not r.valid then
        util.show_error("Retraction", "RET: BAD RANGE")
        return
    end
    if not r.fits then
        util.show_error("Retraction", "RET: BED TOO SMALL")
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
        mesh = api.make_cylinder(r.handle.diameter / 2, r.handle.height),
        type = VolumeType.Solid,
        object_params = {extruder = opts.extruder},
    }

    -- the top band the tower actually prints, which the step may not reach
    local top_len = S.ret_start + (r.bands - 1) * S.ret_step
    print(string.format(
        "Retraction: %.2f..%.2f step %.2f (%d bands to %.1f mm), speed %d mm/s, extruder %d",
        S.ret_start, top_len, S.ret_step, r.bands, r.tower_top, r.speed, opts.extruder))
end
