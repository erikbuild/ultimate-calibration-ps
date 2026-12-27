# Bed size from the printer, settings from the tool that prints

Status: approved by Erik on 2026-12-26 with yes to the three questions at the
end (the third with a "? i think?"; it is done on its own commit, `1372c4e`,
so it can be taken back alone). Branch: `bed-size-and-tool`. Built on
2026-12-26; the GUI runs are recorded in `tests/e2e/`.

## Goal

PA Pattern, Flow Ratio, Retraction and Max Volumetric Speed place their
G-code on the bed the project's printer really has, and the first three
print with, and read the settings of, the tool the user picks. Today they
take the bed from typed fields that default to 250 x 220, and always read
tool 1 and material slot 0.

## What 3.0.0-beta1 lets a plugin see (checked 2026-12-26)

Read with a throwaway probe plugin on a single-tool CORE One 0.4:

| Read | Result |
|---|---|
| `printer_presets():value("bed_shape")` | error `Unsupported config type` |
| `bed_width`, `bed_size_x`, `printable_area`, ... | error `not found` |
| fields and methods on the bed object | none that give a size |
| `printer_presets():value("printer_model")` | `COREONE` |
| `printer_presets():value("max_print_height")` | 270.0 |
| `print_presets()`: perimeter speed, retract length, lift, retract and deretract speed | 150, 0.7, 0.2, 45, 25 |
| `tool_print_presets(0)`: the same five | 60, 2.0, 0.0, 40, 0 |

So the bed size cannot be read; the printer model can. And on a
single-tool printer the print preset holds the values in effect while the
tool's print preset holds other numbers. Max Volumetric Speed already
writes by that rule: the tool's print preset on a multi-tool printer, the
print preset otherwise.

Bed sizes in Prusa's preset bundle 1.0.31, all with the origin at a corner:

| Printers | Bed [mm] |
|---|---|
| CORE One, CORE One Oak | 250 x 220 |
| CORE One INDX | 248 x 205 |
| CORE One L | 300 x 300 |
| CORE One L INDX | 300 x 275 |
| MK2, MK3, MK3.5, MK3.9, MK4 families | 250 x 210 |
| MINI | 180 x 180 |
| XL | 360 x 360 |

## Design

### Bed size

- `plugin_util.bed_size(model)` returns width and depth for a printer model
  from the table above, matched on the model's family as
  `firmware.detect` does, or nil for a model it does not know.
- The Bed Width and Bed Depth fields stay and default to 0, labelled
  `(0 = from the printer)`. A typed size wins, so a printer the table does
  not know still works.
- 0 on an unknown printer stops with a visible error (`PA: SET BED SIZE`
  and its siblings). Guessing 250 x 220 is what goes wrong today.
- Used by PA Pattern, Flow Ratio, Retraction (width and depth) and Max
  Volumetric Speed (width).

### Tool

- PA Pattern, Flow Ratio and Retraction get the `Tool/Extruder` field Temp
  Tower and Max Volumetric Speed have, default 1. The handle is added with
  `object_params = {extruder = n}`, so the plate prints with that tool.
- `plugin_util.resolve_tool(bed, extruder)` holds the check Temp Tower and
  Max Volumetric Speed each carry today (a slot or tool that does not
  exist, a single-tool printer with several slots) and returns the slot,
  the tool and the tool count, or nil. Each plugin keeps its own
  `BAD EXTRUDER` message.
- `plugin_util.motion_settings(bed, slot, tool, tool_count)` holds the
  eleven guarded reads PA Pattern, Flow Ratio and Retraction repeat:
  nozzle from `tools[tool]`; volumetric cap, filament diameter and
  extrusion multiplier from the slot; speeds, retraction and lift from the
  tool's print preset when the printer has several tools, from the print
  preset otherwise.

### Which preset a slice follows (settled 2026-12-26)

Sliced headless on beta1, reading the speed of the slicer's own retraction
moves:

| Project | Print preset | Tool's print preset | G-code |
|---|---|---|---|
| INDX, tower on tool 3 | retract 35, deretract 25 mm/s | 40, 30 mm/s | 40, 30 |
| single-tool CORE One | 45, 25 mm/s | none stored in the project | 45, 25 |

So the tool's print preset wins on a printer with several tools, and the
print preset is what a single-tool printer prints with. In an INDX project
141 print settings exist per tool, among them the retraction values,
`perimeter_speed`, `travel_speed`, `retract_layer_change` and
`first_layer_height`; `layer_height`, `brim_type` and `skirts` exist per
print only.

That makes one write per-tool as well: the three plugins set
`first_layer_height` to match their G-code's layer grid, and on a
multi-tool printer the tool's own value would override it.
`plugin_util.set_first_layer_height(bed, tool, tool_count, height)` writes
the print preset and, with several tools, the tool's print preset, as Max
Volumetric Speed already does.

### Printer models

Prusa's bundle names the families COREONE, COREONE_INDX, COREONEL,
COREONEL_INDX, COREONEOAK, MINI, MK2S, MK2.5, MK3, MK3.5, MK3.9, MK4, XL,
XLP. A project's `printer_model` can carry a suffix (`COREONE_INDX8T`,
`MK4S`, `XLIS`), so the table matches on how the name starts, most specific
family first.

## Tests

- `tests/test_plugin_util.lua`: `bed_size` for every family and an unknown
  model; `resolve_bed_size`, `resolve_tool`, `motion_settings` and
  `set_first_layer_height` against a stand-in bed.
- `tests/fake_slicer.lua` and `tests/test_plugin_glue.lua`, new: run each
  plugin's `execute` against a stand-in for the slicer's API (the boundary;
  the plugin code is what runs) and check what it adds to the project: the
  plate's centre on a 248 x 205 bed, a typed size winning, `SET BED SIZE`
  on an unknown printer, tool 3's values and the handle's extruder, the
  single-tool rule, `BAD EXTRUDER`. No automated test ran `execute` before.
- End-to-end, new: fixtures for PA Pattern, Flow Ratio and Retraction made
  on 3.0.0-beta1 (single-tool CORE One, and INDX on tool 3), stripped of
  the physical printer, with tests that slice them and check the layer
  markers, the tool the plate prints with, and that the plate is centred
  where the handle is. These three have no end-to-end test today.
- GUI checklists in `tests/e2e/` for both printers.

## Order of work

1. `bed_size`, its test, then the four plugins' bed fields.
2. `resolve_tool`, moved out of Temp Tower and Max Volumetric Speed with
   their end-to-end tests still passing.
3. The INDX slice that settles the read rule; `motion_settings`; the Tool
   field on the three plugins.
4. Fixtures and end-to-end tests; GUI checklists on both printers.
5. README: the dialogs' new fields. Bundle 0.13.0.

## Questions, answered by Erik on 2026-12-26

1. Bed fields default to 0 (from the printer), with a typed size winning: yes.
2. 0 on a printer the table does not know stops with a visible error: yes.
3. Marlin 2 and Prusa Buddy move to `M204 P`: "yes? i think?" Done in
   `plans/2026-12-26_marketplace-fixes.md`, section 4.
