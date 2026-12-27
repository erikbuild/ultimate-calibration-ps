-- ABOUTME: Temperature Tower plugin: Orca's tower blocks, hottest at the bottom, with one
-- ABOUTME: M104 per block pinned to its height, a base plate and a conditions badge.

info = {
    id = "temperature_tower",
    type = "project.plugin",
    title = "Temperature Tower",
    menu = "Ultimate Calibration/run Temp Tower",
    params = {
        -- Text fields: blank means "from the filament type", and fractional
        -- values also work on alpha11, whose float control rounds.
        {name = "temp_start", label = "Start Temp [C] (blank = auto)", type = "string", default = ""},
        {name = "temp_end", label = "End Temp [C] (blank = auto)", type = "string", default = ""},
        {name = "temp_step", label = "Step [C]", type = "string", default = "5"},
        {name = "extruder", label = "Tool/Extruder", type = "int", default = 1},
        {name = "note", label = "Note (badge line 3)", type = "string", default = ""},
    },
}

function execute(opts)
    local util = require("plugin_util")
    local gen = require("temperature_tower_gen")

    local bed = api.project:current_bed()

    -- extruder ids are material slots; a slot or tool that doesn't exist throws
    local extruder = opts.extruder
    -- a single-tool printer with an MMU has several slots on tool 1
    local tool_count = util.guarded(1, function() return bed:printer_config().tool_count end)
    local tool = (tool_count == 1) and 1 or extruder
    if extruder < 1 or not pcall(function()
        bed:material_presets(extruder - 1)
        bed:tool_print_presets(tool - 1)
    end) then
        util.show_error("Temperature Tower", "TEMPTOWER: BAD EXTRUDER")
        return
    end
    local slot = bed:material_presets(extruder - 1)

    -- sequential printing drops layer custom G-code
    if util.guarded(false, function() return bed:print_presets():value("complete_objects") end) == true then
        util.show_error("Temperature Tower", "TEMPTOWER: SEQUENTIAL")
        return
    end

    local S = {
        temp_start = util.parse_number(opts.temp_start, nil),
        temp_end = util.parse_number(opts.temp_end, nil),
        temp_step = util.parse_number(opts.temp_step, gen.DEFAULT_STEP),
        filament_type = util.guarded(false, function() return slot:value("filament_type") end),
        temperature = util.guarded(false, function() return slot:value("temperature") end),
        nozzle = util.guarded(0.4, function()
            return bed:printer_config().tools[tool]:nozzle_diameter()
        end),
        high_flow = util.guarded(false, function()
            return bed:printer_config().tools[tool]:feature("nozzle_high_flow")
        end),
        disable_fan_first_layers = util.guarded(0, function()
            return slot:value("disable_fan_first_layers")
        end),
        slowdown = util.guarded(false, function() return slot:value("slowdown_below_layer_time") end),
        max_print_height = util.guarded(false, function()
            return bed:printer_presets():value("max_print_height")
        end),
        tool = tool,
        note = opts.note or "",
    }

    local plan = gen.build(S)
    if plan.error then
        util.show_error("Temperature Tower", plan.error)
        return
    end
    local h = plan.h

    -- Every mesh is built and checked before the project changes, so an error
    -- changes nothing.
    local text = api.emboss_text{font = api.get_default_font(), text = plan.badge_text,
                                 depth = 2 * h, line_height = gen.BADGE_LINE_HEIGHT}
    local tb = text:bounds()
    local text_w, text_d = tb.max_x - tb.min_x, tb.max_y - tb.min_y
    if text_w + 2 * gen.BADGE_PAD > gen.BADGE_MAX_W then
        util.show_error("Temperature Tower", "TEMPTOWER: NOTE TOO LONG")
        return
    end

    -- a missing or unreadable SVG embosses to an empty mesh, not an error
    local function block_mesh()
        return api.emboss_svg(gen.BLOCK_SVG, gen.BLOCK_D)
    end
    local ok, bb = pcall(function() return block_mesh():bounds() end)
    local wok, wb = pcall(function() return api.emboss_svg(gen.WEDGE_SVG, gen.WEDGE_H):bounds() end)
    if not ok or not wok or math.abs(bb.max_x - bb.min_x - gen.BLOCK_W_TOP) > 1 then
        util.show_error("Temperature Tower", "TEMPTOWER: NO BLOCK")
        return
    end

    -- Tower frame: x from the blocks' left edge, y from their front (-Y) face,
    -- z from the bed. The embossed profile stands up with rotate x = 90.
    local volumes = {}
    for i = 1, plan.n do
        local z0 = plan.base_h + (i - 1) * gen.BLOCK_H
        table.insert(volumes, {
            mesh = block_mesh(),
            rotate = {x = 90},
            translate = {x = -bb.min_x, y = gen.BLOCK_D, z = z0 - bb.min_y},
            type = VolumeType.Solid,
        })
        -- narrows the bridge window toward the back
        table.insert(volumes, {
            mesh = api.emboss_svg(gen.WEDGE_SVG, gen.WEDGE_H),
            translate = {x = gen.WEDGE_X - wb.min_x, y = gen.WEDGE_Y - wb.min_y,
                         z = z0 + gen.WEDGE_Z - wb.min_z},
            type = VolumeType.Solid,
        })
        -- stringing spike, placed by its base centre
        table.insert(volumes, {
            mesh = api.make_cone(gen.SPIKE_R, gen.SPIKE_H),
            translate = {x = gen.SPIKE_X, y = gen.SPIKE_Y, z = z0 + gen.SPIKE_Z},
            type = VolumeType.Solid,
        })
        local label = api.emboss_text{font = api.get_default_font(), text = tostring(plan.temps[i]),
                                      depth = gen.LABEL_DEPTH, line_height = gen.LABEL_LINE_HEIGHT}
        local lb = label:bounds()
        table.insert(volumes, {
            mesh = label,
            rotate = {x = 90},
            translate = {x = gen.LABEL_X - (lb.min_x + lb.max_x) / 2, y = gen.LABEL_DEPTH,
                         z = z0 + gen.LABEL_Z - (lb.min_y + lb.max_y) / 2},
            type = VolumeType.Negative,
        })
    end

    -- Base plate: under the blocks' foot and forward to carry the badge,
    -- centred on the foot.
    local foot_x = gen.FOOT_X + gen.BLOCK_W_BOTTOM / 2
    local pad = gen.BADGE_PAD
    local badge_w, badge_d = text_w + 2 * pad, text_d + 2 * pad
    local base_w = math.max(badge_w, gen.BLOCK_W_BOTTOM)
    local base_x, base_y = foot_x - base_w / 2, -badge_d
    table.insert(volumes, {
        mesh = text,
        translate = {x = foot_x - (tb.min_x + tb.max_x) / 2, y = -badge_d + pad - tb.min_y,
                     z = plan.base_h - tb.min_z},
        type = VolumeType.Solid,
    })

    api.project:clear_layer_custom_steps(bed)
    for _, insert in ipairs(plan.inserts) do
        api.project:insert_layer_custom_gcode(bed, insert.z, insert.gcode)
    end

    api.project:add_object{
        mesh = api.make_cube(base_w, badge_d + gen.BLOCK_D, plan.base_h),
        translate = {x = base_x, y = base_y},
        object_params = {
            extruder = extruder,
            layer_height = h,
            raft_layers = 0,
            scarf_seam_placement = "nowhere",
            brim_type = "outer_only",
            brim_width = 5,
            brim_separation = 0,
        },
        other_volumes = volumes,
    }

    print(string.format("Temperature Tower: %d..%d C (-%g per block), %d blocks, %.2f mm layers, T%d",
                        plan.temps[1], plan.temps[plan.n], plan.step, plan.n, h, tool - 1))
end
