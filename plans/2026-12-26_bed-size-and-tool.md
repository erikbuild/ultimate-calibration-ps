# Bed size from the printer, settings from the tool that prints

Status: design, waiting for Erik's approval. Nothing here is implemented.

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

### To settle while building

- Which value an INDX slice really uses where the print preset and the
  tool's print preset differ. Slice an INDX project whose two presets
  differ in retract length and read the G-code; the read rule above
  follows what that shows.
- The exact `printer_model` strings for CORE One L, Oak, MINI, MK3.5 and
  XL. Only `COREONE` and `COREONE_INDX8T` have been seen here; the rest
  are read from the preset bundle and listed in the test.

## Tests

- `tests/test_plugin_util.lua`: `bed_size` for every model in the table and
  for an unknown one; `resolve_tool` and `motion_settings` against a small
  stand-in bed (the slicer's API is the boundary, the helpers are what is
  tested).
- Generator tests: a 248 x 205 bed keeps the designed clearance between the
  Flow Ratio handle and the nearest pad.
- End-to-end, new: fixtures for PA Pattern, Flow Ratio and Retraction made
  on 3.0.0-beta1 (single-tool CORE One, and INDX on tool 3), stripped of
  the physical printer, with tests that slice them and check the layer
  markers, the tool the plate prints with, and the plate's position on
  the bed. These three have no end-to-end test today.
- GUI checklists in `tests/e2e/` for both printers: defaults, a typed bed
  size, tool 3, an unknown tool, 0 on a printer the table does not know.

## Order of work

1. `bed_size`, its test, then the four plugins' bed fields.
2. `resolve_tool`, moved out of Temp Tower and Max Volumetric Speed with
   their end-to-end tests still passing.
3. The INDX slice that settles the read rule; `motion_settings`; the Tool
   field on the three plugins.
4. Fixtures and end-to-end tests; GUI checklists on both printers.
5. README: the dialogs' new fields. Bundle 0.13.0.

## Questions for Erik

1. Bed fields default to 0 (from the printer), with a typed size winning?
2. 0 on a printer the table does not know: stop with a visible error,
   rather than assume 250 x 220?
3. Separate from this plan: PA Pattern still sends `M204 S` to Marlin 2
   and Prusa Buddy, where the slicer itself writes `M204 P`. `S` also
   changes travel acceleration. Move those two to `M204 P`?
